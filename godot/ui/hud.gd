extends CanvasLayer
# In-game HUD (one node, drawn with the shared theme). main.gd calls `update_from(main)` once per frame.
# API for other threads (reach it as `main.hud_ui`):
#   toast(text, secs = 4.0, color = UITheme.C_TEXT)   short notification, stacks top-left under the status line
#   prompt(text)                                      interaction prompt under the crosshair ("" clears it), e.g. "[E] Open door"
#   damage_from(world_pos: Vector3)                   red arc on the screen edge pointing at the attacker
#   hit_marker(kill: bool)                            crosshair flick when a shot lands
#   item_prompt(item_id, count)                       "[E] Take <item> xN" plus its description, under the crosshair ("" id clears)
#   picked_up(item_id, count)                         "+2 Bottle of water" toast in the item's rarity colour
#   subtitle(text, secs = 1.6)                        sound caption, e.g. "[Gunshot]" (Settings > Sound captions); same text extends, not repeats
#   objectives                                        ui/objectives.gd: add(id, title, desc, goal), progress(id, n), complete(id); O toggles the list
#   search_begin(title) / search_progress(0..1) / search_end()   the "Searching <container>..." bar (ui/inv_ui.gd search_container drives it)
#   L opens the message log (every toast of this session)
# Settings used: crosshair (0 Cross, 1 Dot, 2 Off), hint (compact controls line). Both live in ui/settings.gd.
const UITheme := preload("res://ui/theme.gd")
const Widgets := preload("res://ui/widgets.gd")
const Items := preload("res://ui/items.gd")
const Objectives := preload("res://ui/objectives.gd")
const Minimap := preload("res://ui/minimap.gd")
const GameMode := preload("res://ui/game_mode.gd")
const Visuals := preload("res://ui/gear_visuals.gd")
const MAX_TOASTS := 4
const ARCS := 4
const HINT := "F1  controls"
const HELP := "WASD  move\nShift  sprint\nCtrl  crouch\nLMB  fire\nRMB  aim\nR  reload\nE  interact\nI  gear\nV  change view\nTab  RTS view\nO  objectives\nL  messages\nEsc  menu\nF1  close this"
var root: Control
var _hp_box: Control
var _wp_box: Control
var _hp_bar: ProgressBar
var _hp_label: Label
var _status_row: HBoxContainer
var _statuses: Dictionary = {}            # status id -> icon (ui/art/icons/<id>.png)
var _reserve_label: Label
var _flash: float = 0.0                   # hp bar flash after a hit
var _clock: float = 0.0
var _weapon_icon: TextureRect
var _weapon_label: Label
var _ammo_label: Label
var _status: Label
var _corner: Label
var _hint: Label
var _help: PanelContainer
var _prompt: Label
var _banner: Label
var _compass: Control
var _compass_tex: Texture2D
var _heading: float = -999.0
var _cross: Control
var _toasts: Array[Label] = []
var _toast_t: Array[float] = []
var _toast_box: VBoxContainer
var _arcs: Array[ColorRect] = []
var _arc_t: Array[float] = []
var _arc_ang: Array[float] = []
var objectives := Objectives.new()
var minimap: Minimap
var _log: Array[String] = []
var _log_panel: PanelContainer
var _log_label: Label
var _obj_panel: PanelContainer
var _obj_label: Label
var _obj_shown: bool = true
var _sub: Label
var _sub_t: float = 0.0
var _item_tip: Label
var _search_box: VBoxContainer
var _search_label: Label
var _search_bar: ProgressBar
var _vignette: ColorRect
var _vig_t: float = 0.0
var _mark_t: float = 0.0
var _mark_kill: bool = false
var _last_hp: float = -1.0
var _cache := {}                     # last text per label: a label is only rewritten when its text changes
var _fps_t: float = 0.0
var _cross_on: bool = true

