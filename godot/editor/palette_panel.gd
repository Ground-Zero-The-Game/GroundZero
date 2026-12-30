extends VBoxContainer
# The asset palette (docs/design-asset-catalog.md): category tabs, sub-folder filter, search across everything, favourites, recent,
# big lazy thumbnails, tooltips with name / category / tags, right-click: favourite or "show similar". Data comes from catalog.json
# (tools/make_catalog.py); markers, zones, regions and templates come from palette.gd and the editor.
signal picked(key: String)
const Palette := preload("res://editor/palette.gd")
const UITheme := preload("res://ui/theme.gd")
const PREFS := "user://editor_prefs.json"
const CATALOG := "res://editor/catalog.json"
const FAV := "★ Favourites"
const REC := "Recent"
const KIT_TINT := {"kitbld.police_station_small": Color(0.65, 0.8, 1.25), "kitbld.police_station_large": Color(0.55, 0.65, 1.3), "kitbld.police_cell_block": Color(1.3, 1.05, 0.6), "kitbld.police_garage": Color(0.8, 1.2, 0.8), "kitbld.prison_block": Color(1.35, 0.7, 0.6)}
const CATS := ["Buildings", "Building kit", "Roads and ground", "Nature", "Props", "Vehicles", "Barriers", "Loot", "Characters"]
var _loaded := false
var thumbs: Node                       # editor/thumbs.gd
var templates_fn: Callable             # () -> Array of "tpl.<name>"
var cats: Array = []                   # tab names, in order
var entries: Dictionary = {}           # art id -> {cat, sub, tags, pack}
var favs: Array = []
var recent: Array = []
var cat: String = "Buildings"
var _tabs: HFlowContainer
var _cat_drop: OptionButton
const COMPACT_H := 680.0              # logical pixels: 1600x900 at 135% UI scale and up
var _sub: OptionButton
var _search: LineEdit
var _list: ItemList
var _count: Label
var _menu: PopupMenu
var _menu_key: String = ""
var _keys: Array = []                  # art id per list row
var _tab_btns: Dictionary = {}
var _lazy := Timer.new()

func _ready() -> void:
	_tabs = HFlowContainer.new(); _tabs.add_theme_constant_override("h_separation", 3); _tabs.add_theme_constant_override("v_separation", 3); add_child(_tabs)
	var grp := ButtonGroup.new()
	for c: String in [FAV, REC] + CATS + ["Markers", "Zones", "Land", "Templates", "Regions"]:
		var b := Button.new(); b.text = c; b.toggle_mode = true; b.button_group = grp; b.focus_mode = Control.FOCUS_NONE; b.tooltip_text = "Show %s" % c
		b.add_theme_font_size_override("font_size", UITheme.FS_SMALL); b.pressed.connect(func() -> void: cat = c; _sub.selected = 0; fill())
		_tabs.add_child(b); _tab_btns[c] = b
		for sn in ["normal", "hover", "pressed", "hover_pressed", "focus"]:      # compact tabs: the list below needs the room
			var sb := b.get_theme_stylebox(sn)
			if sb != null: sb = sb.duplicate(); sb.content_margin_top = 1; sb.content_margin_bottom = 1; sb.content_margin_left = 6; sb.content_margin_right = 6; b.add_theme_stylebox_override(sn, sb)
		b.custom_minimum_size = Vector2(0, 22)
	_tab_btns[cat].button_pressed = true
	_cat_drop = OptionButton.new(); _cat_drop.tooltip_text = "Category (tabs return at smaller UI scale)"; _cat_drop.visible = false; add_child(_cat_drop)
	for c: String in _tab_btns: _cat_drop.add_item(c)
	_cat_drop.item_selected.connect(func(i: int) -> void: var b := _tab_btns[_cat_drop.get_item_text(i)] as Button; b.button_pressed = true; b.pressed.emit())
	get_viewport().size_changed.connect(_fit_tabs); _fit_tabs.call_deferred()
	_search = LineEdit.new(); _search.placeholder_text = "search everything (name or tag)"; _search.clear_button_enabled = true; _search.tooltip_text = "Searches every category. Tags work too: 'police', 'wall'."
	_search.text_changed.connect(func(_t: String) -> void: fill()); add_child(_search)
	_sub = OptionButton.new(); _sub.tooltip_text = "Narrow to one sub-folder"; _sub.item_selected.connect(func(_i: int) -> void: fill()); add_child(_sub)
	_count = Label.new(); _count.add_theme_font_size_override("font_size", UITheme.FS_SMALL); _count.add_theme_color_override("font_color", UITheme.C_MUTED); add_child(_count)
	_list = ItemList.new(); _list.icon_mode = ItemList.ICON_MODE_TOP; _list.fixed_icon_size = Vector2i(88, 88); _list.max_columns = 0; _list.same_column_width = true; _list.fixed_column_width = 118; _list.add_theme_font_size_override("font_size", UITheme.FS_SMALL)
	_list.max_text_lines = 3; _list.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; _list.size_flags_vertical = Control.SIZE_EXPAND_FILL; _list.custom_minimum_size = Vector2(0, 180)
	_list.allow_rmb_select = true; _list.item_selected.connect(func(i: int) -> void: _pick(_keys[i]))
	_list.item_clicked.connect(_on_click); _list.get_v_scroll_bar().value_changed.connect(func(_v: float) -> void: _lazy.start())
	_list.resized.connect(func() -> void: _lazy.start()); add_child(_list)
	_menu = PopupMenu.new(); _menu.id_pressed.connect(_on_menu); add_child(_menu)
	_lazy.one_shot = true; _lazy.wait_time = 0.12; _lazy.timeout.connect(_load_visible); add_child(_lazy)
	visibility_changed.connect(func() -> void: if is_visible_in_tree() and not _loaded: fill())      # lazy: nothing is read or indexed until the editor first opens

