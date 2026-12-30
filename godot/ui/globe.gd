extends Control
# The home-menu globe (docs/design-globe-dlc.md): one scene, one state machine, shared with the menu words (ui/menu.gd).
#   HOME   -> the globe turns slowly in the lower right, pins mark regions, a news card shows the region it faces.
#   IN     -> a pin / Play was picked: the globe turns to that region and zooms, the menu words fade (`zoom` 0 -> 1).
#   REGION -> the region's areas (unlocked vs DLC), local news, its maps and a "New random map" with a visible seed.
#   OUT    -> Back: the reverse.
# Data lives in ui/regions.json (hot reload: reload()). Cost: 2 draw calls in 3D (planet + atmosphere), pins/news are flat Controls.
# Art keys (placeholders, see docs/missing-assets.md): 'ui.globe.planet' (procedural shader now), 'ui.globe.pin' (drawn flag now).
signal start_map(region_id: String, map_id: String, seed_value: int)
signal state_changed(state: int)
const UITheme := preload("res://ui/theme.gd")
const Planet := preload("res://ui/globe_planet.gd")
const Settings := preload("res://ui/settings.gd")
const Widgets := preload("res://ui/widgets.gd")
const DATA := "res://ui/regions.json"
const LAUNCH_MAP := "res://editor/maps/live.json"     # world/map_world.gd loads it at start when it exists; else the generated city (the fallback)
enum S { HOME, IN, REGION, OUT }
const DUR := 1.1                       # seconds for the zoom in / out
const CAM_DIST := 5.0
const FOV := 40.0
const HOME_A := 1.25                   # apparent radius of the home globe in screen half-heights: big, but the top and right edges stay on screen
const HOME_R := 3.55                    # the home globe is huge: only a quarter to two thirds of it is on screen (user, Dec 21)
const ZOOM_R := 4.6                    # planet radius (world units) when zoomed on a region
# A plain white menu word: no frame, no icon; a little indent and full white on hover/focus. Used by the home menu and the region view.
static func item(text: String, on_press: Callable, tip: String = "", size: int = 64) -> Button:
	var b := Button.new(); b.text = text; b.flat = true; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.tooltip_text = tip
	b.add_theme_font_size_override("font_size", size)
	for st in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]: b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", Color(1, 1, 1, 0.86)); b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE); b.add_theme_color_override("font_focus_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.28))
	b.pressed.connect(on_press)
	b.mouse_entered.connect(func() -> void: if not b.disabled: b.grab_focus())
	b.focus_entered.connect(func() -> void: if not b.disabled: b.text = "  " + text)
	b.focus_exited.connect(func() -> void: b.text = text)
	return b

# One thin vertical hairline at the left of a block of text (the only "frame" the news and region views have).
static func hairline_box() -> StyleBox:
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.015, 0.02, 0.04, 0.66); sb.border_color = Color(1, 1, 1, 0.22); sb.border_width_left = 1
	sb.content_margin_left = 18; sb.content_margin_top = 10; sb.content_margin_bottom = 10; sb.content_margin_right = 14; return sb

# One map pin: a small flag. Colour tells the state (free / paid / locked); hover brightens.
class Pin extends Control:
	var col := Color.WHITE
	var text := ""
	var hot := false
	func _init() -> void:
		custom_minimum_size = Vector2(34, 34); size = Vector2(34, 34); mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_entered.connect(func() -> void: hot = true; queue_redraw()); mouse_exited.connect(func() -> void: hot = false; queue_redraw())
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	func _draw() -> void:                                  # the Synty map_flag glyph (ui/art/icons) on a soft dark halo, tinted by state
		var c := col.lightened(0.45) if hot else col.lightened(0.25)
		for i in 4: draw_circle(Vector2(17, 17), 18.0 - i * 3.5, Color(0.02, 0.03, 0.06, 0.16 + i * 0.07))
		draw_arc(Vector2(17, 17), 14.5, 0, TAU, 28, Color(1, 1, 1, 0.95 if hot else 0.6), 2.0)
		draw_texture_rect(Widgets.icon_tex("map_flag"), Rect2(5, 5, 24, 24), false, c)
		if text != "": draw_string_outline(get_theme_default_font(), Vector2(40, 22), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, Color(0.02, 0.03, 0.06, 0.9))
		if text != "": draw_string(get_theme_default_font(), Vector2(40, 22), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE if hot else Color(1, 1, 1, 0.92))