func _ready() -> void:
	layer = 5
	root = Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UITheme.get_theme(); add_child(root)
	# status (top-left) and corner (top-right)
	_status = _lbl(Vector2(16, 12), UITheme.FS); _toast_box = VBoxContainer.new(); _toast_box.position = Vector2(16, 44)
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(_toast_box)
	for i in MAX_TOASTS:
		var t := Widgets.label("", 18); t.visible = false; _toast_box.add_child(t); _toasts.append(t); _toast_t.append(0.0)
	_corner = _lbl(Vector2.ZERO, UITheme.FS_SMALL); _corner.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_corner.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; _corner.custom_minimum_size = Vector2(260, 0); _corner.position = Vector2(-276, 10)
	_corner.add_theme_color_override("font_color", UITheme.C_MUTED)
	# health (bottom-left)
	var hpp := _corner_box(Control.PRESET_BOTTOM_LEFT, "dogear"); var hp := VBoxContainer.new(); hpp.add_child(hp)
	_status_row = HBoxContainer.new(); _status_row.add_theme_constant_override("separation", 4); hp.add_child(_status_row)           # status icons (pooled, shown on demand)
	_hp_label = Widgets.label("", 18); hp.add_child(_hp_label)
	_hp_bar = Widgets.progress(UITheme.C_GOOD, Vector2(240, 14)); hp.add_child(_hp_bar); _hp_box = hpp
	# weapon + ammo (bottom-right)
	var wpp := _corner_box(Control.PRESET_BOTTOM_RIGHT, "dogear"); var wp := VBoxContainer.new(); wpp.add_child(wp); wp.custom_minimum_size = Vector2(240, 0)
	_weapon_icon = Widgets.icon("rifle", 56); _weapon_icon.size_flags_horizontal = Control.SIZE_SHRINK_END; wp.add_child(_weapon_icon)
	_weapon_label = Widgets.label("", 16, UITheme.C_MUTED); _weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; wp.add_child(_weapon_label)
	_ammo_label = Widgets.label("", 34, UITheme.C_ACCENT); _ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; wp.add_child(_ammo_label)
	_reserve_label = Widgets.label("", 14, UITheme.C_MUTED); _reserve_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; wp.add_child(_reserve_label); _wp_box = wpp
	# controls hint (bottom-centre)
	_hint = Widgets.label(HINT, UITheme.FS_SMALL, UITheme.C_MUTED); _hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _hint.custom_minimum_size = Vector2(900, 0); _hint.position = Vector2(-450, -26); root.add_child(_hint)
	_hint_box = PanelContainer.new(); _hint_box.mouse_filter = Control.MOUSE_FILTER_IGNORE; _hint_box.visible = false
	_hint_box.add_theme_stylebox_override("panel", UITheme.box(Color(0.03, 0.05, 0.09, 0.88), UITheme.C_ACCENT, 0, 14))      # dark pill: readable on any sky
	_hint_label = Widgets.label("", UITheme.FS, UITheme.C_TEXT); _hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _hint_box.add_child(_hint_label); root.add_child(_hint_box)
	_hint_box.resized.connect(_place_hint); root.resized.connect(_place_hint)      # also on window / UI-scale changes
	_help = Widgets.panel(Vector2(260, 0)); _help.set_anchors_preset(Control.PRESET_CENTER); _help.position = Vector2(-130, -190); _help.visible = false; _help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_help.add_child(Widgets.label(HELP, UITheme.FS)); root.add_child(_help)
	# compass strip (top centre): the pack's bar with N/E/S/W marks sliding past a centre notch; redrawn only when the heading changes
	_compass = Control.new(); _compass.set_anchors_preset(Control.PRESET_CENTER_TOP); _compass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_compass.offset_left = -210; _compass.offset_right = 210; _compass.offset_top = 10; _compass.offset_bottom = 44; root.add_child(_compass)
	if ResourceLoader.exists("res://ui/art/frames/compass_bar.png"): _compass_tex = load("res://ui/art/frames/compass_bar.png") as Texture2D
	_compass.draw.connect(_draw_compass)
	# crosshair, prompt, death banner (centre)
	_cross = Control.new(); _cross.set_anchors_preset(Control.PRESET_CENTER); _cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cross.draw.connect(_draw_cross); root.add_child(_cross)
	_prompt = Widgets.label("", 20, UITheme.C_ACCENT); _prompt.set_anchors_preset(Control.PRESET_CENTER); _prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.custom_minimum_size = Vector2(500, 0); _prompt.position = Vector2(-250, 60); root.add_child(_prompt)
	_banner = Widgets.label("YOU DIED  -  press R to restart", 40, UITheme.C_BAD); _banner.set_anchors_preset(Control.PRESET_CENTER); _banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.custom_minimum_size = Vector2(900, 0); _banner.position = Vector2(-450, -120); _banner.visible = false; root.add_child(_banner)
	# subtitles (bottom-centre), item tooltip (under the prompt)
	_sub = Widgets.label("", 20); _sub.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); _sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.custom_minimum_size = Vector2(700, 0); _sub.position = Vector2(-350, -150); _sub.visible = false; root.add_child(_sub)
	_item_tip = Widgets.label("", UITheme.FS_SMALL, UITheme.C_MUTED); _item_tip.set_anchors_preset(Control.PRESET_CENTER); _item_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_item_tip.custom_minimum_size = Vector2(500, 0); _item_tip.position = Vector2(-250, 88); root.add_child(_item_tip)
	# objectives tracker (right, under the corner) and the message log (centre-left, toggled with L)
	_obj_panel = Widgets.panel(Vector2(250, 0)); _obj_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT); _obj_panel.position = Vector2(-266, 40); _obj_panel.visible = false
	_obj_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE; _obj_label = Widgets.label("", UITheme.FS_SMALL); _obj_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _obj_panel.add_child(_obj_label); root.add_child(_obj_panel)
	objectives.changed.connect(_refresh_objectives); _refresh_objectives()
	_log_panel = Widgets.panel(Vector2(420, 0)); _log_panel.set_anchors_preset(Control.PRESET_CENTER_LEFT); _log_panel.position = Vector2(16, -160); _log_panel.visible = false
	_log_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE; _log_label = Widgets.label("", 14); _log_panel.add_child(_log_label); root.add_child(_log_panel)
	minimap = Minimap.new(); root.add_child(minimap); minimap.setup(get_parent())
	# search progress (centre, under the prompt)
	_search_box = VBoxContainer.new(); _search_box.set_anchors_preset(Control.PRESET_CENTER); _search_box.position = Vector2(-130, 120); _search_box.custom_minimum_size = Vector2(260, 0)
	_search_box.mouse_filter = Control.MOUSE_FILTER_IGNORE; _search_box.visible = false; root.add_child(_search_box)
	_search_label = Widgets.label("", 18, UITheme.C_ACCENT); _search_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _search_box.add_child(_search_label)
	_search_bar = Widgets.progress(UITheme.C_ACCENT, Vector2(260, 12)); _search_box.add_child(_search_bar)
	# damage feedback: screen-edge flash + direction arcs
	_vignette = ColorRect.new(); _vignette.set_anchors_preset(Control.PRESET_FULL_RECT); _vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.color = Color(0.7, 0.05, 0.03, 0.0); root.add_child(_vignette)
	for i in ARCS:
		var a := ColorRect.new(); a.size = Vector2(90, 10); a.pivot_offset = Vector2(45, 5); a.color = Color(0.85, 0.1, 0.08, 0.0); a.visible = false
		a.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(a); _arcs.append(a); _arc_t.append(0.0); _arc_ang.append(0.0)