# Large UI scale or a short window: one dropdown instead of the rows of tabs, so items show without scrolling the panel first.
func _fit_tabs() -> void:
	var short := get_viewport().get_visible_rect().size.y < COMPACT_H
	_tabs.visible = not short; _cat_drop.visible = short
	for i in _cat_drop.item_count: if _cat_drop.get_item_text(i) == cat: _cat_drop.selected = i

func _load_catalog() -> void:
	if not FileAccess.file_exists(CATALOG): return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
	if d is Dictionary: entries = d.get("entries", {}); cats = d.get("cats", [])
	for k: Dictionary in Palette.KitBuildings.list():      # World's generated buildings, live: Buildings > Police / Prison
		entries[k["id"]] = {"cat": "Buildings", "sub": String(k["category"]).get_slice("/", 1), "tags": (k["tags"] as Array) + ["kit"], "pack": "Kit", "title": k["title"], "size": k["footprint"]}

func _load_prefs() -> void:
	if not FileAccess.file_exists(PREFS): return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PREFS))
	if d is Dictionary: favs = d.get("favs", []); recent = d.get("recent", [])

func _save_prefs() -> void:
	var f := FileAccess.open(PREFS, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify({"favs": favs, "recent": recent}))

func _pick(k: String) -> void:
	if not Palette.MARKERS.has(k) and not k.begins_with("wr.") and not k.begins_with("tpl.") and not Palette.ZONES.has(k):
		recent.erase(k); recent.push_front(k); recent.resize(mini(recent.size(), 24)); _save_prefs()
	picked.emit(k)

func _source() -> Array:
	var q := _search.text.strip_edges().to_lower()
	if q != "":                                                       # search spans every category, not just the open tab
		var out: Array = []
		for k: String in entries: if _matches(k, q): out.append(k)
		for k: String in Palette.MARKERS.keys() + Palette.ZONES.keys() + Palette.LAND.keys() + Palette.REGIONS.keys(): if q in k.to_lower(): out.append(k)
		out.sort(); return out
	match cat:
		FAV: return favs.duplicate()
		REC: return recent.duplicate()
		"Markers": return Palette.MARKERS.keys()
		"Zones": return Palette.ZONES.keys()
		"Land": return Palette.LAND.keys()
		"Regions": return Palette.REGIONS.keys()
		"Templates": return templates_fn.call() if templates_fn.is_valid() else []
	var out2: Array = []
	for k: String in entries:
		if entries[k]["cat"] == cat and Palette.exists(k): out2.append(k)
	out2.sort()
	var kit: Array = []                                              # the generated buildings first, stations before the rest (World's list order)
	for k: Dictionary in Palette.KitBuildings.list(): if out2.has(k["id"]): kit.append(k["id"]); out2.erase(k["id"])
	return kit + out2

func _matches(k: String, q: String) -> bool:
	for w in q.split(" ", false):
		if not (w in k.to_lower() or w in " ".join(entries[k].get("tags", [])) or w in String(entries[k].get("sub", "")).to_lower()): return false
	return Palette.exists(k)

