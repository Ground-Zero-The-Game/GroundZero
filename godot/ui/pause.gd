extends CanvasLayer
# Pause + settings menu (tabs: Graphics, Audio, Controls, Gameplay, Debug). Esc opens/closes it; M mutes. Runs while the tree is paused.
# Values live in `settings` (ui/settings.gd, saved to user://settings.cfg, applied at start). Old names (volume, mouse_sens,
# quality) and new ones (fov, invert_y, aim_toggle, view_distance) are readable straight from this node.
# Hook for other threads: `add_section("Debug", callable(box: VBoxContainer))` adds controls to a tab; nodes that are siblings
# of this one and have `build_menu(box)` get the Debug tab automatically (atmosphere/ time of day).
const Gfx := preload("res://ui/gfx.gd")
const Settings := preload("res://ui/settings.gd")
const Keys := preload("res://ui/keys.gd")
const Save := preload("res://ui/save.gd")
const Inventory := preload("res://ui/inventory.gd")
const UITheme := preload("res://ui/theme.gd")
const Widgets := preload("res://ui/widgets.gd")
const GameMode := preload("res://ui/game_mode.gd")
const TABS := ["Graphics", "Audio", "Controls", "Gameplay", "Debug"]
const BUSES := {"master": "Master", "music": "Music", "sfx": "SFX", "ambient": "Ambient", "ui": "UI"}
var settings: Settings = Settings.new()
var panel: PanelContainer
var tabs: TabContainer
var _upd: Button
var _god: CheckButton
var _boxes: Dictionary = {}            # tab name -> VBoxContainer
var _syncers: Array[Callable] = []     # refresh widgets from state when the menu opens
var volume: float:
	get: return settings.v["master"] as float
var mouse_sens: float:
	get: return settings.v["mouse_sens"] as float
var quality: int:
	get: return settings.v["quality"] as int
	set(q): settings.v["quality"] = q
var fov: float:
	get: return settings.v["fov"] as float
var invert_y: bool:
	get: return settings.v["invert_y"] as bool
var aim_toggle: bool:
	get: return settings.v["aim_toggle"] as bool
var view_distance: float:
	get: return settings.v["view_distance"] as float

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	UITheme.apply_cursor()
	_ensure_buses()
	panel = PanelContainer.new(); panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(640, 0); panel.visible = false; panel.theme = UITheme.get_theme(); add_child(panel)
	var box := Widgets.vbox(); panel.add_child(box)
	var title := Widgets.label("PAUSED", UITheme.FS_TITLE, UITheme.C_ACCENT); title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	tabs = TabContainer.new(); tabs.custom_minimum_size = Vector2(0, 460); box.add_child(tabs)
	for t: String in TABS:
		var sc := ScrollContainer.new(); sc.name = t; sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; tabs.add_child(sc)
		var b := Widgets.vbox(); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(b); _boxes[t] = b
	_build_graphics(_boxes["Graphics"] as VBoxContainer); _build_audio(_boxes["Audio"] as VBoxContainer)
	_build_controls(_boxes["Controls"] as VBoxContainer); _build_gameplay(_boxes["Gameplay"] as VBoxContainer)
	_build_debug(_boxes["Debug"] as VBoxContainer)
	if GameMode.store_build(): tabs.set_tab_hidden(TABS.find("Debug"), true)      # developer tools stay out of the store build
	_upd = Widgets.button("Update", func() -> void: set_paused(false); (get_parent().get("updater") as Node).call("install"), "Saves, downloads the newest patch, restarts and puts you back here")
	_upd.visible = false; box.add_child(_upd)
	var up := get_parent().get("updater") as Node
	if up != null: up.connect("changed", _sync_update)
	box.add_child(Widgets.button("Gear  (I)", func() -> void: set_paused(false); (get_parent().get("gear_ui") as Node).call("open")))
	var row := HBoxContainer.new(); box.add_child(row)
	var resume := Widgets.button("Resume  (Esc)", func() -> void: set_paused(false)); resume.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(resume)
	var sv := Widgets.button("Save game", _save_game, "Saves your position, items, time of day and weather"); sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(sv)
	var quit := Widgets.button("Quit game", func() -> void: Save.save(get_parent()); get_tree().quit(), "Saves, then quits"); quit.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(quit)
	_apply_all()
	panel.position = (Vector2(get_viewport().get_visible_rect().size) - Vector2(640, 620)) * 0.5

func _apply_gfx() -> void: _apply_all()      # kept for tests/smoke.gd