# A HUD box anchored to a bottom corner, growing inwards from it, drawn with a Synty frame shape.
func _corner_box(preset: int, frame: String) -> PanelContainer:
	var pc := PanelContainer.new(); pc.mouse_filter = Control.MOUSE_FILTER_IGNORE; pc.add_theme_stylebox_override("panel", UITheme.frame_box(frame))
	pc.set_anchors_preset(preset as Control.LayoutPreset)
	var left := preset == Control.PRESET_BOTTOM_LEFT
	pc.offset_left = 14 if left else -14; pc.offset_right = 14 if left else -14; pc.offset_top = -12; pc.offset_bottom = -12
	pc.grow_horizontal = Control.GROW_DIRECTION_END if left else Control.GROW_DIRECTION_BEGIN; pc.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(pc); return pc

func _lbl(pos: Vector2, size: int) -> Label:
	var l := Widgets.label("", size); l.position = pos; root.add_child(l); return l

# --- API ------------------------------------------------------------------------
func toast(text: String, secs: float = 4.0, color: Color = UITheme.C_TEXT) -> void:
	_log.append(text)
	if _log.size() > 40: _log.pop_front()
	var slot := 0
	for i in MAX_TOASTS:                         # first free slot, else the oldest one
		if _toast_t[i] <= 0.0: slot = i; break
		if _toast_t[i] < _toast_t[slot]: slot = i
	var l := _toasts[slot]; l.text = text; l.visible = true; l.add_theme_color_override("font_color", color)
	_toast_t[slot] = secs; _toast_box.move_child(l, _toast_box.get_child_count() - 1)

