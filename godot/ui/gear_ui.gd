extends CanvasLayer
# Gear screen (backlog G1): your character in 3D (drag to spin), equipment slots either side, the backpack grid below.
# Drag a backpack item onto a matching slot to equip; drag an equipped item back to the pack (or double-click it) to unequip.
# Guns, melee and sidearms put that weapon in your hands (via ui/inv_ui.gd apply_equipment). Armour and clothing are stored for now:
# step 2 shows them on the model. The 3D preview renders only while this screen is open. `I` opens it (an open container shows the search panel instead).
const UITheme := preload("res://ui/theme.gd")
const Widgets := preload("res://ui/widgets.gd")
const Items := preload("res://ui/items.gd")
const Slots := preload("res://ui/gear_slots.gd")
const Visuals := preload("res://ui/gear_visuals.gd")
const Art := preload("res://core/art.gd")
const CELL := 64
var _open := false
var _panel: PanelContainer
var _vp: SubViewport
var _pivot: Node3D
var _left: VBoxContainer
var _right: VBoxContainer
var _grid: GridContainer
var _stats: Label
var _detail: Label
var _built := false
var _figure: Node3D

func is_open() -> bool: return _open

func _ready() -> void:
	layer = 13; process_mode = Node.PROCESS_MODE_ALWAYS
	_panel = Widgets.panel(); _panel.theme = UITheme.get_theme(); _panel.visible = false; add_child(_panel)
	var outer := Widgets.vbox(); _panel.add_child(outer)
	var t := Widgets.label("GEAR", UITheme.FS_TITLE, UITheme.C_ACCENT); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; outer.add_child(t)
	var top := HBoxContainer.new(); top.add_theme_constant_override("separation", 18); outer.add_child(top)
	_left = Widgets.vbox(); top.add_child(_left)
	top.add_child(_make_preview())
	_right = Widgets.vbox(); top.add_child(_right)
	var bottom := HBoxContainer.new(); bottom.add_theme_constant_override("separation", 18); outer.add_child(bottom)
	var pack := Widgets.vbox(); bottom.add_child(pack)
	pack.add_child(Widgets.label("BACKPACK", UITheme.FS_SMALL, UITheme.C_MUTED))
	_grid = GridContainer.new(); _grid.columns = 8; _grid.add_theme_constant_override("h_separation", 4); _grid.add_theme_constant_override("v_separation", 4); pack.add_child(_grid)
	_grid.set_drag_forwarding(Callable(), _grid_can_drop, _grid_drop)          # drop an equipped item anywhere on the grid to unequip it
	var info := Widgets.vbox(); info.custom_minimum_size = Vector2(250, 0); bottom.add_child(info)
	_stats = Widgets.label("", UITheme.FS); info.add_child(_stats)
	_detail = Widgets.label("", UITheme.FS_SMALL, UITheme.C_MUTED); _detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; info.add_child(_detail)
	outer.add_child(Widgets.label("Drag items onto slots.  Double-click to equip or unequip.  Drag the figure to turn it.  I or Esc to close.", UITheme.FS_SMALL, UITheme.C_MUTED))
	_panel.resized.connect(func() -> void: _panel.position = ((Vector2(get_viewport().get_visible_rect().size) - _panel.size) * 0.5).round())

func _inv() -> RefCounted: return get_parent().get("player_inv")

# --- 3D preview ---------------------------------------------------------------------------
func _make_preview() -> Control:
	var c := SubViewportContainer.new(); c.custom_minimum_size = Vector2(300, 440); c.stretch = true; c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.mouse_default_cursor_shape = Control.CURSOR_HSIZE
	_vp = SubViewport.new(); _vp.own_world_3d = true; _vp.transparent_bg = true; _vp.msaa_3d = Viewport.MSAA_DISABLED
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED; _vp.size = Vector2i(300, 440); c.add_child(_vp)
	c.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseMotion and ((e as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT) != 0 and _pivot != null:
			_pivot.rotation.y += (e as InputEventMouseMotion).relative.x * 0.012)
	return c