# --- public hook ----------------------------------------------------------------
func add_section(tab: String, build: Callable) -> void:
	if _boxes.has(tab): build.call(_boxes[tab])

# --- tabs -----------------------------------------------------------------------
# Adds a Widgets.slider box and keeps it in step with settings (after a reset).
func _slider(b: VBoxContainer, text: String, key: String, lo: float, hi: float, fmt: String = "%d%%", sc: float = 100.0) -> void:
	var w := Widgets.slider(text, lo, hi, settings.v[key] as float, func(x: float) -> void: _put(key, x), fmt, sc); b.add_child(w)
	_syncers.append(func() -> void: (w.get_child(1) as HSlider).value = settings.v[key] as float)

func _check(b: VBoxContainer, text: String, key: String) -> void:
	var t := Widgets.toggle(text, settings.v[key] as bool, func(on: bool) -> void: _put(key, on)); b.add_child(t)
	_syncers.append(func() -> void: t.set_pressed_no_signal(settings.v[key] as bool))

func _put(key: String, val: Variant) -> void:
	if key == "quality": settings.v["render_scale"] = (Gfx.PRESETS[clampi(val as int, 0, 2)] as Dictionary)["scale3d"]      # a preset brings its resolution scale; the slider can still change it
	settings.v[key] = val; _apply_all(GFX_KEYS.has(key))

func _build_graphics(b: VBoxContainer) -> void:
	var q := Widgets.option(Gfx.NAMES, quality, func(i: int) -> void: _put("quality", i))
	b.add_child(Widgets.label("Quality preset")); b.add_child(q); _syncers.append(func() -> void: q.selected = quality)
	_slider(b, "Resolution scale (lower = faster)", "render_scale", 0.5, 1.0, "%d%%", 100.0)
	_slider(b, "View distance", "view_distance", 150.0, 1500.0, "%d m", 1.0); _check(b, "Shadows", "shadows")

func _build_audio(b: VBoxContainer) -> void:
	for k: String in BUSES:
		_slider(b, "Master volume" if k == "master" else String(BUSES[k]), k, 0.0, 1.0)
	var mute := Widgets.toggle("Mute all  (M)", AudioServer.is_bus_mute(0), func(on: bool) -> void: AudioServer.set_bus_mute(0, on))
	b.add_child(mute); _syncers.append(func() -> void: mute.set_pressed_no_signal(AudioServer.is_bus_mute(0)))

var _rebinding: String = ""            # action waiting for a key press ("" = none)
var _key_buttons: Dictionary = {}      # action -> Button

func _build_controls(b: VBoxContainer) -> void:
	var g := GridContainer.new(); g.columns = 2; b.add_child(g)
	for r: Array in Keys.ACTIONS:
		var act := r[0] as String
		var l := Widgets.label(r[1] as String); l.custom_minimum_size = Vector2(230, 0); g.add_child(l)
		var btn := Widgets.button("", func() -> void: _start_rebind(act)); btn.custom_minimum_size = Vector2(190, 30); g.add_child(btn)
		_key_buttons[act] = btn
	for r: Array in Keys.FIXED:
		g.add_child(Widgets.label(r[0] as String, UITheme.FS, UITheme.C_MUTED)); g.add_child(Widgets.label(r[1] as String, UITheme.FS, UITheme.C_MUTED))
	b.add_child(Widgets.label("Click a key, then press the new one (Esc cancels).", UITheme.FS_SMALL, UITheme.C_MUTED))
	b.add_child(Widgets.button("Reset keys to default", func() -> void: Keys.reset_all(); Keys.save_all(); _refresh_keys()))
	_syncers.append(_refresh_keys); _refresh_keys()

func _refresh_keys() -> void:
	for act: String in _key_buttons:
		var b := _key_buttons[act] as Button
		var codes := Keys.codes_of(act)
		b.text = "Press a key..." if act == _rebinding else Keys.label_of(codes)
		var ic := "" if act == _rebinding else Keys.prompt_icon(codes)
		b.icon = Widgets.icon_tex(ic) if ic != "" else null                    # Synty Modern Menus key prompts for the mouse and wide keys
		b.add_theme_constant_override("icon_max_width", 26)

func _start_rebind(act: String) -> void:
	_rebinding = act; _refresh_keys()