class Stars extends Control:
	func _draw() -> void:
		var r := RandomNumberGenerator.new(); r.seed = 7
		for i in 140: draw_rect(Rect2(r.randf() * size.x, r.randf() * size.y, 2, 2) if r.randf() < 0.2 else Rect2(r.randf() * size.x, r.randf() * size.y, 1, 1), Color(0.7, 0.8, 1.0, 0.25 + 0.5 * r.randf()))
	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED: queue_redraw()

var state: int = S.HOME
var zoom: float = 0.0                  # eased 0 (home) .. 1 (region view); the menu words fade with it
var clouds_on: bool = true
var regions: Array = []
var world_news: Array = []
var sel: int = -1                      # selected region index (-1 = none)
var news_idx: int = -1                 # region whose news the card shows
var seed_value: int = 0
var pins: Array = []                   # {node: Pin, dir: Vector3, kind: "region"/"area", region: int, locked: bool, name: String}
var _t: float = 0.0
var _lon: float = -1.6                 # longitude facing the camera (radians)
var _lat: float = 0.45
var _from_lon: float = 0.0
var _from_lat: float = 0.0
var _to_lon: float = 0.0
var _to_lat: float = 0.0
var _idle: float = 10.0
var _press_pos := Vector2.ZERO
var _moved: float = 0.0
var _hover: int = 0
var clean: bool = false                # capture mode (F10 in the menu): only the planet, no words, pins or news
var _news_page: int = 0
var _news_clock: float = 0.0
var _drag: bool = false
var _dirty: bool = true
var _vp: SubViewport
var _shade: TextureRect
var _cam: Camera3D
var _pivot: Node3D
var _planet: Node3D
var _sun_a: float = 0.0
var subdiv: int = 0                    # 0 = by the graphics quality setting; tests/shots can force one
var _news_card: PanelContainer
var _news_box: VBoxContainer
var _region_panel: PanelContainer
var _rbox: VBoxContainer
var _halfh: float = CAM_DIST * tan(deg_to_rad(FOV * 0.5))
var _halfw: float = 1.78 * CAM_DIST * tan(deg_to_rad(FOV * 0.5))

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := ColorRect.new(); bg.color = Color(0.025, 0.03, 0.05); bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); bg.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(bg)
	var st := Stars.new(); st.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); st.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(st)
	var svc := SubViewportContainer.new(); svc.stretch = true; svc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); svc.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(svc)
	_vp = SubViewport.new(); _vp.own_world_3d = true; _vp.transparent_bg = true; _vp.msaa_3d = Viewport.MSAA_2X; _vp.handle_input_locally = false; svc.add_child(_vp)
	_cam = Camera3D.new(); _cam.fov = FOV; _cam.near = 0.1; _cam.far = 60.0; _cam.position = Vector3(0, 0, CAM_DIST); _vp.add_child(_cam)
	_pivot = Node3D.new(); _vp.add_child(_pivot)
	_planet = Planet.new(); _pivot.add_child(_planet)
	if OS.has_environment("GZ_GLOBE_SUBDIV"): subdiv = OS.get_environment("GZ_GLOBE_SUBDIV").to_int()      # stills: a finer mesh than the game needs
	_planet.build(subdiv if subdiv > 0 else [5, 6, 6][clampi(int(Settings.new().v["quality"]), 0, 2)])      # quality tier: Low keeps the 5k-face mesh
	var shade := TextureRect.new(); var gt := GradientTexture2D.new(); var gr := Gradient.new(); gr.set_color(0, Color(0.01, 0.015, 0.03, 0.80)); gr.set_color(1, Color(0.01, 0.015, 0.03, 0.0))
	gt.gradient = gr; gt.fill_from = Vector2(0, 0.5); gt.fill_to = Vector2(1, 0.5); gt.width = 256; gt.height = 8; shade.texture = gt; shade.stretch_mode = TextureRect.STRETCH_SCALE; shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shade = shade; shade.anchor_right = 0.52; shade.anchor_bottom = 1.0; shade.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(shade)      # dark falloff behind the left-hand text
	var drag := Control.new(); drag.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); drag.mouse_filter = Control.MOUSE_FILTER_STOP; drag.gui_input.connect(_drag_input); add_child(drag)
	_news_card = PanelContainer.new(); _news_card.custom_minimum_size = Vector2(440, 0); _news_card.mouse_filter = Control.MOUSE_FILTER_STOP      # a click on the card must not reach the globe behind it
	_news_card.add_theme_stylebox_override("panel", hairline_box())
	_news_box = VBoxContainer.new(); _news_box.add_theme_constant_override("separation", 8); _news_card.add_child(_news_box); add_child(_news_card)
	_region_panel = PanelContainer.new(); _region_panel.custom_minimum_size = Vector2(400, 0); _region_panel.add_theme_stylebox_override("panel", hairline_box()); _region_panel.visible = false
	_rbox = VBoxContainer.new(); _rbox.add_theme_constant_override("separation", 7); _region_panel.add_child(_rbox); add_child(_region_panel)
	resized.connect(_layout); reload(); _layout()

