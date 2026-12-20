extends CanvasLayer
# Main menu + loading screen. Shown over the world while it loads ("Loading..."), then the game is held paused until
# the player picks New game / Continue. Skipped in headless runs (tests, CI) and with GZ_NOMENU=1.
# main.gd creates it (`menu_ui`) and calls `loaded()` when the player and zombies are spawned.
const UITheme := preload("res://ui/theme.gd")
const Widgets := preload("res://ui/widgets.gd")
const Save := preload("res://ui/save.gd")
const GameMode := preload("res://ui/game_mode.gd")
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
var _cam: Camera3D                    # backdrop camera: slowly circles the survivor while the menu is up
var _ang: float = 0.6

static func wanted() -> bool:
	return DisplayServer.get_name() != "headless" and OS.get_environment("GZ_NOMENU") == ""

func is_open() -> bool: return _open

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	_root = Control.new(); _root.set_anchors_preset(Control.PRESET_FULL_RECT); _root.theme = UITheme.get_theme(); add_child(_root)
	var dim := ColorRect.new(); dim.set_anchors_preset(Control.PRESET_FULL_RECT); dim.color = Color(0.05, 0.04, 0.03, 0.55); _root.add_child(dim)
	var panel := Widgets.panel(Vector2(440, 0)); panel.set_anchors_preset(Control.PRESET_CENTER); _root.add_child(panel)
	var both := Widgets.vbox(); panel.add_child(both)
	var box := Widgets.vbox(); box.add_theme_constant_override("separation", 10); both.add_child(box); _main_box = box
	var t := Widgets.label("GROUND ZERO", 48, UITheme.C_ACCENT); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; box.add_child(t)
	_status = Widgets.label("Loading...", UITheme.FS, UITheme.C_MUTED); _status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; box.add_child(_status)
	box.add_child(_gap(8))
	_cont = Widgets.button("Continue", func() -> void: _start(true), "No saved game yet"); _cont.disabled = true; box.add_child(_cont)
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
	var centre := func() -> void: panel.position = ((Vector2(get_viewport().get_visible_rect().size) - panel.size) * 0.5).round()
	panel.resized.connect(centre); centre.call()
	var up := get_parent().get("updater") as Node
	if up != null: up.connect("changed", _sync_update); _sync_update()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

# Called by main.gd once the world is ready: hold the game and let the player start.
func _process(dt: float) -> void:
	if not _open or not _root.visible: return
	var p := get_parent().get("player") as Node3D
	if p == null: return
	if _cam == null:
		_cam = Camera3D.new(); _cam.fov = 55.0; _cam.near = 0.4; get_parent().add_child(_cam)
	_ang += dt * 0.12
	var c := p.global_position + Vector3(0, 1.1, 0)
	_cam.global_position = c + Vector3(sin(_ang) * 6.5, 1.5, cos(_ang) * 6.5)
	_cam.look_at(c, Vector3.UP); if not _cam.current: _cam.current = true

func _end_backdrop() -> void:
	if _cam != null:
		var pl := get_parent().get("player") as Node
		_cam.queue_free(); _cam = null
		if pl != null and pl.get("cam") != null: (pl.get("cam") as Camera3D).current = true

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
	_root.visible = false
	(get_parent().get("pause_menu") as Node).call("set_paused", true)

# The settings panel was closed while the main menu is open: come back to the menu, still paused.
func reshow() -> void:
	_root.visible = true; _hud_show(false); _ang = _ang; get_tree().paused = _ready_to_play; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