func item_prompt(id: String, n: int = 1) -> void:
	if id == "": prompt(""); _item_tip.text = ""; return
	var d := Items.def(id)
	prompt("[E] Take %s%s" % [d["name"], (" x%d" % n) if n > 1 else ""]); _item_tip.text = "%s   %.1f kg" % [d["desc"], (d["weight"] as float) * n]

# Status icons above the health bar: set_status("status_bleeding", true). Any id from ui/art/icons works (status_*, stance_crouch ...).
# Colour: pass `tint`, default is the warning colour. Systems (needs, wounds) call this when they start/stop; HUD sets crouch, suppressed,
# encumbered and low health itself.
func set_status(id: String, on: bool, tint: Color = UITheme.C_WARN) -> void:
	var icon := _statuses.get(id) as TextureRect
	if icon == null:
		if not on: return
		icon = Widgets.icon(id, 30, tint, id.trim_prefix("status_").trim_prefix("stance_").capitalize()); _status_row.add_child(icon); _statuses[id] = icon
	icon.modulate = tint; icon.visible = on

func picked_up(id: String, n: int = 1) -> void:
	toast("+%d %s" % [n, Items.def(id)["name"]], 2.5, Items.color_of(id))

func subtitle(text: String, secs: float = 1.6) -> void:
	if not _subtitles_on: return
	_sub.text = text; _sub.visible = true; _sub_t = secs

func _refresh_objectives() -> void:
	var lines: PackedStringArray = []
	for o in objectives.active():
		var c := (" (%d/%d)" % [o["have"], o["goal"]]) if (o["goal"] as int) > 0 else ""
		lines.append("%s%s%s" % [o["title"], c, ("\n" + (o["desc"] as String)) if o["desc"] != "" else ""])
	_obj_label.text = "OBJECTIVES  (O)\n\n" + "\n\n".join(lines) if not lines.is_empty() else ""
	_obj_panel.visible = _obj_shown and not lines.is_empty()

func search_begin(title: String) -> void:
	_search_label.text = "Searching %s..." % title; _search_bar.value = 0.0; _search_box.visible = true; prompt("")

func search_progress(f: float) -> void: _search_bar.value = clampf(f, 0.0, 1.0)
func search_end() -> void: _search_box.visible = false

# First-minute onboarding: each hint shows once ever (remembered in user://settings.cfg [hints]), only one at a time, no permanent bar.
const ONBOARD_GAP := 8.0
const HINTS := {"move": "WASD to move, mouse to look, Shift to sprint", "interact": "E interacts: open doors, take items, search. Hold E on a survivor to talk",
	"reload": "Press R to reload", "health": "Hurt: use food or meds from the Gear screen (I)", "rts": "Tab opens the RTS view, F1 lists every control"}