# (Re)reads ui/regions.json and rebuilds pins and news. Hot reload calls this too; the selected region is kept by id.
func reload() -> void:
	var keep := regions[sel]["id"] as String if sel >= 0 and sel < regions.size() else ""
	var txt := FileAccess.get_file_as_string(DATA)
	var d: Variant = JSON.parse_string(txt)
	if not (d is Dictionary): push_warning("globe: bad %s" % DATA); return
	regions = (d as Dictionary).get("regions", []) as Array; world_news = (d as Dictionary).get("world_news", []) as Array
	for p in pins: (p["node"] as Node).queue_free()
	pins.clear(); sel = -1; news_idx = -1
	for i in regions.size():
		var r := regions[i] as Dictionary; var pn := r["pin"] as Array
		_add_pin(i, "region", String(r["name"]), float(pn[0]), float(pn[1]), bool(r.get("locked", false)))
		for a in (r.get("areas", []) as Array):
			var ad := (a as Dictionary)["d"] as Array
			_add_pin(i, "area", String((a as Dictionary)["name"]), float(pn[0]) + float(ad[0]), float(pn[1]) + float(ad[1]), bool((a as Dictionary).get("locked", false)))
	var rd := []; for p in pins: if p["kind"] == "region": rd.append(p["dir"])
	var rp := []; for k in rd.size(): rp.append([k, (k + 1) % rd.size()]); rp.append([k, (k + 2) % rd.size()])
	var tc := []
	for r in regions:
		var rd2 := r as Dictionary
		tc.append(Color(0.50, 0.78, 0.72, 0.30) if bool(rd2.get("free", true)) else (Color(0.66, 0.58, 0.80, 0.30) if bool(rd2.get("locked", false)) else Color(0.55, 0.80, 0.9, 0.28)))
	_planet.call("set_territory_colors", tc)
	if keep != "": sel = region_index(keep)
	if sel < 0 and state != S.HOME: state = S.HOME; _t = 0.0; zoom = 0.0
	if sel >= 0: _build_region_panel()
	_dirty = true
	if is_inside_tree(): _layout(); _apply()

func region_index(id: String) -> int:
	for i in regions.size(): if (regions[i] as Dictionary)["id"] == id: return i
	return -1

func _add_pin(ri: int, kind: String, nm: String, lat: float, lon: float, locked: bool) -> void:
	var pn := Pin.new(); pn.visible = false
	var r := regions[ri] as Dictionary
	pn.col = UITheme.good() if not locked else (UITheme.C_WARN if not bool(r.get("free", true)) else UITheme.C_MUTED)
	if kind == "area" and locked: pn.col = UITheme.C_MUTED
	pn.text = nm
	var la := deg_to_rad(lat); var lo := deg_to_rad(lon)
	var pdir := Vector3(cos(la) * sin(lo), sin(la), cos(la) * cos(lo))
	pins.append({"node": pn, "dir": pdir, "r": _planet.call("surface_r", pdir) as float, "kind": kind, "region": ri, "locked": locked, "name": nm})
	pn.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT: _pin_clicked(ri, kind, nm))
	add_child(pn)

func _pin_clicked(ri: int, kind: String, nm: String) -> void:
	if kind == "region" and state == S.HOME: go_region(String((regions[ri] as Dictionary)["id"]))
	elif kind == "area" and state == S.REGION: _status_line("%s: %s" % [nm, "needs the DLC pack" if _area_locked(ri, nm) else "unlocked; pick a map on the left"])

func _area_locked(ri: int, nm: String) -> bool:
	for p in pins: if p["region"] == ri and p["kind"] == "area" and p["name"] == nm: return bool(p["locked"])
	return false

