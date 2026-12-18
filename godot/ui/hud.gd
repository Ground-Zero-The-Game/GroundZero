extends CanvasLayer
# In-game HUD (one node, drawn with the shared theme). main.gd calls `update_from(main)` once per frame.
# API for other threads (reach it as `main.hud_ui`):
#   toast(text, secs = 4.0, color = UITheme.C_TEXT)   short notification, stacks top-left under the status line
#   prompt(text)                                      interaction prompt under the crosshair ("" clears it), e.g. "[E] Open door"
#   damage_from(world_pos: Vector3)                   red arc on the screen edge pointing at the attacker
#   hit_marker(kill: bool)                            crosshair flick when a shot lands
# Settings used: crosshair (0 Cross, 1 Dot, 2 Off), hint (compact controls line). Both live in ui/settings.gd.
const UITheme := preload("res://ui/theme.gd")
const Widgets := preload("res://ui/widgets.gd")
const MAX_TOASTS := 4
const ARCS := 4
const HINT := "WASD move   Shift sprint   Ctrl crouch   LMB fire   RMB aim   R reload   V view   Tab RTS   Esc menu   F1 hide"
var root: Control
var _hp_bar: ProgressBar
var _hp_label: Label
var _weapon_label: Label
var _ammo_label: Label
var _status: Label
var _corner: Label
var _hint: Label
var _prompt: Label
var _banner: Label
var _cross: Control
var _toasts: Array[Label] = []
var _toast_t: Array[float] = []
var _toast_box: VBoxContainer
var _arcs: Array[ColorRect] = []
var _arc_t: Array[float] = []
var _arc_ang: Array[float] = []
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
	var hp := VBoxContainer.new(); hp.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); hp.position = Vector2(20, -74); hp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_label = Widgets.label("", 18); hp.add_child(_hp_label)
	_hp_bar = Widgets.progress(UITheme.C_GOOD, Vector2(240, 14)); hp.add_child(_hp_bar); root.add_child(hp)
	# weapon + ammo (bottom-right)
	var wp := VBoxContainer.new(); wp.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT); wp.position = Vector2(-260, -86); wp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wp.custom_minimum_size = Vector2(240, 0)
	_weapon_label = Widgets.label("", 16, UITheme.C_MUTED); _weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; wp.add_child(_weapon_label)
	_ammo_label = Widgets.label("", 34, UITheme.C_ACCENT); _ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; wp.add_child(_ammo_label); root.add_child(wp)
	# controls hint (bottom-centre)
	_hint = Widgets.label(HINT, UITheme.FS_SMALL, UITheme.C_MUTED); _hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _hint.custom_minimum_size = Vector2(900, 0); _hint.position = Vector2(-450, -26); root.add_child(_hint)
	# crosshair, prompt, death banner (centre)
	_cross = Control.new(); _cross.set_anchors_preset(Control.PRESET_CENTER); _cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cross.draw.connect(_draw_cross); root.add_child(_cross)
	_prompt = Widgets.label("", 20, UITheme.C_ACCENT); _prompt.set_anchors_preset(Control.PRESET_CENTER); _prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.custom_minimum_size = Vector2(500, 0); _prompt.position = Vector2(-250, 60); root.add_child(_prompt)
	_banner = Widgets.label("YOU DIED  -  press R to restart", 40, UITheme.C_BAD); _banner.set_anchors_preset(Control.PRESET_CENTER); _banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.custom_minimum_size = Vector2(900, 0); _banner.position = Vector2(-450, -120); _banner.visible = false; root.add_child(_banner)
	# damage feedback: screen-edge flash + direction arcs
	_vignette = ColorRect.new(); _vignette.set_anchors_preset(Control.PRESET_FULL_RECT); _vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.color = Color(0.7, 0.05, 0.03, 0.0); root.add_child(_vignette)
	for i in ARCS:
		var a := ColorRect.new(); a.size = Vector2(90, 10); a.pivot_offset = Vector2(45, 5); a.color = Color(0.85, 0.1, 0.08, 0.0); a.visible = false
		a.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(a); _arcs.append(a); _arc_t.append(0.0); _arc_ang.append(0.0)

func _lbl(pos: Vector2, size: int) -> Label:
	var l := Widgets.label("", size); l.position = pos; root.add_child(l); return l

