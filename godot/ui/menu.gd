extends CanvasLayer
# Main menu + loading screen. Shown over the world while it loads ("Loading..."), then the game is held paused until
# the player picks New game / Continue. Skipped in headless runs (tests, CI) and with GZ_NOMENU=1.
# main.gd creates it (`menu_ui`) and calls `loaded()` when the player and zombies are spawned.
const UITheme := preload("res://ui/theme.gd")
const Widgets := preload("res://ui/widgets.gd")
const Save := preload("res://ui/save.gd")
const GameMode := preload("res://ui/game_mode.gd")
const Globe := preload("res://ui/globe.gd")
var _root: Control
var _play: Button
var _cont: Button
var _upd: Button
var _dev: Button                      # developer-only entry (hidden in the store build)
var _main_box: VBoxContainer
var _creative_box: VBoxContainer
var _credits_box: VBoxContainer
var _squads: int = 1
var _status: Label
var _open: bool = true
var _ready_to_play: bool = false
var globe: Globe                      # the home-menu globe (ui/globe.gd): same screen, same state machine as the menu words
var _left: Control             # the menu words (left); they fade out while the globe zooms into a region

static func wanted() -> bool:
	return DisplayServer.get_name() != "headless" and OS.get_environment("GZ_NOMENU") == ""

func is_open() -> bool: return _open

# F10 = capture mode: hide the menu words, news and pins, leave only the planet (for the store page shots and the trailer).
func _unhandled_key_input(ev: InputEvent) -> void:
	if _open and ev is InputEventKey and (ev as InputEventKey).pressed and (ev as InputEventKey).keycode == KEY_F10:
		var on := not globe.clean; globe.set_clean(on); _left.modulate.a = 0.0 if on else 1.0; _left.visible = not on; get_viewport().set_input_as_handled()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	_root = Control.new(); _root.set_anchors_preset(Control.PRESET_FULL_RECT); _root.theme = UITheme.get_theme(); add_child(_root)
	globe = Globe.new(); _root.add_child(globe)
	globe.start_map.connect(func(_r: String, _m: String, _s: int) -> void: GameMode.reset(); GameMode.survival = true; _start(false))      # every map loads the starter map until the generator exists
	# Clean home menu (user, Dec 20): big plain white words on the left, in the dark space; no boxes, frames or icons.
	var left := VBoxContainer.new(); left.add_theme_constant_override("separation", 0); _root.add_child(left); _left = left
	left.set_anchors_preset(Control.PRESET_TOP_LEFT); left.custom_minimum_size = Vector2(620, 0)
	var both := left
	var box := VBoxContainer.new(); box.add_theme_constant_override("separation", 14); both.add_child(box); _main_box = box
	var t := Widgets.label("GROUND ZERO", 22, Color(1, 1, 1, 0.55)); t.add_theme_constant_override("outline_size", 0); box.add_child(t)
	_status = Widgets.label("Loading...", UITheme.FS_SMALL, Color(1, 1, 1, 0.35)); box.add_child(_status)
	box.add_child(_gap(34))
	_cont = _item("Continue", func() -> void: _start(true), "No saved game yet"); _cont.disabled = true; box.add_child(_cont)
	_play = _item("Play", func() -> void: globe.go_region("midwest" if globe.region_index("midwest") >= 0 else globe.facing_region()), "Go to the launch region and pick a map"); _play.disabled = true; box.add_child(_play)
	box.add_child(_item("Creative", func() -> void: _show_page(_creative_box), "Sandbox: teams, every gun, unlimited ammo"))
	_upd = _item("Update", func() -> void: (get_parent().get("updater") as Node).call("install"), "Download the latest patch and come straight back here", 40); _upd.visible = false; box.add_child(_upd)
	box.add_child(_item("Settings", _settings))
	box.add_child(_item("Credits", func() -> void: _show_page(_credits_box)))
	box.add_child(_item("Quit", func() -> void: get_tree().quit()))
	if not GameMode.store_build(): box.add_child(_gap(40))
	var dv := _item("Developer", func() -> void: _start(false); (get_parent().get("map_editor") as Node).call("set_active", true), "Map editor", 20); box.add_child(dv)      # editor/editor.gd
	dv.visible = not GameMode.store_build(); _dev = dv
	dv.add_theme_color_override("font_color", Color(1, 1, 1, 0.4))
	_creative_box = VBoxContainer.new(); _creative_box.visible = false; both.add_child(_creative_box)         # the creative-mode start screen, same plain style
	_creative_box.add_child(_item("Creative", func() -> void: pass, "", 64)); (_creative_box.get_child(0) as Button).disabled = true
	_creative_box.add_child(Widgets.label("Unlimited ammo, every gun in your pack, and teams that fight beside you.", UITheme.FS, Color(1, 1, 1, 0.5)))
	_creative_box.add_child(_gap(14))
	var sl := Widgets.slider("Extra squads (4 each)", 0.0, 5.0, 1.0, func(v: float) -> void: _squads = int(round(v)), "%d", 1.0); sl.custom_minimum_size = Vector2(360, 0); _creative_box.add_child(sl)
	_creative_box.add_child(_gap(18))
	_creative_box.add_child(_item("Start", func() -> void: GameMode.creative = true; GameMode.extra_squads = _squads; _start(false), "", 48))
	_creative_box.add_child(_item("Back", func() -> void: _show_page(null), "", 48))
	_credits_box = VBoxContainer.new(); _credits_box.add_theme_constant_override("separation", 10); _credits_box.visible = false; both.add_child(_credits_box)
	_credits_box.add_child(Widgets.label("Credits", 48, Color.WHITE))
	var sc := ScrollContainer.new(); sc.custom_minimum_size = Vector2(620, 420); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; _credits_box.add_child(sc)
	var cr := Widgets.label(credits_text(), 15, Color(1, 1, 1, 0.82)); cr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; cr.custom_minimum_size = Vector2(590, 0); sc.add_child(cr)
	_credits_box.add_child(_item("Back", func() -> void: _show_page(null), "", 40))
	_hud_show(false)
	var place := func() -> void: left.position = Vector2(max(56.0, get_viewport().get_visible_rect().size.x * 0.06), max(40.0, (get_viewport().get_visible_rect().size.y - left.size.y) * 0.42)).round()
	left.resized.connect(place); get_viewport().size_changed.connect(place); place.call()
	var up := get_parent().get("updater") as Node
	if up != null: up.connect("changed", _sync_update); _sync_update()
	var dr := get_parent().get("data_reload") as Node
	if dr != null: dr.call("watch_dir", "res://ui"); dr.connect("reloaded", func(paths: Array) -> void: if paths.has("res://ui/regions.json"): globe.reload())      # F4 / hot reload
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_viewport().disable_3d = true                      # the menu is flat UI + its own globe viewport: skip rendering the game world behind it

