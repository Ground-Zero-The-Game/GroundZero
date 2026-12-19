extends CanvasLayer
# Main menu + loading screen. Shown over the world while it loads ("Loading..."), then the game is held paused until
# the player picks New game / Continue. Skipped in headless runs (tests, CI) and with GZ_NOMENU=1.
# main.gd creates it (`menu_ui`) and calls `loaded()` when the player and zombies are spawned.
const UITheme := preload("res://ui/theme.gd")
const Widgets := preload("res://ui/widgets.gd")
const Save := preload("res://ui/save.gd")
var _root: Control
var _play: Button
var _cont: Button
var _upd: Button
var _status: Label
var _open: bool = true
var _ready_to_play: bool = false

static func wanted() -> bool:
	return DisplayServer.get_name() != "headless" and OS.get_environment("GZ_NOMENU") == ""

func is_open() -> bool: return _open

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	_root = Control.new(); _root.set_anchors_preset(Control.PRESET_FULL_RECT); _root.theme = UITheme.get_theme(); add_child(_root)
	var dim := ColorRect.new(); dim.set_anchors_preset(Control.PRESET_FULL_RECT); dim.color = Color(0.05, 0.04, 0.03, 0.82); _root.add_child(dim)
	var panel := Widgets.panel(Vector2(380, 0)); panel.set_anchors_preset(Control.PRESET_CENTER); _root.add_child(panel)
	var box := Widgets.vbox(); panel.add_child(box)
	var t := Widgets.label("GROUND ZERO", 44, UITheme.C_ACCENT); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; box.add_child(t)
	_status = Widgets.label("Loading...", UITheme.FS, UITheme.C_MUTED); _status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; box.add_child(_status)
	_cont = Widgets.button("Continue", func() -> void: _start(true), "No saved game yet"); _cont.disabled = true; box.add_child(_cont)
	_play = Widgets.button("New game", func() -> void: _start(false)); _play.disabled = true; box.add_child(_play)
	_upd = Widgets.button("Update", func() -> void: (get_parent().get("updater") as Node).call("install"), "Download the latest patch and come straight back here"); _upd.visible = false; box.add_child(_upd)
	box.add_child(Widgets.button("Settings", _settings))
	box.add_child(Widgets.button("Developer (map editor)", func() -> void: _start(false); (get_parent().get("map_editor") as Node).call("set_active", true)))      # editor/editor.gd
	box.add_child(Widgets.button("Quit", func() -> void: get_tree().quit()))
	panel.position = (Vector2(get_viewport().get_visible_rect().size) - Vector2(380, 330)) * 0.5
	var up := get_parent().get("updater") as Node
	if up != null: up.connect("changed", _sync_update); _sync_update()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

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
	_open = false; _root.visible = false; get_tree().paused = false
	var main := get_parent()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if (main.get("rts") as bool) else Input.MOUSE_MODE_CAPTURED

func _settings() -> void:
	_root.visible = false
	(get_parent().get("pause_menu") as Node).call("set_paused", true)

# The settings panel was closed while the main menu is open: come back to the menu, still paused.
func reshow() -> void:
	_root.visible = true; get_tree().paused = _ready_to_play; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