func _input(e: InputEvent) -> void:
	if _rebinding == "" or not panel.visible: return
	var code := ""
	if e is InputEventKey and (e as InputEventKey).pressed and not (e as InputEventKey).echo:
		if (e as InputEventKey).keycode == KEY_ESCAPE: _rebinding = ""; _refresh_keys(); get_viewport().set_input_as_handled(); return
		code = Keys.code_of_event(e)
	elif e is InputEventMouseButton and (e as InputEventMouseButton).pressed and (e as InputEventMouseButton).button_index <= MOUSE_BUTTON_MIDDLE:
		code = Keys.code_of_event(e)
	if code == "": return
	get_viewport().set_input_as_handled()
	var mine := Keys.codes_of(_rebinding)
	for r: Array in Keys.ACTIONS:           # a key used elsewhere: that action takes this action's old first key (swap)
		var other := r[0] as String
		if other == _rebinding: continue
		var oc := Keys.codes_of(other)
		if code in oc:
			oc.erase(code)
			if mine.size() > 0 and not (mine[0] in oc): oc.append(mine[0])
			Keys.bind(other, oc)
	Keys.bind(_rebinding, [code]); Keys.save_all()
	_rebinding = ""; _refresh_keys()

func _build_gameplay(b: VBoxContainer) -> void:
	_slider(b, "Mouse sensitivity", "mouse_sens", 0.2, 3.0); _slider(b, "Field of view", "fov", 50.0, 100.0, "%d°", 1.0)
	var xh := Widgets.option(["Crosshair: Cross", "Crosshair: Dot", "Crosshair: Off", "Crosshair: Ring", "Crosshair: Brackets"], settings.v["crosshair"] as int, func(i: int) -> void: _put("crosshair", i))
	b.add_child(xh); _syncers.append(func() -> void: xh.selected = settings.v["crosshair"] as int)
	_slider(b, "UI scale", "ui_scale", 0.8, 1.6, "%d%%", 100.0)
	_check(b, "Colour-blind safe markers", "colorblind"); _check(b, "Sound captions (subtitles)", "subtitles"); _check(b, "Minimap in RTS view", "minimap")
	_check(b, "Compass strip", "compass"); _check(b, "Show F1 controls cue", "hint"); _check(b, "Invert Y axis", "invert_y"); _check(b, "Toggle aim (off = hold right mouse)", "aim_toggle")
	b.add_child(Widgets.button("Reset all settings", func() -> void: settings.reset(); _apply_all(); _sync()))

func _build_debug(b: VBoxContainer) -> void:
	# The things people press most come first: Atmosphere's controls (time, weather) are long and used to push these below the fold.
	b.add_child(Widgets.button("Spawn 10 zombies near me", _spawn_test_zombies))
	b.add_child(Widgets.button("Open a test crate (inventory UI)", _test_crate))
	_god = Widgets.toggle("God mode  (F11)", false, func(on: bool) -> void: get_parent().set("god_mode", on)); _god.visible = false; b.add_child(_god)
	_syncers.append(func() -> void:                                       # only offered when the game has a `god_mode` flag (Map Editor adds it)
		var gm: Variant = get_parent().get("god_mode")
		_god.visible = gm != null
		if gm != null: _god.set_pressed_no_signal(gm as bool))
	b.add_child(Widgets.button("Send bug report: save the last 30 s  (F8)", func() -> void: set_paused(false); get_parent().get("bug_report").call("open")))
	b.add_child(Widgets.button("Open bug reports folder", func() -> void: get_parent().get("bug_report").call("open_folder")))
	var perf := Widgets.toggle("Performance overlay  (F3)", false, func(on: bool) -> void: _perf_show(on)); b.add_child(perf)
	_syncers.append(func() -> void: perf.set_pressed_no_signal(_perf_shown()))
	for c: Node in get_parent().get_children():       # atmosphere/ adds its time-of-day and weather controls here
		if c.has_method("build_menu"): c.call("build_menu", b)

func _perf() -> Node:
	for c: Node in get_parent().get_children():
		if c.has_method("set_shown"): return c
	return null
func _perf_show(on: bool) -> void:
	var p := _perf()
	if p: p.call("set_shown", on)
func _perf_shown() -> bool:
	var p := _perf()
	return p != null and (p.call("is_shown") as bool)

func _sync() -> void:
	for s: Callable in _syncers: s.call()

func _sync_update() -> void:
	var u := get_parent().get("updater") as Node
	var av := (u.get("available") as Dictionary) if u != null else {}
	_upd.visible = not av.is_empty()
	if not av.is_empty(): _upd.text = ("Updating..." if (u.get("busy") as bool) else "Update to v%s" % av["version"]); _upd.disabled = u.get("busy") as bool