# ---- state machine ----
# Turns to a region and zooms in (called by a pin click, the Play button, or tests).
func go_region(id: String) -> bool:
	var i := region_index(id)
	if i < 0 or state == S.IN or state == S.OUT: return false
	sel = i; _planet.set_selected(i + 1)
	var pn := (regions[i] as Dictionary)["pin"] as Array
	_from_lon = _lon; _from_lat = _lat; _to_lon = deg_to_rad(float(pn[1])); _to_lat = deg_to_rad(float(pn[0]))
	_build_region_panel(); _set_news(i)
	state = S.IN; _t = 0.0; state_changed.emit(state); return true

# The region the globe faces right now (for Play with no pin picked).
func facing_region() -> String:
	return String((regions[_nearest_region()] as Dictionary)["id"]) if not regions.is_empty() else ""

func back() -> bool:
	if state != S.REGION: return false
	state = S.OUT; state_changed.emit(state); return true

# Capture helper for Steam shots and the trailer: hides every flat element, leaves the planet and stars.
func set_clean(on: bool) -> void:
	clean = on; _news_card.visible = not on; _shade.visible = not on; _dirty = true

# The news card steps aside while a text page (credits, creative start) is up on the left.
func set_news_visible(on: bool) -> void:
	_news_card.visible = on and not clean

func state_name() -> String: return ["home", "zooming in", "region", "zooming out"][state]

# Advances the machine; _process calls it, smoke calls it directly.
func tick(dt: float) -> void:
	_news_clock += dt
	if _news_clock > 8.0 and news_idx >= 0: _news_clock = 0.0; _news_page += 1; _set_news(news_idx)      # cycle the week-one feed
	_sun_a = fmod(_sun_a + dt * TAU / 90.0, TAU)                  # day/night sweep: one lap in 90 s so the night-side city lights come round
	var sd := Vector3(-sin(_sun_a + 0.8) * 0.9, 0.3, cos(_sun_a + 0.8) * 0.9 + 0.1).normalized()
	_planet.set_sun(sd)
	match state:
		S.HOME:
			_idle += dt
			if not _drag and _idle > 2.5:
				_lon += dt * 0.12; _lat = lerpf(_lat, 0.45, minf(1.0, dt * 0.8)); _dirty = true
			if not regions.is_empty():
				var n := _nearest_region()
				if n != news_idx: _set_news(n)
		S.IN:
			_t = minf(1.0, _t + dt / DUR); _dirty = true
			if _t >= 1.0: state = S.REGION; state_changed.emit(state)
		S.OUT:
			_t = maxf(0.0, _t - dt / DUR); _dirty = true
			if _t <= 0.0: state = S.HOME; sel = -1; _planet.set_selected(0); _lon = _from_lon; _lat = _from_lat; _idle = 0.0; _set_news(_nearest_region()); state_changed.emit(state)
	var e := _t * _t * (3.0 - 2.0 * _t)
	if state != S.HOME: zoom = e; _lon = lerp_angle(_from_lon, _to_lon, e) if state != S.REGION else _to_lon; _lat = lerpf(_from_lat, _to_lat, e)
	else: zoom = 0.0
	if _dirty: _apply(); _dirty = false

func _process(dt: float) -> void:
	if is_visible_in_tree(): tick(dt)

func _unhandled_key_input(ev: InputEvent) -> void:
	if state == S.REGION and ev.is_action_pressed("ui_cancel") and is_visible_in_tree(): back(); get_viewport().set_input_as_handled()

func _drag_input(ev: InputEvent) -> void:
	if state != S.HOME: return
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		var mb := ev as InputEventMouseButton
		if mb.pressed: _drag = true; _press_pos = mb.position; _moved = 0.0
		else:
			_drag = false
			if _moved < 6.0: var ri := _region_at_screen(mb.position); if ri >= 0: go_region(String((regions[ri] as Dictionary)["id"]))
		_idle = 0.0
	elif ev is InputEventMouseMotion:
		var mm := ev as InputEventMouseMotion
		if _drag:
			_moved += mm.relative.length(); _lon -= mm.relative.x * 0.003; _lat = clampf(_lat + mm.relative.y * 0.003, -1.1, 1.1); _idle = 0.0; _dirty = true
		else:
			var ri := _region_at_screen(mm.position)
			if ri + 1 != _hover: _hover = ri + 1; _planet.set_hover(_hover); mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if ri >= 0 else Control.CURSOR_ARROW

