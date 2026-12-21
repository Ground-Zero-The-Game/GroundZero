extends PanelContainer
# The RTS bottom bar: squad cards on the left (one per member), command buttons in the middle,
# formation and stance toggles on the right. Placeholder look (Rule 1): flat boxes, text icons.
# It only reads the controller (rts.gd) and calls its order_* / set_* methods; no game logic here.
const CLASS_ICON := {"melee": "MEL", "pistol": "PST", "rifle": "RIF", "shotgun": "SHG", "sniper": "SNP"}
const COMMANDS := [["Atk-move", "F", &"amove", "cmd_attack_move"], ["Hold", "H", &"hold", "cmd_hold"], ["Stop", "X", &"stop", "cmd_stop"], ["Patrol", "P", &"patrol", "cmd_patrol"], ["Ambush", "U", &"ambush", "cmd_ambush"], ["Build", "B", &"build", "cmd_build"]]
const STANCES := [["Aggressive", &"aggressive"], ["Defensive", &"defensive"], ["Hold fire", &"hold_fire"], ["Stealth", &"stealth"]]
const Widgets := preload("res://ui/widgets.gd")          # shared icon set (ui/art/icons)
const FORM_NAMES := {&"line": "Line", &"column": "Column", &"wedge": "Wedge", &"circle": "Circle"}
const COL_ON := Color(0.35, 0.8, 0.4)
const STANCE_DOT := {&"aggressive": Color(0.9, 0.3, 0.25), &"defensive": Color(0.9, 0.8, 0.3), &"hold_fire": Color(0.5, 0.6, 0.9), &"stealth": Color(0.6, 0.4, 0.8)}

var ctl: Node
var _cards: Dictionary = {}      # unit -> {panel, hp, ammo, dot, name}
var _form_btns: Dictionary = {}
var _stance_btns: Dictionary = {}
var _crouch_btn: Button
var _card_box: HBoxContainer
var _alone: Label
var _last_click: Dictionary = {}

func setup(c: Node) -> void:
	ctl = c
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE); offset_top = -112
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.08, 0.09, 0.08, 0.88); sb.border_color = Color(0.3, 0.32, 0.25); sb.set_border_width_all(2)
	add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 18); add_child(row)
	var scroll := ScrollContainer.new(); scroll.custom_minimum_size = Vector2(620, 0); scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; row.add_child(scroll)   # many squads: scroll sideways
	_card_box = HBoxContainer.new(); _card_box.add_theme_constant_override("separation", 6); scroll.add_child(_card_box)
	_alone = Label.new(); _alone.text = "ALONE\nno squad yet"; _alone.add_theme_font_size_override("font_size", 12); _alone.modulate = Color(0.9, 0.75, 0.4); _alone.visible = false; row.add_child(_alone)
	var mid := VBoxContainer.new(); mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(mid)
	mid.add_child(_label("COMMANDS"))
	var cmds := HBoxContainer.new(); mid.add_child(cmds)
	for c2: Array in COMMANDS:
		var b := _button("[%s]" % c2[1], c2[3] as String); b.tooltip_text = c2[0] as String; b.pressed.connect(func() -> void: ctl.call("command_button", c2[2])); cmds.add_child(b)
	var right := VBoxContainer.new(); row.add_child(right)
	right.add_child(_label("FORMATION  (G cycles)"))
	var fr := HBoxContainer.new(); right.add_child(fr)
	for k: StringName in FORM_NAMES:
		var b := _button(FORM_NAMES[k] as String); b.pressed.connect(func() -> void: ctl.call("set_formation", k)); fr.add_child(b); _form_btns[k] = b
	right.add_child(_label("STANCE"))
	var sr := HBoxContainer.new(); right.add_child(sr)
	for s: Array in STANCES:
		var b := _button("", "stance_" + String(s[1])); b.tooltip_text = s[0] as String; b.pressed.connect(func() -> void: ctl.call("set_stance", s[1])); sr.add_child(b); _stance_btns[s[1]] = b
	_crouch_btn = _button("[C]", "stance_crouch"); _crouch_btn.tooltip_text = "Crouch"; _crouch_btn.pressed.connect(func() -> void: ctl.call("toggle_crouch")); sr.add_child(_crouch_btn)

func _label(t: String) -> Label:
	var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size", 11); l.modulate = Color(0.7, 0.72, 0.6); return l

func _button(t: String, icon_id: String = "") -> Button:
	var b := Button.new(); b.text = t
	if icon_id != "": b.icon = Widgets.icon_tex(icon_id); b.expand_icon = true; b.custom_minimum_size = Vector2(46, 36)
	b.focus_mode = Control.FOCUS_NONE; b.add_theme_font_size_override("font_size", 12); return b