func fill() -> void:
	if not is_visible_in_tree(): _loaded = false; return
	if not _loaded: _loaded = true; _load_catalog(); _load_prefs()
	_list.clear(); _keys.clear()
	var src := _source(); var subs: Dictionary = {}
	var want := "" if _sub.selected <= 0 else _sub.get_item_text(_sub.selected)
	for k: String in src: if entries.has(k): subs[entries[k]["sub"]] = true
	var keep := want
	_sub.clear(); _sub.add_item("All sub-folders"); var names := subs.keys(); names.sort()
	for n in names:
		_sub.add_item(n)
		if n == keep: _sub.selected = _sub.item_count - 1
	_sub.visible = _search.text == "" and names.size() > 1
	for k: String in src:
		if want != "" and _search.text == "" and entries.has(k) and entries[k]["sub"] != want: continue
		var i := _list.add_item(_label(k)); _keys.append(k)
		_list.set_item_tooltip(i, _tip(k)); _icon(i, k)
	_count.text = "%d items%s" % [_keys.size(), "  (all categories)" if _search.text != "" else ""]
	_lazy.start()

func _label(k: String) -> String: return _wrap(_label_raw(k))

# Breaks long names at a space (nearest the middle) so the list never splits a word; names without a space are left alone.
static func _wrap(t: String) -> String:
	var out: Array = []
	for line: String in t.split("\n"):
		if line.length() > 13 and line.contains(" "):
			var best := -1
			for i in line.length(): if line[i] == " " and (best < 0 or absi(i - line.length() / 2) < absi(best - line.length() / 2)): best = i
			line = line.substr(0, best) + "\n" + line.substr(best + 1)
		out.append(line)
	return "\n".join(out)

func _label_raw(k: String) -> String:
	if entries.has(k) and entries[k].has("title"): return ("★ " if favs.has(k) else "") + String(entries[k]["title"]).replace(" (", "\n").trim_suffix(")")
	if k.begins_with("wr."): return ("★ " if favs.has(k) else "") + k.trim_prefix("wr.").replace("_", " ").capitalize() + " (region)"
	var s := k.trim_prefix("SM_").trim_prefix("tpl.").trim_prefix("wr.")
	for p in ["Prop_", "Bld_", "Veh_", "Env_", "Item_"]: s = s.trim_prefix(p)
	return ("★ " if favs.has(k) else "") + s.replace("_", " ")

func _tip(k: String) -> String:
	var e: Dictionary = entries.get(k, {})
	if e.is_empty(): return k
	var size := "\nfootprint %d x %d m" % [(e["size"] as Vector2).x, (e["size"] as Vector2).y] if e.has("size") else ""
	return "%s\n%s > %s  (%s)%s\ntags: %s\nright-click: favourite / show similar" % [e.get("title", k), e["cat"], e["sub"], e["pack"], size, ", ".join(e["tags"])]

func _icon(i: int, k: String) -> void:
	if KIT_TINT.has(k): _list.set_item_icon_modulate(i, KIT_TINT[k])      # the flat roofs look alike: a tint per building type
	elif k.begins_with("tpl."): _list.set_item_icon_modulate(i, Color.from_hsv((absi(k.hash()) % 12) / 12.0, 0.08, 1.0))
	if thumbs != null and thumbs.cache.has(k): _list.set_item_icon(i, thumbs.cache[k])
	elif Palette.swatch_color(k).a > 0.0: _list.set_item_icon(i, Palette.swatch(k))

func on_thumb(key: String, tex: Texture2D) -> void:
	for i in _keys.size(): if _keys[i] == key: _list.set_item_icon(i, tex)

func _load_visible() -> void:                  # only what is on screen gets a thumbnail; scrolling away drops the queue
	if thumbs == null or not is_visible_in_tree(): return
	thumbs.drop_queue()
	var h := _list.size.y
	for i in _keys.size():
		var r := _list.get_item_rect(i, false)
		if r.end.y < 0: continue
		if r.position.y > h: break
		var k: String = _keys[i]
		if thumbs.cache.has(k): _icon(i, k)
		elif Palette.swatch_color(k).a <= 0.0: thumbs.request(k)

func _on_click(i: int, _pos: Vector2, btn: int) -> void:
	if btn != MOUSE_BUTTON_RIGHT: return
	_menu_key = _keys[i]; _menu.clear()
	_menu.add_item("Remove from favourites" if favs.has(_menu_key) else "Add to favourites", 0)
	if entries.has(_menu_key): _menu.add_item("Show similar (%s)" % entries[_menu_key]["sub"], 1)
	_menu.position = Vector2i(DisplayServer.mouse_get_position()); _menu.popup()

func _on_menu(id: int) -> void:
	if id == 0:
		if favs.has(_menu_key): favs.erase(_menu_key)
		else: favs.append(_menu_key)
		_save_prefs(); fill()
	elif id == 1: _search.text = String(entries[_menu_key]["sub"]).to_lower(); fill()
