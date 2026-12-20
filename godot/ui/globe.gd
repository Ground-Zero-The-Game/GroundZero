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
const Widgets := preload("res://ui/widgets.gd")
const DATA := "res://ui/regions.json"
enum S { HOME, IN, REGION, OUT }
const DUR := 1.1                       # seconds for the zoom in / out
const CAM_DIST := 5.0
const FOV := 40.0
const LAND_R := 1.012                  # land faces are raised; pins stand on them
const ZOOM_R := 6.0                    # planet radius (world units) when zoomed on a region
const SHADER_PLANET := """
shader_type spatial;
render_mode unshaded, cull_back;
uniform vec3 sun_dir = vec3(-0.45, 0.35, 0.82);
void fragment() {
	float nd = dot(NORMAL, normalize(sun_dir));
	float lit = clamp(nd * 0.85 + 0.3, 0.0, 1.0);
	float night = 1.0 - smoothstep(-0.05, 0.3, nd);
	float city = step(0.5, COLOR.a) * step(distance(UV, vec2(0.333)), 0.17);                  // warm dot in the middle of flagged land faces
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float term = exp(-pow(nd / 0.16, 2.0)) * 0.18;                                          // warm sunset band along the terminator (Atmosphere)
	float rimlit = 0.35 + 0.65 * smoothstep(-0.5, 0.4, nd);                                  // rim glow strongest on the sunny side
	ALBEDO = COLOR.rgb * (0.30 + 0.85 * lit) + vec3(1.0, 0.72, 0.32) * city * night * 1.6 + vec3(1.0, 0.5, 0.25) * term * (1.0 - step(0.8, COLOR.r + COLOR.g)) + vec3(0.18, 0.45, 1.0) * rim * 0.6 * rimlit;
}
"""
const SHADER_CLOUD := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 sun_dir = vec3(-0.45, 0.35, 0.82);
void fragment() {
	float lit = clamp(dot(NORMAL, normalize(sun_dir)) * 0.4 + 0.65, 0.5, 1.0);
	ALBEDO = vec3(0.93, 0.96, 1.0) * lit; ALPHA = 0.92;
}
"""
const SHADER_ATMO := """
shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never;
uniform float fade = 1.0;
uniform vec3 sun_dir = vec3(-0.45, 0.35, 0.82);
void fragment() {
	float a = pow(clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.6);
	float sd = dot(normalize(NORMAL), normalize(sun_dir));
	vec3 tint = mix(vec3(0.16, 0.42, 0.95), vec3(0.55, 0.78, 1.0), smoothstep(0.0, 0.8, sd));         // paler toward the sun
	tint = mix(tint, vec3(1.0, 0.55, 0.3), exp(-pow(sd / 0.2, 2.0)) * 0.45);                             // warm where day turns to night
	a *= 0.45 + 0.55 * smoothstep(-0.7, 0.3, sd);
	ALBEDO = tint * a * 1.3 * fade;
	ALPHA = a * fade;
}
"""

# One map pin: a small flag. Colour tells the state (free / paid / locked); hover brightens.
class Pin extends Control:
	var col := Color.WHITE
	var text := ""
	var hot := false
	func _init() -> void:
		custom_minimum_size = Vector2(24, 24); size = Vector2(24, 24); mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_entered.connect(func() -> void: hot = true; queue_redraw()); mouse_exited.connect(func() -> void: hot = false; queue_redraw())
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	func _draw() -> void:                                  # the Synty map_flag glyph (ui/art/icons), tinted by state
		var c := col.lightened(0.35) if hot else col
		draw_texture_rect(Widgets.icon_tex("map_flag"), Rect2(0, 0, 24, 24), false, c)
		if text != "": draw_string(get_theme_default_font(), Vector2(28, 17), text, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS_SMALL, UITheme.C_TEXT if hot else UITheme.C_MUTED.lightened(0.25))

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
var _drag: bool = false
var _dirty: bool = true
var _vp: SubViewport
var _cam: Camera3D
var _pivot: Node3D
var _atmo_mat: ShaderMaterial
var _planet_mat: ShaderMaterial
var _clouds: MeshInstance3D
var _cloud_mat: ShaderMaterial
var _sun_a: float = 0.0
var _land: Image
var _news_card: PanelContainer
var _news_box: VBoxContainer
var _region_panel: PanelContainer
var _rbox: VBoxContainer
var _seed_edit: LineEdit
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
	_planet_mat = ShaderMaterial.new(); var sp := Shader.new(); sp.code = SHADER_PLANET; _planet_mat.shader = sp
	var planet := MeshInstance3D.new(); planet.mesh = _build_planet(4); planet.material_override = _planet_mat; planet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _pivot.add_child(planet)
	var cm := ShaderMaterial.new(); var sc := Shader.new(); sc.code = SHADER_CLOUD; cm.shader = sc; _cloud_mat = cm
	_clouds = MeshInstance3D.new(); _clouds.mesh = _build_clouds(); _clouds.material_override = cm; _clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _pivot.add_child(_clouds)
	var sph2 := SphereMesh.new(); sph2.radius = 1.12; sph2.height = 2.24; sph2.radial_segments = 48; sph2.rings = 24
	_atmo_mat = ShaderMaterial.new(); var sa := Shader.new(); sa.code = SHADER_ATMO; _atmo_mat.shader = sa
	var atmo := MeshInstance3D.new(); atmo.mesh = sph2; atmo.material_override = _atmo_mat; atmo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _pivot.add_child(atmo)
	var drag := Control.new(); drag.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); drag.mouse_filter = Control.MOUSE_FILTER_STOP; drag.gui_input.connect(_drag_input); add_child(drag)
	_news_card = PanelContainer.new(); _news_card.custom_minimum_size = Vector2(420, 0); _news_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_news_card.add_theme_stylebox_override("panel", UITheme.frame_box("dogear", Color(0.05, 0.08, 0.13, 0.88)))
	_news_box = VBoxContainer.new(); _news_box.add_theme_constant_override("separation", 6); _news_card.add_child(_news_box); add_child(_news_card)
	_region_panel = PanelContainer.new(); _region_panel.custom_minimum_size = Vector2(400, 0); _region_panel.add_theme_stylebox_override("panel", UITheme.art_panel()); _region_panel.visible = false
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
	pins.append({"node": pn, "dir": Vector3(cos(la) * sin(lo), sin(la), cos(la) * cos(lo)), "kind": kind, "region": ri, "locked": locked, "name": nm})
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
	sel = i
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

func state_name() -> String: return ["home", "zooming in", "region", "zooming out"][state]

# Advances the machine; _process calls it, smoke calls it directly.
func tick(dt: float) -> void:
	_clouds.rotate_y(dt * 0.03)
	_sun_a = fmod(_sun_a + dt * TAU / 90.0, TAU)                  # day/night sweep: one lap in 90 s so the night-side city lights come round
	var sd := Vector3(-sin(_sun_a) * 0.9, 0.3, cos(_sun_a) * 0.9 + 0.1).normalized()
	_planet_mat.set_shader_parameter("sun_dir", sd); _atmo_mat.set_shader_parameter("sun_dir", sd); _cloud_mat.set_shader_parameter("sun_dir", sd)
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
			if _t <= 0.0: state = S.HOME; sel = -1; _lon = _from_lon; _lat = _from_lat; _idle = 0.0; _set_news(_nearest_region()); state_changed.emit(state)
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
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT: _drag = ev.pressed; _idle = 0.0
	elif ev is InputEventMouseMotion and _drag:
		_lon -= (ev as InputEventMouseMotion).relative.x * 0.006; _lat = clampf(_lat + (ev as InputEventMouseMotion).relative.y * 0.006, -1.1, 1.1); _idle = 0.0; _dirty = true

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
	var hs := _halfh * 0.78
	var sc := lerpf(hs, ZOOM_R, z)
	var rot := Basis(Vector3.RIGHT, _lat) * Basis(Vector3.UP, -_lon)
	_pivot.basis = rot.scaled(Vector3(sc, sc, sc))
	_pivot.position = Vector3(lerpf(_halfw * 0.50, _halfw * 0.18, z), lerpf(-_halfh * 0.36, 0.0, z), -ZOOM_R * z)
	_atmo_mat.set_shader_parameter("fade", 1.0 - z * 0.85); _clouds.visible = z < 0.25      # cloud shards only on the far view
	var cp := _cam.position; var pp := _pivot.position
	var show_regions := state == S.HOME or (state != S.REGION and z < 0.6)
	for p in pins:
		var node := p["node"] as Pin; var kind := p["kind"] as String
		var a := 0.0
		if kind == "region": a = clampf(1.0 - z * 2.5, 0.0, 1.0) if show_regions or state == S.IN else 0.0
		else: a = clampf((z - 0.7) / 0.3, 0.0, 1.0) if int(p["region"]) == sel else 0.0
		if a <= 0.01: node.visible = false; continue
		var wp := _pivot.basis * ((p["dir"] as Vector3) * LAND_R) + pp
		if (wp - pp).dot(cp - wp) <= 0.0: node.visible = false; continue
		var sp := _cam.unproject_position(wp)
		node.visible = true; node.modulate.a = a; node.position = sp - Vector2(12, 23)
	var e := zoom
	_news_card.position = Vector2(lerpf(size.x * 0.44, size.x - _news_card.size.x - 40.0, e), 36.0)
	_news_card.modulate.a = 1.0
	_region_panel.visible = e > 0.5 and sel >= 0; _region_panel.modulate.a = clampf((e - 0.75) / 0.25, 0.0, 1.0)
	_region_panel.mouse_filter = Control.MOUSE_FILTER_STOP if state == S.REGION else Control.MOUSE_FILTER_IGNORE
	_region_panel.position = Vector2(46, maxf(24.0, (size.y - _region_panel.size.y) * 0.5))

# ---- news ----
func _set_news(ri: int) -> void:
	news_idx = ri
	for c in _news_box.get_children(): c.queue_free()
	if ri < 0 or ri >= regions.size(): return
	var r := regions[ri] as Dictionary
	var h := Widgets.label("NEWS  |  %s" % String(r["name"]).to_upper(), UITheme.FS, UITheme.C_ACCENT); _news_box.add_child(h)
	for l in (r.get("news", []) as Array):
		var t := Widgets.label("- " + String(l), UITheme.FS_SMALL, UITheme.C_TEXT); t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; t.custom_minimum_size = Vector2(380, 0); _news_box.add_child(t)
	if not world_news.is_empty():
		var w := Widgets.label("WORLD: " + String(world_news[ri % world_news.size()]), UITheme.FS_SMALL, UITheme.C_MUTED); w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; w.custom_minimum_size = Vector2(380, 0); _news_box.add_child(w)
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
	for c in _rbox.get_children(): c.queue_free()
	if sel < 0: return
	var r := regions[sel] as Dictionary; var locked := bool(r.get("locked", false))
	_rbox.add_child(Widgets.label(String(r["name"]).to_upper(), 28, UITheme.C_ACCENT))
	var tag := "FREE REGION" if bool(r.get("free", true)) else ("DLC REGION (owned)" if not locked else "DLC REGION  -  not unlocked")
	_rbox.add_child(Widgets.label(tag, UITheme.FS_SMALL, UITheme.C_GOOD if not locked else UITheme.C_WARN))
	_rbox.add_child(Widgets.label("Areas", UITheme.FS, UITheme.C_MUTED))
	for a in (r.get("areas", []) as Array):
		var al := bool((a as Dictionary).get("locked", false))
		_rbox.add_child(Widgets.label(("[locked] " if al else "[open]   ") + String((a as Dictionary)["name"]), UITheme.FS_SMALL, UITheme.C_MUTED if al else UITheme.C_TEXT))
	_rbox.add_child(Widgets.label("Maps", UITheme.FS, UITheme.C_MUTED))
	for m in (r.get("maps", []) as Array):
		var md := m as Dictionary; var rid := String(r["id"]); var mid := String(md["id"])
		var b := Widgets.button("%s   [%s]" % [md["name"], String(md["size"]).to_upper()], func() -> void: start_map.emit(rid, mid, _current_seed()), "Maps are generated from the region recipe '%s'; for now this loads the starter map" % r.get("recipe", ""))
		b.disabled = locked; _rbox.add_child(b)
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 8); _rbox.add_child(row)
	row.add_child(Widgets.label("Seed", UITheme.FS_SMALL, UITheme.C_MUTED))
	_seed_edit = LineEdit.new(); _seed_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _seed_edit.text = str(_new_seed()); _seed_edit.tooltip_text = "Same seed, same map. Share it or type one in."; row.add_child(_seed_edit)
	row.add_child(Widgets.button("Reroll", func() -> void: _seed_edit.text = str(_new_seed())))
	var rid2 := String(r["id"])
	var nb := Widgets.button("New random map", func() -> void: start_map.emit(rid2, "random", _current_seed()), "A new map from the region recipe with the seed above"); nb.disabled = locked; _rbox.add_child(nb)
	if locked: _rbox.add_child(Widgets.label("Unlock this region with its DLC pack (store link comes with the globe layer).", UITheme.FS_SMALL, UITheme.C_WARN))
	_status = Widgets.label("", UITheme.FS_SMALL, UITheme.C_MUTED); _rbox.add_child(_status)
	_rbox.add_child(Widgets.button("Back", func() -> void: back()))
	_region_panel.size = Vector2(_region_panel.custom_minimum_size.x, 0); _dirty = true

func _new_seed() -> int: return randi() % 1000000
func _current_seed() -> int:
	return int(_seed_edit.text) if _seed_edit != null and _seed_edit.text.is_valid_int() else 0

# ---- the low-poly planet: an icosphere, flat shaded, face colours from a real land/sea mask (Natural Earth, public domain) ----
func _build_planet(subdiv: int) -> ArrayMesh:
	_land = load_land_mask()
	var tris := _icosphere(subdiv)
	var verts := PackedVector3Array(); var cols := PackedColorArray(); var uvs := PackedVector2Array(); var norms := PackedVector3Array()
	var bary := [Vector2(1, 0), Vector2(0, 1), Vector2(0, 0)]
	var raised := {}                                       # vertices touching a land face are raised together, so the mesh stays closed (no dark coast gaps)
	var i := 0
	while i < tris.size():
		var cn := (tris[i] + tris[i + 1] + tris[i + 2]).normalized()
		if _is_land(asin(cn.y), atan2(cn.x, cn.z)):
			for k in 3: raised[Vector3i((tris[i + k] * 4096.0).round())] = true
		i += 3
	i = 0
	while i < tris.size():
		var a := tris[i]; var b := tris[i + 1]; var c := tris[i + 2]; i += 3
		var cen := (a + b + c).normalized()
		var lat := asin(cen.y); var lon := atan2(cen.x, cen.z)
		var h := fposmod(sin(cen.x * 91.7 + cen.y * 47.3 + cen.z * 13.1) * 43758.5453, 1.0)         # stable per-face random
		var land := _is_land(lat, lon); var col: Color
		if land:
			var al := absf(lat)
			if al > deg_to_rad(66.0): col = Color(0.88, 0.92, 0.96)
			elif al > deg_to_rad(52.0) and h < 0.6: col = Color(0.30, 0.42, 0.30)
			elif al > deg_to_rad(12.0) and al < deg_to_rad(33.0) and h < 0.55: col = Color(0.76, 0.66, 0.42)       # desert band
			elif h < 0.45: col = Color(0.20, 0.40, 0.18)
			elif h < 0.75: col = Color(0.28, 0.48, 0.20)
			elif h < 0.9: col = Color(0.42, 0.36, 0.22)
			else: col = Color(0.50, 0.46, 0.34)
			col.a = 1.0 if (h > 0.86 and al < deg_to_rad(62.0)) else 0.0        # alpha = "has city lights"
		else:
			col = Color(0.03, 0.11, 0.30).lerp(Color(0.05, 0.18, 0.42), h) if absf(lat) < deg_to_rad(72.0) else Color(0.75, 0.85, 0.92)
			col.a = 0.0
		if raised.has(Vector3i((a * 4096.0).round())): a *= LAND_R
		if raised.has(Vector3i((b * 4096.0).round())): b *= LAND_R
		if raised.has(Vector3i((c * 4096.0).round())): c *= LAND_R
		var nrm := (b - a).cross(c - a).normalized()
		for k in 3: norms.append(nrm); cols.append(col); uvs.append(bary[k])
		verts.append(a); verts.append(c); verts.append(b)      # Godot front faces are clockwise
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts; arr[Mesh.ARRAY_NORMAL] = norms; arr[Mesh.ARRAY_COLOR] = cols; arr[Mesh.ARRAY_TEX_UV] = uvs
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); return m

# The land mask ships as JSON (base64 PNG): it works in patches, needs no import and cannot be git-ignored.
static func load_land_mask() -> Image:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://ui/globe_land.json"))
	if not (d is Dictionary): return null
	var img := Image.new()
	if img.load_png_from_buffer(Marshalls.base64_to_raw(String((d as Dictionary).get("png", "")))) != OK: return null
	return img

static func land_fraction(img: Image) -> float:
	if img == null: return 0.0
	var n := 0
	for y in img.get_height(): for x in img.get_width(): if img.get_pixel(x, y).r > 0.5: n += 1
	return float(n) / float(img.get_width() * img.get_height())

func face_count() -> int: return 20 * int(pow(4, 4))

func _is_land(lat: float, lon: float) -> bool:
	if _land == null: return false
	var x := clampi(int((lon / TAU + 0.5) * _land.get_width()), 0, _land.get_width() - 1)
	var y := clampi(int((0.5 - lat / PI) * _land.get_height()), 0, _land.get_height() - 1)
	return _land.get_pixel(x, y).r > 0.5

# Triangles (3 Vector3 per face, on the unit sphere) of an icosphere with `subdiv` subdivisions.
func _icosphere(subdiv: int) -> PackedVector3Array:
	var t := (1.0 + sqrt(5.0)) * 0.5
	var v: Array[Vector3] = []
	for p in [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0), Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]: v.append((p as Vector3).normalized())
	var f := [[0,11,5],[0,5,1],[0,1,7],[0,7,10],[0,10,11],[1,5,9],[5,11,4],[11,10,2],[10,7,6],[7,1,8],[3,9,4],[3,4,2],[3,2,6],[3,6,8],[3,8,9],[4,9,5],[2,4,11],[6,2,10],[8,6,7],[9,8,1]]
	var out := PackedVector3Array()
	for q in f: out.append(v[q[0]]); out.append(v[q[1]]); out.append(v[q[2]])
	for s in subdiv:
		var nx := PackedVector3Array(); var j := 0
		while j < out.size():
			var a := out[j]; var b := out[j + 1]; var c := out[j + 2]; j += 3
			var ab := ((a + b) * 0.5).normalized(); var bc := ((b + c) * 0.5).normalized(); var ca := ((c + a) * 0.5).normalized()
			nx.append_array(PackedVector3Array([a, ab, ca, ab, b, bc, ca, bc, c, ab, bc, ca]))
		out = nx
	return out

# A few low-poly cloud shards (flattened tetra-ish lumps) just above the surface, one mesh, drifting with the node.
func _build_clouds() -> ArrayMesh:
	var r := RandomNumberGenerator.new(); r.seed = 11
	var verts := PackedVector3Array(); var norms := PackedVector3Array()
	for n in 16:
		var cen := Vector3(r.randf_range(-1, 1), r.randf_range(-0.8, 0.8), r.randf_range(-1, 1)).normalized()
		var up := cen; var side := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized(); var fwd := up.cross(side)
		var sz := r.randf_range(0.07, 0.15)
		var base := [cen * 1.07 + side * sz, cen * 1.07 - side * sz * 0.6 + fwd * sz * 0.8, cen * 1.07 - side * sz * 0.6 - fwd * sz * 0.8]
		var top: Vector3 = cen * (1.07 + sz * 0.5)
		for k in 3:
			var p0: Vector3 = base[k]; var p1: Vector3 = base[(k + 1) % 3]
			var nn: Vector3 = (p1 - p0).cross(top - p0).normalized()
			verts.append(p0); verts.append(p1); verts.append(top); for q in 3: norms.append(nn)
		var nb: Vector3 = (base[1] - base[0]).cross(base[2] - base[0]).normalized() * -1.0
		verts.append(base[0]); verts.append(base[2]); verts.append(base[1]); for q in 3: norms.append(nb)
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = verts; arr[Mesh.ARRAY_NORMAL] = norms
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); return m
