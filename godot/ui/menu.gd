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
var _main_box: VBoxContainer
var _creative_box: VBoxContainer
var _squads: int = 1
var _status: Label
var _open: bool = true
var _ready_to_play: bool = false
var globe: Globe                      # the home-menu globe (ui/globe.gd): same screen, same state machine as the menu words
var _left: PanelContainer             # the menu words (left); they fade out while the globe zooms into a region

static func wanted() -> bool:
	return DisplayServer.get_name() != "headless" and OS.get_environment("GZ_NOMENU") == ""

func is_open() -> bool: return _open

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	_root = Control.new(); _root.set_anchors_preset(Control.PRESET_FULL_RECT); _root.theme = UITheme.get_theme(); add_child(_root)
	globe = Globe.new(); _root.add_child(globe)
	globe.start_map.connect(func(_r: String, _m: String, _s: int) -> void: GameMode.reset(); GameMode.survival = true; _start(false))      # every map loads the starter map until the generator exists
	var panel := Widgets.panel(Vector2(440, 0)); panel.set_anchors_preset(Control.PRESET_TOP_LEFT); _root.add_child(panel); _left = panel
	var both := Widgets.vbox(); panel.add_child(both)
	var box := Widgets.vbox(); box.add_theme_constant_override("separation", 10); both.add_child(box); _main_box = box
	var t := Widgets.label("GROUND ZERO", 48, UITheme.C_ACCENT); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; box.add_child(t)
	_status = Widgets.label("Loading...", UITheme.FS, UITheme.C_MUTED); _status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; box.add_child(_status)
	box.add_child(_gap(8))
	_cont = Widgets.button("Continue", func() -> void: _start(true), "No saved game yet"); _cont.disabled = true; box.add_child(_cont)
	box.add_child(Widgets.button("Play: choose a region", func() -> void: globe.go_region(globe.facing_region()), "Turn the globe to a region, see its areas and maps"))
	_play = Widgets.button("Survival", func() -> void: GameMode.reset(); GameMode.survival = true; _start(false), "One survivor. Scavenge, hold out, grow."); _play.disabled = true; box.add_child(_play)
	box.add_child(Widgets.button("Creative mode", func() -> void: _main_box.visible = false; _creative_box.visible = true, "Sandbox: teams, every gun, unlimited ammo"))
	_upd = Widgets.button("Update", func() -> void: (get_parent().get("updater") as Node).call("install"), "Download the latest patch and come straight back here"); _upd.visible = false; box.add_child(_upd)
	box.add_child(_gap(8))
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 10); box.add_child(row)
	var st := Widgets.button("Settings", _settings); st.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(st)
	var dv := Widgets.button("Developer", func() -> void: _start(false); (get_parent().get("map_editor") as Node).call("set_active", true), "Map editor")      # editor/editor.gd
	dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(dv)
	var qt := Widgets.button("Quit", func() -> void: get_tree().quit()); qt.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(qt)
	_creative_box = Widgets.vbox(); _creative_box.visible = false; both.add_child(_creative_box)         # the creative-mode start screen
	var ct := Widgets.label("CREATIVE MODE", 30, UITheme.C_ACCENT); ct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _creative_box.add_child(ct)
	_creative_box.add_child(Widgets.label("Unlimited ammo, every gun in your pack, and teams that fight beside you.", UITheme.FS_SMALL, UITheme.C_MUTED))
	_creative_box.add_child(Widgets.slider("Extra squads (4 each)", 0.0, 5.0, 1.0, func(v: float) -> void: _squads = int(round(v)), "%d", 1.0))
	_creative_box.add_child(Widgets.button("Start creative", func() -> void: GameMode.creative = true; GameMode.extra_squads = _squads; _start(false)))
	_creative_box.add_child(Widgets.button("Back", func() -> void: _creative_box.visible = false; _main_box.visible = true))
	_hud_show(false)
	var place := func() -> void: panel.position = Vector2(46, maxf(24.0, (get_viewport().get_visible_rect().size.y - panel.size.y) * 0.5)).round()
	panel.resized.connect(place); get_viewport().size_changed.connect(place); place.call()
	var up := get_parent().get("updater") as Node
	if up != null: up.connect("changed", _sync_update); _sync_update()
	var dr := get_parent().get("data_reload") as Node
	if dr != null: dr.call("watch_dir", "res://ui"); dr.connect("reloaded", func(paths: Array) -> void: if paths.has("res://ui/regions.json"): globe.reload())      # F4 / hot reload
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_viewport().disable_3d = true                      # the menu is flat UI + its own globe viewport: skip rendering the game world behind it

# The menu words fade with the globe's zoom; a hidden panel must not eat clicks.
func _process(_dt: float) -> void:
	if not _open or not _root.visible: return
	var a := clampf(1.0 - globe.zoom * 2.2, 0.0, 1.0)
	_left.modulate.a = a; _left.visible = a > 0.02

func _end_backdrop() -> void:
	get_viewport().disable_3d = false

# Called by main.gd once the world is ready: hold the game and let the player start.
func loaded() -> void:
	_ready_to_play = true; _status.text = "v%s" % (get_parent().get("version") as String)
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

func _gap(h: int) -> Control:
	var c := Control.new(); c.custom_minimum_size = Vector2(0, h); return c

func _settings() -> void:
	_root.visible = false; get_viewport().disable_3d = false
	(get_parent().get("pause_menu") as Node).call("set_paused", true)

# The settings panel was closed while the main menu is open: come back to the menu, still paused.
func reshow() -> void:
	_root.visible = true; _hud_show(false); get_viewport().disable_3d = true; get_tree().paused = _ready_to_play; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