func _build_preview() -> void:
	var env := Environment.new(); env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.62, 0.58, 0.54); env.ambient_light_energy = 0.9
	var we := WorldEnvironment.new(); we.environment = env; _vp.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.7, 0.6, 0); sun.light_color = Color(1.0, 0.88, 0.7); sun.light_energy = 1.4; _vp.add_child(sun)
	var cam := Camera3D.new(); cam.fov = 28.0; cam.position = Vector3(0, 1.05, 3.6); cam.rotation = Vector3(-0.04, 0, 0); _vp.add_child(cam)
	_pivot = Node3D.new(); _vp.add_child(_pivot)
	var model := Art.visual("chr.player"); model.rotation.y = 0.0; _pivot.add_child(model); _figure = model       # same character as the game; at rotation 0 it faces the camera (-Z forward)
	var ap := AnimationPlayer.new(); model.add_child(ap)
	ap.add_animation_library("", load(Art.ANIMS) as AnimationLibrary)
	if ap.has_animation("Rifle_Idle"): ap.play("Rifle_Idle")
	_built = true

# --- open / close -----------------------------------------------------------------------------
func toggle() -> void:
	if _open: close()
	else: open()

func open() -> void:
	if not _built: _build_preview()
	_open = true; _panel.visible = true; _vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var inv := _inv(); if not inv.changed.is_connected(_refresh): inv.changed.connect(_refresh)
	Visuals.apply(_figure, _inv().get("equipment") as Dictionary)
	_refresh(); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func close() -> void:
	_open = false; _panel.visible = false; _vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if not get_tree().paused and not (get_parent().get("rts") as bool): Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey) or not (e as InputEventKey).pressed or (e as InputEventKey).echo: return
	if _open and (e as InputEventKey).keycode == KEY_ESCAPE: close(); get_viewport().set_input_as_handled()
	elif e.is_action_pressed("inventory") and not get_tree().paused:
		var inv_ui := get_parent().get("inv_ui") as Node
		if inv_ui != null and (inv_ui.call("is_open") as bool): return          # a container is being searched: that panel handles the key
		toggle(); get_viewport().set_input_as_handled()

# --- slots and pack (rebuilt on change only) -------------------------------------------------------
func _refresh() -> void:
	if not _open: return
	Visuals.apply(_figure, _inv().get("equipment") as Dictionary)       # the figure follows every equip change
	for box: Node in [_left, _right, _grid]:
		for c in box.get_children(): box.remove_child(c); c.queue_free()
	var inv := _inv()
	for id: String in Slots.LEFT: _left.add_child(_slot_cell(id, inv))
	for id: String in Slots.RIGHT: _right.add_child(_slot_cell(id, inv))
	var slots := inv.get("slots") as Array
	var cap := inv.get("max_slots") as int
	for i in cap: _grid.add_child(_pack_cell(i, slots[i] if i < slots.size() else null))
	var mw := inv.get("max_weight") as float
	_stats.text = "Weight  %.1f / %s kg\nPack  %d / %d slots" % [inv.call("weight"), ("%.0f" % mw) if mw > 0.0 else "no limit", slots.size(), cap]

func _frame(icon_id: String, ghost: bool, count: int, tip: String) -> PanelContainer:
	var pc := PanelContainer.new(); pc.custom_minimum_size = Vector2(CELL, CELL); pc.tooltip_text = tip
	pc.add_theme_stylebox_override("panel", UITheme.box(Color(0.1, 0.09, 0.08, 0.9), UITheme.C_BORDER, 1, 4))
	var m := CenterContainer.new(); m.mouse_filter = Control.MOUSE_FILTER_IGNORE; pc.add_child(m)
	if icon_id != "": m.add_child(Widgets.icon(icon_id, CELL - 12, Color(1, 1, 1, 0.22) if ghost else Color.WHITE))
	if count > 1:
		var l := Widgets.label("x%d" % count, 12, UITheme.C_TEXT); l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM; pc.add_child(l)
	return pc