# Which region's territory is under the mouse (-1 = none): a ray against the planet sphere, then the territory map.
func _region_at_screen(pos: Vector2) -> int:
	if regions.is_empty(): return -1
	var ro := _cam.project_ray_origin(pos); var rd := _cam.project_ray_normal(pos)
	var oc := ro - _pivot.position; var r := _pivot.basis.x.length()
	var b := oc.dot(rd); var c := oc.dot(oc) - r * r; var disc := b * b - c
	if disc < 0.0: return -1
	var hit := ro + rd * (-b - sqrt(disc))
	var id := _planet.territory_at(_pivot.basis.inverse() * (hit - _pivot.position)) as int
	return id - 1 if id >= 1 and id <= regions.size() else -1

func _nearest_region() -> int:
	var cd := Vector3(cos(_lat) * sin(_lon), sin(_lat), cos(_lat) * cos(_lon)); var best := 0; var bd := -2.0
	for p in pins:
		if p["kind"] != "region": continue
		var dd := (p["dir"] as Vector3).dot(cd)
		if dd > bd: bd = dd; best = p["region"]
	return best

# ---- layout and drawing ----
func _layout() -> void:
	var s := size
	if s.y > 1.0: _halfw = _halfh * s.x / s.y
	_news_card.size = Vector2(_news_card.custom_minimum_size.x, 0)
	_region_panel.position = Vector2(46, maxf(24.0, (s.y - _region_panel.size.y) * 0.5)); _dirty = true

func _apply() -> void:
	var z := zoom
	var sc := lerpf(HOME_R, ZOOM_R, z)
	var rot := Basis(Vector3.RIGHT, _lat) * Basis(Vector3.UP, -_lon)
	_pivot.basis = rot.scaled(Vector3(sc, sc, sc))
	var k := (CAM_DIST + sc) / CAM_DIST                                       # the planet centre sits sc behind the z=0 plane, so its xy shrinks by this on screen
	_pivot.position = Vector3(lerpf(_halfw * 0.97 - HOME_A * _halfh, _halfw * 0.30, z) * k, lerpf(_halfh * (0.95 - HOME_A), 0.0, z) * k, -sc)
	_planet.set_zoom(z)
	var cp := _cam.position; var pp := _pivot.position
	var show_regions := state == S.HOME or (state != S.REGION and z < 0.6)
	for p in pins:
		var node := p["node"] as Pin; var kind := p["kind"] as String
		var a := 0.0
		if clean: node.visible = false; continue
		if kind == "region": a = clampf(1.0 - z * 2.5, 0.0, 1.0) if show_regions or state == S.IN else 0.0
		else: a = clampf((z - 0.7) / 0.3, 0.0, 1.0) if int(p["region"]) == sel else 0.0
		if a <= 0.01: node.visible = false; continue
		var wp := _pivot.basis * ((p["dir"] as Vector3) * float(p["r"])) + pp
		if (wp - pp).dot(cp - wp) <= 0.0: node.visible = false; continue
		var sp := _cam.unproject_position(wp)
		if state == S.HOME and _news_card.get_rect().grow(10.0).has_point(sp): node.visible = false; continue
		if sp.y < 56.0 or sp.y > size.y - 30.0 or sp.x > size.x - 170.0 or sp.x < 20.0: node.visible = false; continue      # keep pin labels inside the safe area      # no pin labels under the news card
		node.visible = true; node.modulate.a = a; node.position = sp - Vector2(17, 30)
	var e := zoom
	_news_card.position = Vector2(lerpf(size.x * 0.205, size.x - _news_card.size.x - 40.0, e), 14.0)
	_news_card.modulate.a = 1.0
	_region_panel.visible = e > 0.5 and sel >= 0; _region_panel.modulate.a = clampf((e - 0.75) / 0.25, 0.0, 1.0)
	_region_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_region_panel.position = Vector2(46, maxf(24.0, (size.y - _region_panel.size.y) * 0.5))