var _seen: Dictionary = {}
var _seen_loaded: bool = false
var _play_t: float = 0.0
var _hint_gap: float = 0.0
var _hint_box: PanelContainer
var _hint_label: Label
var _hint_t: float = 0.0
func hint_once(id: String, text: String, secs: float = 6.0) -> bool:      # true when it was shown now
	if not _seen_loaded:
		_seen_loaded = true; var cf := ConfigFile.new(); cf.load("user://settings.cfg")
		for k: String in cf.get_section_keys("hints") if cf.has_section("hints") else PackedStringArray(): _seen[k] = true
	if _seen.has(id) or _hint_gap > 0.0 or GameMode.creative: return false
	_seen[id] = true; _hint_gap = ONBOARD_GAP
	var cf2 := ConfigFile.new(); cf2.load("user://settings.cfg"); cf2.set_value("hints", id, true); cf2.save("user://settings.cfg")
	var fit := minf(_hint_label.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS).x + 2.0, root.size.x - 80.0)      # one line; wraps only when the screen is too narrow
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _hint_label.custom_minimum_size.x = fit
	_hint_label.text = text; _hint_box.visible = true; _hint_box.reset_size(); _place_hint.call_deferred(); _hint_t = secs; _log.append(text); return true

func _place_hint() -> void:
	var up := 150.0 if (root.size.x + _hint_box.size.x) * 0.5 < root.size.x - 280.0 else 200.0      # a wide pill (large UI scale) clears the ammo box
	_hint_box.position = Vector2((root.size.x - _hint_box.size.x) * 0.5, root.size.y - up - _hint_box.size.y).round()

func _onboard(dt: float, hp: float, maxhp: float) -> void:
	if _hint_t > 0.0:
		_hint_t -= dt
		if _hint_t <= 0.0: _hint_box.visible = false
	if not root.visible or get_tree().paused: return
	_play_t += dt; _hint_gap = maxf(0.0, _hint_gap - dt)
	if _play_t > 2.0: hint_once("move", HINTS["move"] as String)
	elif _prompt.text.begins_with("[E]"): hint_once("interact", HINTS["interact"] as String)
	if _ammo_label.text.begins_with("EMPTY"): hint_once("reload", HINTS["reload"] as String)
	if hp < maxhp * 0.5: hint_once("health", HINTS["health"] as String)
	if _play_t > 40.0: hint_once("rts", HINTS["rts"] as String)

func prompt(text: String) -> void:
	if _prompt.text != text: _prompt.text = text

func hit_marker(kill: bool) -> void:
	_mark_kill = kill; _mark_t = 0.18 if kill else 0.09; _cross.queue_redraw()

func damage_from(world_pos: Vector3) -> void:
	_vig_t = 0.35
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var rel := cam.global_transform.affine_inverse() * world_pos
	var ang := atan2(rel.x, -rel.z)              # 0 = straight ahead, + = to the right
	var slot := 0
	for i in ARCS:
		if _arc_t[i] <= 0.0: slot = i; break
		if _arc_t[i] < _arc_t[slot]: slot = i
	_arc_t[slot] = 0.9; _arc_ang[slot] = ang; _arcs[slot].visible = true