func _slot_cell(slot: String, inv: RefCounted) -> Control:
	var d: Dictionary = Slots.SLOTS[slot]
	var id := (inv.get("equipment") as Dictionary).get(slot, "") as String
	var row := HBoxContainer.new()
	var pc := _frame(Items.icon_id(id) if id != "" else (d["ghost"] as String), id == "", 1, Items.tip(id) if id != "" else (d["label"] as String))
	row.add_child(pc)
	var l := Widgets.label(d["label"] as String + ("\n" + (Items.def(id)["name"] as String) if id != "" else ""), UITheme.FS_SMALL, Items.color_of(id) if id != "" else UITheme.C_MUTED)
	l.custom_minimum_size = Vector2(110, 0); row.add_child(l)
	pc.set_drag_forwarding(
		func(_at: Vector2) -> Variant:
			if id == "": return null
			var pv := Widgets.icon(Items.icon_id(id), 48); pc.set_drag_preview(pv)
			return {"from": "slot", "slot": slot},
		func(_at: Vector2, data: Variant) -> bool: return _slot_accepts(slot, data),
		func(_at: Vector2, data: Variant) -> void: _equip_from(data as Dictionary))
	pc.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).double_click and id != "": _unequip(slot))
	return row

func _pack_cell(i: int, s: Variant) -> Control:
	var id := (s["id"] as String) if s != null else ""
	var pc := _frame(Items.icon_id(id) if id != "" else "", false, (s["n"] as int) if s != null else 0, Items.tip(id, s["n"] as int) if id != "" else "")
	if id == "": return pc
	pc.set_drag_forwarding(
		func(_at: Vector2) -> Variant:
			var pv := Widgets.icon(Items.icon_id(id), 48); pc.set_drag_preview(pv)
			return {"from": "pack", "i": i},
		Callable(), Callable())
	pc.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
			_detail.text = "%s\n%s" % [Items.def(id)["name"], Items.tip(id)]
			if (e as InputEventMouseButton).double_click and (Items.def(id)["equip"] as String) != "": _equip_index(i))
	return pc

func _slot_accepts(slot: String, data: Variant) -> bool:
	if typeof(data) != TYPE_DICTIONARY or (data as Dictionary).get("from", "") != "pack": return false
	var slots := _inv().get("slots") as Array; var i := (data as Dictionary).get("i", -1) as int
	return i >= 0 and i < slots.size() and (Items.def(slots[i]["id"] as String)["equip"] as String) == slot

func _equip_from(data: Dictionary) -> void:
	if data.get("from", "") == "pack": _equip_index(data["i"] as int)

func _equip_index(i: int) -> void:
	var inv := _inv(); var slots := inv.get("slots") as Array
	if i < 0 or i >= slots.size(): return
	var id := slots[i]["id"] as String; var slot := Items.def(id)["equip"] as String
	if slot == "": return
	if inv.call("equip", i) as bool:
		var iu := get_parent().get("inv_ui") as Node
		if iu != null: iu.call("apply_equipment", slot, id); iu.emit_signal("equipped", slot, id)

func _unequip(slot: String) -> void:
	var inv := _inv()
	if inv.call("unequip", slot) as bool:
		var iu := get_parent().get("inv_ui") as Node
		if iu != null: iu.emit_signal("equipped", slot, "")
	else: (get_parent().get("hud_ui") as Node).call("toast", "No room: empty some of your pack first", 2.5, UITheme.C_WARN)

func _grid_can_drop(_at: Vector2, data: Variant) -> bool:
	return typeof(data) == TYPE_DICTIONARY and (data as Dictionary).get("from", "") == "slot"

func _grid_drop(_at: Vector2, data: Variant) -> void:
	_unequip((data as Dictionary)["slot"] as String)