# ---- news ----
func _set_news(ri: int) -> void:
	if ri != news_idx: _news_page = 0; _news_clock = 0.0
	news_idx = ri
	for c in _news_box.get_children(): _news_box.remove_child(c); c.queue_free()      # out of the layout at once, so the card resizes
	if ri < 0 or ri >= regions.size(): return
	var r := regions[ri] as Dictionary
	var h := Widgets.label("NEWS  /  %s" % String(r["name"]).to_upper(), 13, Color(1, 1, 1, 0.5)); _news_box.add_child(soft(h))
	var nl := r.get("news", []) as Array
	var pick: Array = []
	for q in mini(3, nl.size()): pick.append(String(nl[(_news_page * 3 + q) % nl.size()]))
	if not world_news.is_empty(): pick.append(String(world_news[(ri + _news_page) % world_news.size()]))
	pick.sort_custom(func(x: String, y: String) -> bool: return x.substr(4).to_int() < y.substr(4).to_int())      # "Day N: ..." lines in day order
	for l in pick:
		var t := Widgets.label(String(l), 15, Color(1, 1, 1, 0.92)); t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; t.custom_minimum_size = Vector2(400, 0); _news_box.add_child(soft(t))
	_news_card.size = Vector2(_news_card.custom_minimum_size.x, 0)

func news_lines() -> Array:                # for tests: the labels now on the card
	var out := []
	for c in _news_box.get_children(): if c is Label and not c.is_queued_for_deletion(): out.append((c as Label).text)
	return out

# ---- the region view (left panel) ----
var _status: Label
func _status_line(t: String) -> void:
	if _status != null: _status.text = t

func _build_region_panel() -> void:
	for c in _rbox.get_children(): _rbox.remove_child(c); c.queue_free()
	if sel < 0: return
	var r := regions[sel] as Dictionary; var locked := bool(r.get("locked", false))
	var W := Color(1, 1, 1, 0.92); var M := Color(1, 1, 1, 0.62)
	_rbox.add_child(soft(Widgets.label(String(r["name"]), 56, Color.WHITE)))
	_rbox.add_child(soft(Widgets.label("Free region" if bool(r.get("free", true)) else ("DLC region" if not locked else "DLC region, not unlocked"), UITheme.FS, M if not locked else UITheme.C_WARN)))
	_rbox.add_child(_gap(14))
	for a in (r.get("areas", []) as Array):
		var al := bool((a as Dictionary).get("locked", false))
		_rbox.add_child(soft(Widgets.label(String((a as Dictionary)["name"]) + ("   locked" if al else ""), 18, M if al else W)))
	_rbox.add_child(_gap(18))
	var rid := String(r["id"]); var playable := ""
	for m in (r.get("maps", []) as Array):
		var md := m as Dictionary
		if not bool(md.get("soon", false)) and not locked: playable = String(md["id"]); break
	if playable != "":
		_rbox.add_child(item("Play Survival", func() -> void: start_map.emit(rid, playable, 0), "One survivor. Scavenge, hold out, grow.", 44))
		_rbox.add_child(soft(Widgets.label("Ashford County" if launch_map_live() else "Ashford city", 14, M)))
		_rbox.add_child(_gap(10))
	for m in (r.get("maps", []) as Array):
		var md := m as Dictionary; var mid := String(md["id"]); var soon := bool(md.get("soon", false))
		if mid == playable: continue
		var b := item("%s  %s" % [md["name"], "coming soon" if soon and not locked else String(md["size"]).to_lower()], func() -> void: start_map.emit(rid, mid, 0), "", 24)
		b.disabled = locked or soon; _rbox.add_child(b)
	var nb := item("Random maps  coming soon", func() -> void: pass, "A unique map for every player, from a seed", 24); nb.disabled = true
	if not locked: _rbox.add_child(nb)
	if locked: _rbox.add_child(soft(Widgets.label("Unlock this region with its DLC pack.", 14, UITheme.C_WARN)))
	_status = soft(Widgets.label("", 14, M)); _rbox.add_child(_status)
	_rbox.add_child(_gap(10)); _rbox.add_child(item("Back", func() -> void: back(), "", 34))
	_region_panel.size = Vector2(_region_panel.custom_minimum_size.x, 0); _dirty = true

static func soft(l: Label) -> Label:            # a dark soft edge so thin white type stays readable over the globe
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.06, 0.85)); l.add_theme_constant_override("outline_size", 5); return l

static func launch_map_live() -> bool:
	return OS.get_environment("GZ_MAP_FILE") == "" and FileAccess.file_exists(LAUNCH_MAP)

func _gap(h: int) -> Control:
	var c := Control.new(); c.custom_minimum_size = Vector2(0, h); return c
