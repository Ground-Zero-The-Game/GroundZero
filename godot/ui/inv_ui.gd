extends CanvasLayer
# Inventory + container search panel. `I` toggles it. Game keeps running (Zomboid style) but the mouse is released.
# API (reach it as main.inv_ui):
#   toggle(), open(), close()
#   open_container(title: String, inv: Inventory)   the search panel: shows the container beside the player's items (Take / Take all)
# Data: main.player_inv (ui/inventory.gd). Item definitions come from ui/items.gd (stub for backlog E1).
# Signals for other threads: `equipped(slot, id)` after the player changes gear; `dropped(id, n)` when items are dropped.
const UITheme := preload("res://ui/theme.gd")
const Widgets := preload("res://ui/widgets.gd")
const Items := preload("res://ui/items.gd")
const Inventory := preload("res://ui/inventory.gd")
const Visuals := preload("res://ui/gear_visuals.gd")
signal equipped(slot: String, id: String)
signal dropped(id: String, n: int)
var player_inv: Inventory
var container: Inventory = null
var _title := ""
var _open := false
var _panel: PanelContainer
var _left: VBoxContainer
var _right: VBoxContainer
var _head: Label
var _cont_head: Label

func is_open() -> bool: return _open

# Gear changed: a weapon item puts that gun in the player's hands (via weapons/loadout.tres); head/body/back are only stored for now.
func apply_equipment(slot: String, id: String) -> void:
	_show_worn()
	if id == "" or not (slot in ["gun", "melee", "sidearm"]): return
	if slot == "melee": return                                # the melee weapon goes on the back (weapons/weapon.gd refresh_holster); key 2 draws it
	var gun := Items.def(id).get("gun", "") as String
	var p := get_parent().get("player") as Node
	if gun == "" or p == null: return
	var w := p.get("weapon") as Node
	w.call("switch_to", -1)                                   # makes the weapon load its loadout
	var lo: Variant = w.get("loadout")
	if lo == null: return
	var i := (lo.get("guns") as Array).find(load(gun))
	if i >= 0: w.call("switch_to", i)

# The live player wears what the inventory says (helmet, pack, armour, outfit body): ui/gear_visuals.gd.
func _show_worn() -> void:
	var p := get_parent().get("player") as Node
	if p == null or player_inv == null: return
	var sk := p.get("skeleton") as Skeleton3D
	if sk != null: Visuals.apply(sk.get_parent(), player_inv.equipment)

func setup(inv: Inventory) -> void:
	player_inv = inv; inv.changed.connect(_refresh); equipped.connect(_on_equipped)

func _ready() -> void:
	layer = 12; process_mode = Node.PROCESS_MODE_ALWAYS
	_panel = Widgets.panel(Vector2(760, 0)); _panel.theme = UITheme.get_theme(); _panel.visible = false; add_child(_panel)
	var outer := Widgets.vbox(); _panel.add_child(outer)
	var t := Widgets.label("INVENTORY", UITheme.FS_TITLE, UITheme.C_ACCENT); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; outer.add_child(t)
	var cols := HBoxContainer.new(); cols.add_theme_constant_override("separation", 20); outer.add_child(cols)
	_left = _column(cols); _right = _column(cols)
	outer.add_child(Widgets.label("I or Esc to close.   Hover an item for details.", UITheme.FS_SMALL, UITheme.C_MUTED))
	_panel.position = (Vector2(get_viewport().get_visible_rect().size) - Vector2(760, 520)) * 0.5