func _save_game() -> void:
	var ok := Save.save(get_parent())
	(get_parent().get("hud_ui") as Node).call("toast", "Game saved" if ok else "Could not save", 2.5)

func _test_crate() -> void:
	var inv := Inventory.new(); inv.max_slots = 20; inv.max_weight = 0.0
	for it: Array in [["water", 3], ["scrap", 12], ["rifle", 1], ["vest", 1], ["backpack", 1], ["painkillers", 2], ["radio", 1], ["ammo_762", 5]]: inv.add(it[0] as String, it[1] as int)
	set_paused(false); get_parent().get("inv_ui").call("search_container", "Kitchen cabinet", inv, 1.5)

func _spawn_test_zombies() -> void:
	var main := get_parent()
	var p := main.get("player") as Node3D
	if p == null: return
	var made := 0                          # open ground near the player can be scarce (inside the town, by the lake): widen the ring until it fits
	for ring: Array in [[8.0, 18.0], [4.0, 35.0], [4.0, 70.0]]:
		made = main.call("spawn_zombies", 10, p.global_position, ring[0] as float, ring[1] as float) as int
		if made > 0: break
	(main.get("hud_ui") as Node).call("toast", ("Spawned %d zombies" % made) if made > 0 else "No open ground nearby to spawn on", 2.5)
	set_paused(false)

# --- applying -------------------------------------------------------------------
func _ensure_buses() -> void:
	for n: String in ["Music", "SFX", "Ambient", "UI"]:
		if AudioServer.get_bus_index(n) < 0:
			AudioServer.add_bus(); var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, n); AudioServer.set_bus_send(i, "Master")

const GFX_KEYS := ["quality", "render_scale", "shadows", "view_distance"]
# `full` = also re-apply the graphics preset (walks the scene for lights): only when a graphics setting changed or the menu opens.
func _apply_all(full: bool = true) -> void:
	for k: String in BUSES:
		var i := AudioServer.get_bus_index(BUSES[k] as String)
		if i < 0: continue
		var x := settings.v[k] as float
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(x, 0.0001)))
		if k == "master": AudioServer.set_bus_mute(i, x <= 0.001)
	if full: Gfx.apply(self, quality, settings.v["render_scale"] as float)
	var sc := clampf(settings.v["ui_scale"] as float, 0.8, 1.6)
	if not is_equal_approx(get_window().content_scale_factor, sc): get_window().content_scale_factor = sc       # canvas_items stretch: scales every 2D UI
	UITheme.colorblind = settings.v["colorblind"] as bool
	if not full: return
	var on := settings.v["shadows"] as bool
	for l: Node in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		var dl := l as DirectionalLight3D
		if not dl.has_meta("ui_shadow"): dl.set_meta("ui_shadow", dl.shadow_enabled)     # the level's own choice
		dl.shadow_enabled = on and (dl.get_meta("ui_shadow") as bool)
	var main := get_parent()
	var c := main.get("rts_cam") as Camera3D
	if c: c.far = view_distance
	var pl := main.get("player") as Node
	if pl and pl.get("cam") != null: (pl.get("cam") as Camera3D).far = view_distance

func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey) or not (e as InputEventKey).pressed or (e as InputEventKey).echo: return
	var k := (e as InputEventKey).keycode
	if get_parent().get("bug_report") != null and (get_parent().get("bug_report").get("_open") as bool): return
	var mn: Variant = get_parent().get("menu_ui")
	if mn != null and (mn as Node).call("is_open") and not panel.visible: return          # main menu is up: Esc does nothing
	if k == KEY_ESCAPE and (get_parent().get("inv_ui") as Node).call("is_open"): return          # the inventory panel closes itself on Esc
	if k == KEY_ESCAPE: set_paused(not get_tree().paused)
	elif k == KEY_M: AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0)); _sync()

func set_paused(on: bool) -> void:
	get_tree().paused = on; panel.visible = on
	if on: _apply_all(); _sync()          # picks up a player spawned since the last apply
	else:
		settings.save()
		var mn: Variant = get_parent().get("menu_ui")
		if mn != null and (mn as Node).call("is_open"): (mn as Node).call("reshow"); return      # came here from the main menu
	var rts := get_parent().get("rts") as bool
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if (on or rts) else Input.MOUSE_MODE_CAPTURED