# --- per frame ------------------------------------------------------------------
func update_from(main: Node, dt: float) -> void:
	var p := main.get("player") as Node
	if p == null: return
	if _st.is_empty(): _st = (main.get("pause_menu") as Node).get("settings").v         # the live settings dictionary: fetched once
	var st := _st
	var rts := main.get("rts") as bool
	var dead := p.get("dead") as bool
	var weapon := p.get("weapon") as Node
	var hp := p.get("hp") as float
	var maxhp := (p.get("stats") as Resource).get("max_hp") as float
	_count_t -= dt                                  # counting zombies walks the whole horde: 4 times a second is plenty
	if _count_t <= 0.0:
		_count_t = 0.25; _alive = 0
		_slow_update(main, p, hp, maxhp); _onboard(0.25, hp, maxhp)
		for z in (main.get("zombies") as Array):
			if is_instance_valid(z) and not (z.get("dead") as bool): _alive += 1
		var sim_n := get_tree().get_first_node_in_group("zombie_sim")
		if sim_n != null: _alive += sim_n.call("crowd_drawn") as int          # the far crowd is drawn too: the counter says what is on screen
	var alive := _alive
	var fp := p.get("fp") as bool
	var mode := "RTS VIEW" if rts else ("FIRST PERSON" if fp else "THIRD PERSON")
	var sup := "   SUPPRESSED" if (weapon.get("suppressed") as bool) else ""
	var ks := alive * 16 + (1 if rts else 0) + (2 if fp else 0) + (4 if sup != "" else 0) + (8 if GameMode.creative else 0)
	if ks != _key_status: _key_status = ks; _status.text = "Zombies %d   [%s]%s%s" % [alive, mode, sup, "   CREATIVE" if GameMode.creative else ""]       # rebuilt only when something in it changed
	_banner.visible = dead
	_hp_box.visible = not rts; _wp_box.visible = not rts            # the RTS bar shows each member's health and ammo instead
	_hp_bar.value = clampf(hp / maxhp, 0.0, 1.0)
	var low := hp < maxhp * 0.3
	if low != _hp_low or not _cache.has("hpinit"):
		_hp_low = low; _cache["hpinit"] = true
		_hp_bar.add_theme_stylebox_override("fill", UITheme.box(UITheme.bad() if low else UITheme.good(), UITheme.C_BORDER, 0, 0))
	if int(hp) != _key_hp: _key_hp = int(hp); _hp_label.text = "HP %d" % int(hp)
	var ws := weapon.get("stats") as Resource
	var wname := ws.get("display_name") as String
	if _cache.get("wn", "") != wname: _weapon_icon.texture = Widgets.icon_tex(wname.to_lower().replace(" ", "_"))
	_txt(_weapon_label, "wn", wname)
	var reloading := weapon.call("is_reloading") as bool
	var am := weapon.get("ammo") as int; var mag := ws.get("mag_size") as int
	var low_ammo := not GameMode.creative and am <= maxi(2, mag / 4)
	var ka := am * 4096 + mag * 4 + (1 if reloading else 0) + (2 if GameMode.creative else 0) + (1 << 30 if low_ammo else 0)
	if ka != _key_ammo:
		_key_ammo = ka
		_ammo_label.text = "RELOADING" if reloading else ("INF" if GameMode.creative else ("EMPTY  (R)" if am == 0 else "%d / %d" % [am, mag]))
		_ammo_label.add_theme_color_override("font_color", UITheme.bad() if low_ammo else UITheme.C_ACCENT)
	_hint.visible = (st["hint"] as bool) and not dead and not rts          # the RTS view prints its own key line
	_subtitles_on = st["subtitles"] as bool
	minimap.visible = (st["minimap"] as bool) and rts and not dead
	_obj_panel.position.y = 250.0 if minimap.visible else 40.0
	if _sub_t > 0.0:
		_sub_t -= dt
		if _sub_t <= 0.0: _sub.visible = false
	# damage: any hp drop flashes the edge and points at the nearest zombie within 4 m
	if _last_hp >= 0.0 and hp < _last_hp - 0.01 and not dead:
		var best: Node3D = null; var bd := 16.0
		for z in (main.get("zombies") as Array):
			if is_instance_valid(z) and not (z.get("dead") as bool):
				var d := (z as Node3D).global_position.distance_squared_to((p as Node3D).global_position)
				if d < bd: bd = d; best = z as Node3D
		_flash = 0.35
		if best: damage_from(best.global_position)
		else: _vig_t = 0.35
	_last_hp = hp
	var show_compass := (st["compass"] as bool) and not rts and not dead
	if show_compass != _compass.visible: _compass.visible = show_compass
	if show_compass:
		var hd := fposmod(-rad_to_deg(p.get("yaw") as float), 360.0)          # clockwise from north (-Z)
		if absf(fposmod(hd - _heading + 180.0, 360.0) - 180.0) >= 1.0: _heading = hd; _compass.queue_redraw()
	# crosshair visibility and style
	var want := not rts and not dead and not ((p.get("fp") as bool) and (p.get("aiming") as bool)) and (st["crosshair"] as int) != 2
	if want != _cross_on or _cross_style != (st["crosshair"] as int): _cross_on = want; _cross_style = st["crosshair"] as int; _cross.queue_redraw()
	# timers
	if _mark_t > 0.0:
		_mark_t -= dt
		if _mark_t <= 0.0: _cross.queue_redraw()
	_clock += dt
	_vig_t = maxf(_vig_t - dt, 0.0)
	var ratio := hp / maxhp                                              # low health: a red edge that pulses and grows as it gets worse
	var low_a := 0.0
	if ratio < 0.35 and not dead: low_a = (0.35 - ratio) / 0.35 * 0.5 * (0.8 + 0.2 * sin(_clock * 3.0))
	var va := maxf(_vig_t * 0.6, low_a)
	if absf(va - _vignette.color.a) > 0.004: _vignette.color.a = va
	if _flash > 0.0:
		_flash = maxf(_flash - dt, 0.0); _hp_bar.modulate = Color(1, 1, 1).lerp(Color(2.2, 2.2, 2.2), _flash / 0.35)
	for i in MAX_TOASTS:
		if _toast_t[i] > 0.0:
			_toast_t[i] -= dt
			if _toast_t[i] <= 0.0: _toasts[i].visible = false
			elif _toast_t[i] < 0.6: _toasts[i].modulate.a = _toast_t[i] / 0.6
			else: _toasts[i].modulate.a = 1.0
	for i in ARCS:
		if _arc_t[i] > 0.0:
			_arc_t[i] -= dt
			var a := _arcs[i]
			if _arc_t[i] <= 0.0: a.visible = false; continue
			var c := get_viewport().get_visible_rect().size * 0.5; var ang := _arc_ang[i]
			a.position = c + Vector2(sin(ang), -cos(ang)) * minf(c.x, c.y) * 0.8 - a.pivot_offset; a.rotation = ang
			a.color.a = clampf(_arc_t[i] / 0.9, 0.0, 1.0) * 0.85
	# corner: version + fps, twice a second
	_fps_t -= dt
	if _fps_t <= 0.0:
		_fps_t = 0.5; _txt(_corner, "corner", "v%s   %d FPS" % [main.get("version") as String, Engine.get_frames_per_second()])