# The menu words fade with the globe's zoom; a hidden panel must not eat clicks.
func _process(_dt: float) -> void:
	if not _open or not _root.visible: return
	if globe.clean: return
	var a := clampf(1.0 - globe.zoom * 2.2, 0.0, 1.0)
	_left.modulate.a = a; _left.visible = a > 0.02

# Placeholder credits for the store build: names and licences still to be checked before release (docs/missing-assets.md).
static func credits_text() -> String:
	return "\n".join(PackedStringArray(["GROUND ZERO", "Design and direction: [studio name]", "Development: [team]", "",
		"Art: POLYGON and INTERFACE packs by Synty Studios", "Animation: [sources to be listed]", "Sound and music: [sources to be listed]",
		"Font: Oxanium (SIL Open Font License)", "Globe map data: Natural Earth (public domain)", "",
		"Made with Godot Engine", Engine.get_license_text()]))

# The left column shows the menu words, or one page in their place (null = the words).
func _show_page(page: Control) -> void:
	_main_box.visible = page == null; _creative_box.visible = page == _creative_box; _credits_box.visible = page == _credits_box
	globe.set_news_visible(page == null)

func _end_backdrop() -> void:
	get_viewport().disable_3d = false

# Called by main.gd once the world is ready: hold the game and let the player start.
func loaded() -> void:
	_ready_to_play = true; var ver := str(get_parent().get("version")) if get_parent().get("version") != null else FileAccess.get_file_as_string("res://VERSION").strip_edges()
	_status.text = ("v" + ver) if ver != "" and ver != "<null>" else ""
	_play.disabled = false; _play.grab_focus()
	if Save.exists() and not Save.read().is_empty(): _cont.disabled = false; _cont.tooltip_text = "Load your last save"; _cont.grab_focus()
	if _open: get_tree().paused = true; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

# An update relaunched the game: save already applied by main.gd, go straight in.
func resume_now() -> void:
	_start(false)

func _sync_update() -> void:
	var u := get_parent().get("updater") as Node
	var av := (u.get("available") as Dictionary) if u != null else {}
	_upd.visible = not av.is_empty()
	if not av.is_empty(): _upd.text = ("Updating..." if (u.get("busy") as bool) else "Update to v%s" % av["version"]); _upd.disabled = u.get("busy") as bool

func _start(load_save: bool = false) -> void:
	if not _ready_to_play: return
	if load_save: Save.apply(get_parent(), Save.read())
	elif GameMode.creative: GameMode.apply(get_parent())
	elif GameMode.survival: GameMode.apply_survival(get_parent())
	_open = false; _root.visible = false; get_tree().paused = false; _hud_show(true); _end_backdrop()
	var main := get_parent()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if (main.get("rts") as bool) else Input.MOUSE_MODE_CAPTURED

func _hud_show(on: bool) -> void:          # the game HUD stays out of the menu's way
	var h := get_parent().get("hud_ui") as CanvasLayer
	if h != null: h.visible = on

func _item(text: String, on_press: Callable, tip: String = "", size: int = 64) -> Button: return Globe.item(text, on_press, tip, size)

func _gap(h: int) -> Control:
	var c := Control.new(); c.custom_minimum_size = Vector2(0, h); return c

func _settings() -> void:
	_root.visible = false; get_viewport().disable_3d = false
	(get_parent().get("pause_menu") as Node).call("set_paused", true)

# The settings panel was closed while the main menu is open: come back to the menu, still paused.
func reshow() -> void:
	_root.visible = true; _hud_show(false); get_viewport().disable_3d = true; get_tree().paused = _ready_to_play; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