func _column(parent: Node) -> VBoxContainer:
	var sc := ScrollContainer.new(); sc.custom_minimum_size = Vector2(360, 340); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; parent.add_child(sc)
	var v := Widgets.vbox(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(v); return v

func toggle() -> void:
	if _open: close()
	else: open()

func open() -> void:
	_open = true; _panel.visible = true; _refresh(); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func close() -> void:
	_open = false; _panel.visible = false; container = null
	var main := get_parent()
	if not get_tree().paused and not (main.get("rts") as bool): Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# Loot flow: a "Searching <title>..." bar fills over `secs`, then the container panel opens. Walking away (> 2 m) or being hurt cancels it.
# World/RTS call this when the player presses E on a container (or a squad member finishes the animation: they call open_container directly).
var _search_tween: Tween
func search_container(title: String, inv: Inventory, secs: float = 1.5) -> void:
	cancel_search()
	var hud := get_parent().get("hud_ui") as Node
	var p := get_parent().get("player") as Node3D
	var start := p.global_position; var hp0 := p.get("hp") as float
	hud.call("search_begin", title)
	_search_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_search_tween.tween_method(func(f: float) -> void:
		hud.call("search_progress", f)
		if p.global_position.distance_to(start) > 2.0 or (p.get("hp") as float) < hp0 - 0.01: cancel_search(), 0.0, 1.0, secs)
	_search_tween.tween_callback(func() -> void: hud.call("search_end"); open_container(title, inv))

func cancel_search() -> void:
	if _search_tween != null and _search_tween.is_valid():
		_search_tween.kill(); (get_parent().get("hud_ui") as Node).call("search_end")
	_search_tween = null

func open_container(title: String, inv: Inventory) -> void:
	if container != null: container.changed.disconnect(_refresh)
	container = inv; _title = title; inv.changed.connect(_refresh); open()

func _on_equipped(slot: String, id: String) -> void: apply_equipment(slot, id)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and (e as InputEventKey).pressed and not (e as InputEventKey).echo:
		if e.is_action_pressed("inventory") and not get_tree().paused and _open: toggle(); get_viewport().set_input_as_handled()      # the Gear screen (ui/gear_ui.gd) takes I when no container is open
		elif (e as InputEventKey).keycode == KEY_ESCAPE and _open: close(); get_viewport().set_input_as_handled()

# --- drawing the lists (only when something changed; never per frame) --------------------
func _refresh() -> void:
	if not _open: return
	_clear(_left); _clear(_right)
	var inv := player_inv
	_head = Widgets.label("You   slots %d/%d   %.1f / %.1f kg" % [inv.slots.size(), inv.max_slots, inv.weight(), inv.max_weight], 16, UITheme.C_ACCENT); _left.add_child(_head)
	for slot: String in Items.SLOTS:                                  # equipment line
		var row := HBoxContainer.new(); _left.add_child(row)
		var id := inv.equipment.get(slot, "") as String
		row.add_child(Widgets.icon(Items.icon_id(id) if id != "" else "armor", 28, Color.WHITE if id != "" else Color(1, 1, 1, 0.25)))
		var l := Widgets.label("%s: %s" % [slot.capitalize(), Items.def(id)["name"] if id != "" else "-"], 15, Items.color_of(id) if id != "" else UITheme.C_MUTED)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; if id != "": l.tooltip_text = Items.tip(id); l.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(l)
		if id != "":
			var s := slot
			row.add_child(_small("Unequip", func() -> void: if inv.unequip(s): equipped.emit(s, "")))
	for i in inv.slots.size():
		var i2 := i; var s := inv.slots[i]; var id := s["id"] as String; var n := s["n"] as int
		var row := _item_row(id, n); _left.add_child(row)
		if (Items.def(id)["equip"] as String) != "":
			row.add_child(_small("Equip", func() -> void:
				var slot_name := Items.def(id)["equip"] as String
				if inv.equip(i2): equipped.emit(slot_name, id)))
		row.add_child(_small("Store" if container != null else "Drop", func() -> void:
			if container != null: inv.move_to(i2, container)
			else: dropped.emit(id, inv.remove_at(i2, n))))
	if container == null:
		_right.add_child(Widgets.label("No container open", 16, UITheme.C_MUTED)); return
	_cont_head = Widgets.label("%s   %d items" % [_title, container.slots.size()], 16, UITheme.C_ACCENT); _right.add_child(_cont_head)
	if container.slots.is_empty(): _right.add_child(Widgets.label("Empty.", 15, UITheme.C_MUTED))
	else: _right.add_child(Widgets.button("Take all", func() -> void:
		while container.slots.size() > 0 and container.move_to(0, inv) > 0: pass
		if container.slots.size() > 0: _toast("Not enough room for everything")))
	for i in container.slots.size():
		var i2 := i; var s := container.slots[i]; var id := s["id"] as String; var n := s["n"] as int
		var row := _item_row(id, n); _right.add_child(row)
		row.add_child(_small("Take", func() -> void:
			if container.move_to(i2, inv) < n: _toast("Not enough room")))

func _item_row(id: String, n: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_child(Widgets.icon(Items.icon_id(id), 36))
	var l := Widgets.label("%s%s" % [Items.def(id)["name"], (" x%d" % n) if n > 1 else ""], 15, Items.color_of(id))
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.tooltip_text = Items.tip(id, n); l.mouse_filter = Control.MOUSE_FILTER_PASS; row.add_child(l)
	row.add_child(Widgets.label("%.1f kg" % ((Items.def(id)["weight"] as float) * n), 13, UITheme.C_MUTED))
	return row

func _small(text: String, cb: Callable) -> Button:
	var b := Widgets.button(text, cb); b.custom_minimum_size = Vector2(64, 28); return b

func _toast(t: String) -> void:
	var h: Variant = get_parent().get("hud_ui")
	if h != null: (h as Node).call("toast", t, 2.5, UITheme.C_WARN)

func _clear(box: Node) -> void:
	for c in box.get_children(): box.remove_child(c); c.queue_free()