var _st: Dictionary = {}
var _key_status: int = -1
var _key_ammo: int = -1
var _key_hp: int = -1
var _cross_style: int = 0
var _count_t: float = 0.0
var _alive: int = 0
var _subtitles_on: bool = true
var _hp_low: bool = false

# 4 Hz: things that need a lookup or a loop (spare ammo from the inventory, automatic status icons).
func _slow_update(main: Node, p: Node, hp: float, maxhp: float) -> void:
	var inv: RefCounted = main.get("player_inv")
	var weapon := p.get("weapon") as Node
	var wid := ((weapon.get("stats") as Resource).get("display_name") as String).to_lower().replace(" ", "_")
	var ammo_id := Items.def(wid).get("ammo", "") as String
	var spare := (inv.call("count", ammo_id) as int) if (inv != null and ammo_id != "") else 0
	var txt := "" if ammo_id == "" or GameMode.creative else "spare: %d %s" % [spare, "box" if spare == 1 else "boxes"]
	if txt != _reserve_label.text: _reserve_label.text = txt
	_reserve_label.add_theme_color_override("font_color", UITheme.bad() if (ammo_id != "" and spare == 0 and not GameMode.creative) else UITheme.C_MUTED)
	var sk := p.get("skeleton") as Skeleton3D
	if sk != null: Visuals.set_first_person(sk.get_parent(), p.get("fp") as bool)             # head gear would block the first-person camera
	set_status("stance_crouch", p.get("crouch") as bool, UITheme.C_TEXT)
	set_status("status_suppressed", weapon.get("suppressed") as bool, UITheme.C_TEXT)
	var heavy := inv != null and (inv.get("max_weight") as float) > 0.0 and (inv.call("weight") as float) > 0.9 * (inv.get("max_weight") as float)
	set_status("status_encumbered", heavy, UITheme.C_WARN)
	set_status("status_health", hp < maxhp * 0.3, UITheme.bad())

func _txt(l: Label, key: String, text: String) -> void:
	if _cache.get(key, "") != text: _cache[key] = text; l.text = text

const RETICLES := ["reticle_cross", "reticle_dot", "", "reticle_ring", "reticle_bracket"]     # by crosshair setting; sprites from the Synty Military HUD pack
var _reticle_tex: Dictionary = {}