func _class_of(u: Node) -> String:
	var w: Variant = u.get("weapon")
	if w == null or w.stats == null: return "rifle"
	return w.stats.weapon_class as String

func _make_card(u: Node3D) -> Dictionary:
	var p := PanelContainer.new(); p.custom_minimum_size = Vector2(112, 96); p.mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new(); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; p.add_child(v)
	var top := HBoxContainer.new(); top.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.add_child(top)
	var face := (load("res://ui/portrait.gd") as GDScript).call("make", u, 56, 1.62, 12.0 + randf() * 6.0) as Control    # a live head render (ui/portrait.gd)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE; top.add_child(face)
	var info := VBoxContainer.new(); info.mouse_filter = Control.MOUSE_FILTER_IGNORE; top.add_child(info)
	var nm := Label.new(); nm.text = u.get("unit_name") as String; nm.add_theme_font_size_override("font_size", 13); nm.mouse_filter = Control.MOUSE_FILTER_IGNORE; info.add_child(nm)
	var ic := Widgets.icon("cls_" + _class_of(u), 22, Color(0.9, 0.85, 0.55)); info.add_child(ic)
	var hp := ProgressBar.new(); hp.custom_minimum_size = Vector2(96, 10); hp.show_percentage = false; hp.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.add_child(hp)
	var bot := HBoxContainer.new(); bot.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.add_child(bot)
	var dot := ColorRect.new(); dot.custom_minimum_size = Vector2(10, 10); dot.mouse_filter = Control.MOUSE_FILTER_IGNORE; bot.add_child(dot)
	var am := Label.new(); am.add_theme_font_size_override("font_size", 12); am.mouse_filter = Control.MOUSE_FILTER_IGNORE; bot.add_child(am)
	p.gui_input.connect(func(e: InputEvent) -> void: _card_input(u, e))
	_card_box.add_child(p)
	return {"panel": p, "hp": hp, "ammo": am, "dot": dot, "name": nm}

func _card_input(u: Node3D, e: InputEvent) -> void:
	if not (e is InputEventMouseButton) or not (e as InputEventMouseButton).pressed or (e as InputEventMouseButton).button_index != MOUSE_BUTTON_LEFT: return
	if not is_instance_valid(u) or (u.get("dead") as bool): return
	var now := Time.get_ticks_msec()
	var dbl: bool = now - (_last_click.get(u, -9999) as int) < 350; _last_click[u] = now
	if dbl: ctl.call("centre_on", u); ctl.call("select", [u], false)
	elif (e as InputEventMouseButton).shift_pressed:
		ctl.call("select", [u], true) if not (u.get("selected") as bool) else u.set("selected", false)
	else: ctl.call("select", [u], false)

func refresh() -> void:
	_alone.visible = ctl.call("is_alone")
	var units: Array = ctl.get("units")
	for u in units:
		if is_instance_valid(u) and not _cards.has(u): _cards[u] = _make_card(u)
	for u in _cards.keys():
		if not is_instance_valid(u): (_cards[u].panel as Node).queue_free(); _cards.erase(u); continue
		var c: Dictionary = _cards[u]
		var dead := u.get("dead") as bool
		var mx: float = maxf(u.get("max_health") as float, 1.0)
		(c.hp as ProgressBar).max_value = mx; (c.hp as ProgressBar).value = maxf(u.get("hp") as float, 0.0) if (u.get("hp") as float) < 1e5 else mx
		var w: Variant = u.get("weapon")
		(c.ammo as Label).text = ("%d/%d" % [w.ammo, w.stats.mag_size]) if (w != null and not dead) else "-"
		(c.dot as ColorRect).color = STANCE_DOT.get(u.get("stance"), Color.WHITE)
		var sel := u.get("selected") as bool
		(c.panel as Control).modulate = Color(0.45, 0.45, 0.45) if dead else (Color(0.7, 1.0, 0.7) if sel else Color.WHITE)
	var f: StringName = ctl.get("formation_kind")
	for k: StringName in _form_btns: (_form_btns[k] as Button).modulate = COL_ON if k == f else Color.WHITE
	var sel_units: Array = ctl.call("selected_units")
	var st: StringName = &""
	if not sel_units.is_empty(): st = sel_units[0].get("stance")
	for k: StringName in _stance_btns: (_stance_btns[k] as Button).modulate = COL_ON if k == st else Color.WHITE
	_crouch_btn.modulate = COL_ON if (not sel_units.is_empty() and sel_units[0].get("crouched")) else Color.WHITE
