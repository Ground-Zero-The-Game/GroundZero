extends CanvasLayer
# Pause + settings menu. Esc opens/closes it; M mutes. Runs while the tree is paused.
# Settings are saved to user://settings.cfg and applied at start.
const Gfx := preload("res://ui/gfx.gd")
const UITheme := preload("res://ui/theme.gd")
const Widgets := preload("res://ui/widgets.gd")
const PATH := "user://settings.cfg"
var panel: PanelContainer
var volume: float = 0.5          # 0..1 master volume
var mouse_sens: float = 1.0      # multiplier on look speed
var quality: int = 1             # 0 Low, 1 Medium (default: the target PC is low-to-mid), 2 High (ui/gfx.gd)
var _gfx_button: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	_load()
	panel = PanelContainer.new(); panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(460, 0); panel.visible = false; panel.theme = UITheme.get_theme(); add_child(panel)
	var box := Widgets.vbox(); panel.add_child(box)
	var title := Widgets.label("PAUSED", UITheme.FS_TITLE, UITheme.C_ACCENT); title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	box.add_child(Widgets.slider("Volume", 0.0, 1.0, volume, func(v: float) -> void: volume = v; _apply()))
	box.add_child(Widgets.slider("Mouse sensitivity", 0.2, 3.0, mouse_sens, func(v: float) -> void: mouse_sens = v; _apply()))
	_gfx_button = Widgets.button("", func() -> void: quality = (quality + 1) % 3; _apply_gfx()); box.add_child(_gfx_button)
	for c: Node in get_parent().get_children():       # atmosphere/ adds its time-of-day controls here
		if c.has_method("build_menu"): c.call("build_menu", box)
	box.add_child(Widgets.button("Resume  (Esc)", func() -> void: set_paused(false)))
	box.add_child(Widgets.button("Spawn 10 zombies near me", _spawn_test_zombies))
	box.add_child(Widgets.button("Open bug reports folder", func() -> void: get_parent().get("bug_report").call("open_folder")))
	box.add_child(Widgets.button("Quit game", func() -> void: get_tree().quit()))
	_apply(); _apply_gfx()
	panel.position = (Vector2(get_viewport().get_visible_rect().size) - Vector2(460, 760)) * 0.5

func _spawn_test_zombies() -> void:
	var main := get_parent()
	var p := main.get("player") as Node3D
	if p == null: return
	main.call("spawn_zombies", 10, p.global_position, 8.0, 18.0)
	set_paused(false)

func _apply_gfx() -> void:
	Gfx.apply(self, quality)
	_gfx_button.text = "Graphics: %s   (Low / Medium / High)" % Gfx.NAMES[quality]
	_save()

func _apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
	AudioServer.set_bus_mute(0, volume <= 0.001)

func _load() -> void:
	var cf := ConfigFile.new()
	if cf.load(PATH) == OK:
		volume = cf.get_value("audio", "volume", volume) as float
		mouse_sens = cf.get_value("input", "mouse_sens", mouse_sens) as float
		quality = cf.get_value("graphics", "quality2", quality) as int

func _save() -> void:
	var cf := ConfigFile.new(); cf.load(PATH)      # keep other sections (atmosphere/)
	cf.set_value("audio", "volume", volume); cf.set_value("input", "mouse_sens", mouse_sens); cf.set_value("graphics", "quality2", quality)
	cf.save(PATH)

func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey) or not (e as InputEventKey).pressed or (e as InputEventKey).echo: return
	var k := (e as InputEventKey).keycode
	if get_parent().get("bug_report") != null and (get_parent().get("bug_report").get("_open") as bool): return
	if k == KEY_ESCAPE: set_paused(not get_tree().paused)
	elif k == KEY_M: AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0))

func set_paused(on: bool) -> void:
	get_tree().paused = on; panel.visible = on
	if not on: _save()
	var rts := get_parent().get("rts") as bool
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if (on or rts) else Input.MOUSE_MODE_CAPTURED