func _reticle(style: int) -> Texture2D:
	var name: String = RETICLES[clampi(style, 0, RETICLES.size() - 1)]
	if name == "": return null
	if not _reticle_tex.has(name):
		var path := "res://ui/art/frames/%s.png" % name
		_reticle_tex[name] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _reticle_tex[name] as Texture2D

const COMPASS_SPAN := 140.0               # degrees visible across the strip
func _draw_compass() -> void:
	var w := _compass.size.x; var h := _compass.size.y
	if _compass_tex != null: _compass.draw_texture_rect(_compass_tex, Rect2(0, h - 10, w, 10), false, Color(1, 1, 1, 0.55))
	var f := ThemeDB.fallback_font
	for d in range(0, 360, 15):                                   # a tick every 15 degrees, letters at the eight main directions
		var rel := fposmod(float(d) - _heading + 180.0, 360.0) - 180.0
		if absf(rel) > COMPASS_SPAN * 0.5: continue
		var x := w * 0.5 + rel / COMPASS_SPAN * w
		var fade := 1.0 - absf(rel) / (COMPASS_SPAN * 0.5) * 0.6
		var label := {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SW", 270: "W", 315: "NW"}.get(d, "") as String
		if label != "": _compass.draw_string(f, Vector2(x - 12, h - 14), label, HORIZONTAL_ALIGNMENT_CENTER, -1, 18 if label.length() == 1 else 14, Color(UITheme.C_ACCENT.r, UITheme.C_ACCENT.g, UITheme.C_ACCENT.b, fade) if label == "N" else Color(UITheme.C_TEXT.r, UITheme.C_TEXT.g, UITheme.C_TEXT.b, fade))
		else: _compass.draw_line(Vector2(x, h - 10), Vector2(x, h - 4), Color(1, 1, 1, 0.45 * fade), 1.0)
	_compass.draw_colored_polygon(PackedVector2Array([Vector2(w * 0.5 - 5, 0), Vector2(w * 0.5 + 5, 0), Vector2(w * 0.5, 7)]), UITheme.C_ACCENT)

func _draw_cross() -> void:
	if not _cross_on: return
	var col := Color.WHITE
	if _mark_t > 0.0:
		col = Color(1, 0.25, 0.2) if _mark_kill else Color.WHITE
		var s := 14.0 if _mark_kill else 10.0           # the hit marker: four diagonal ticks around the centre
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			_cross.draw_line(d * 5.0, d * s, col, 2.0)
	var tex := _reticle(_cross_style)
	if tex != null:
		var sz := 30.0 if _cross_style != 3 and _cross_style != 4 else 44.0
		_cross.draw_texture_rect(tex, Rect2(Vector2(-sz, -sz) * 0.5, Vector2(sz, sz)), false, Color(1, 1, 1, 0.92))
	elif _cross_style == 1: _cross.draw_circle(Vector2.ZERO, 2.0, Color(1, 1, 1, 0.9))
	else:
		for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			_cross.draw_line(d * 4.0, d * 11.0, Color(0, 0, 0, 0.6), 4.0); _cross.draw_line(d * 4.0, d * 11.0, Color(1, 1, 1, 0.9), 2.0)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and (e as InputEventKey).pressed and not (e as InputEventKey).echo:
		if (e as InputEventKey).keycode == KEY_F2:
			root.visible = not root.visible; get_viewport().set_input_as_handled()
			var br: Node = get_parent().get("bug_report")                # the red REC dot goes too, so captures are clean
			if br != null and br.get("_dot") != null: (br.get("_dot") as Label).modulate.a = 1.0 if root.visible else 0.0      # F2: hide the whole HUD (screenshots, trailer)
		elif e.is_action_pressed("log"):
			_log_panel.visible = not _log_panel.visible
			if _log_panel.visible: _log_label.text = "MESSAGES  (L)\n" + ("\n".join(_log.slice(maxi(0, _log.size() - 14))) if not _log.is_empty() else "(none yet)")
		elif e.is_action_pressed("objectives"): _obj_shown = not _obj_shown; _refresh_objectives()
	if e is InputEventKey and (e as InputEventKey).pressed and not (e as InputEventKey).echo and (e as InputEventKey).keycode == KEY_F1:
		_help.visible = not _help.visible