# --- API ------------------------------------------------------------------------
func toast(text: String, secs: float = 4.0, color: Color = UITheme.C_TEXT) -> void:
	var slot := 0
	for i in MAX_TOASTS:                         # first free slot, else the oldest one
		if _toast_t[i] <= 0.0: slot = i; break
		if _toast_t[i] < _toast_t[slot]: slot = i
	var l := _toasts[slot]; l.text = text; l.visible = true; l.add_theme_color_override("font_color", color)
	_toast_t[slot] = secs; _toast_box.move_child(l, _toast_box.get_child_count() - 1)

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
	var st: Dictionary = (main.get("pause_menu") as Node).get("settings").v
	var rts := main.get("rts") as bool
	var dead := p.get("dead") as bool
	var weapon := p.get("weapon") as Node
	var hp := p.get("hp") as float
	var maxhp := (p.get("stats") as Resource).get("max_hp") as float
	var alive := 0
	for z: Node in (main.get("zombies") as Array):
		if is_instance_valid(z) and not (z.get("dead") as bool): alive += 1
	var fp := p.get("fp") as bool
	var mode := "RTS VIEW" if rts else ("FIRST PERSON" if fp else "THIRD PERSON")
	var sup := "   SUPPRESSED" if (weapon.get("suppressed") as bool) else ""
	_txt(_status, "status", "Zombies %d   [%s]%s" % [alive, mode, sup])
	_banner.visible = dead
	_hp_bar.value = clampf(hp / maxhp, 0.0, 1.0)
	var low := hp < maxhp * 0.3
	if low != _hp_low or not _cache.has("hpinit"):
		_hp_low = low; _cache["hpinit"] = true
		_hp_bar.add_theme_stylebox_override("fill", UITheme.box(UITheme.C_BAD if low else UITheme.C_GOOD, UITheme.C_BORDER, 0, 0))
	_txt(_hp_label, "hp", "HP %d" % int(hp))
	var ws := weapon.get("stats") as Resource
	_txt(_weapon_label, "wn", ws.get("display_name") as String)
	_txt(_ammo_label, "ammo", "RELOADING" if (weapon.call("is_reloading") as bool) else "%d / %d" % [weapon.get("ammo") as int, ws.get("mag_size") as int])
	_hint.visible = (st["hint"] as bool) and not dead
	# damage: any hp drop flashes the edge and points at the nearest zombie within 4 m
	if _last_hp >= 0.0 and hp < _last_hp - 0.01 and not dead:
		var best: Node3D = null; var bd := 16.0
		for z: Node in (main.get("zombies") as Array):
			if is_instance_valid(z) and not (z.get("dead") as bool):
				var d := (z as Node3D).global_position.distance_squared_to((p as Node3D).global_position)
				if d < bd: bd = d; best = z as Node3D
		if best: damage_from(best.global_position)
		else: _vig_t = 0.35
	_last_hp = hp
	# crosshair visibility and style
	var want := not rts and not dead and not ((p.get("fp") as bool) and (p.get("aiming") as bool)) and (st["crosshair"] as int) != 2
	if want != _cross_on or _cross_style != (st["crosshair"] as int): _cross_on = want; _cross_style = st["crosshair"] as int; _cross.queue_redraw()
	# timers
	if _mark_t > 0.0:
		_mark_t -= dt
		if _mark_t <= 0.0: _cross.queue_redraw()
	if _vig_t > 0.0:
		_vig_t = maxf(_vig_t - dt, 0.0); _vignette.color.a = _vig_t * 0.6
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

var _cross_style: int = 0
var _hp_low: bool = false

func _txt(l: Label, key: String, text: String) -> void:
	if _cache.get(key, "") != text: _cache[key] = text; l.text = text

func _draw_cross() -> void:
	if not _cross_on: return
	var col := Color.WHITE
	if _mark_t > 0.0:
		col = Color(1, 0.25, 0.2) if _mark_kill else Color.WHITE
		var s := 14.0 if _mark_kill else 10.0           # the hit marker: four diagonal ticks around the centre
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			_cross.draw_line(d * 5.0, d * s, col, 2.0)
	if _cross_style == 1: _cross.draw_circle(Vector2.ZERO, 2.0, Color(1, 1, 1, 0.9))
	else:
		for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			_cross.draw_line(d * 4.0, d * 11.0, Color(0, 0, 0, 0.6), 4.0); _cross.draw_line(d * 4.0, d * 11.0, Color(1, 1, 1, 0.9), 2.0)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and (e as InputEventKey).pressed and not (e as InputEventKey).echo and (e as InputEventKey).keycode == KEY_F1:
		var s: RefCounted = (get_parent().get("pause_menu") as Node).get("settings")
		s.v["hint"] = not (s.v["hint"] as bool); s.call("save")
