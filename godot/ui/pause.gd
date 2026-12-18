extends CanvasLayer
# Pause + settings menu. Esc opens/closes it; M mutes. Runs while the tree is paused.
# Settings are saved to user://settings.cfg and applied at start.
const Gfx := preload("res://ui/gfx.gd")
const PATH := "user://settings.cfg"
var panel: PanelContainer
var volume: float = 0.5          # 0..1 master volume
var mouse_sens: float = 1.0      # multiplier on look speed
var quality: int = 1             # 0 Low, 1 Medium (default: the target PC is low-to-mid), 2 High (ui/gfx.gd)
var _gfx_button: Button
var _vol_label: Label
var _sens_label: Label

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	_load()
	panel = PanelContainer.new(); panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(460, 0); panel.visible = false; add_child(panel)
	var mg := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]: mg.add_theme_constant_override("margin_" + side, 24)
	panel.add_child(mg)
	var box := VBoxContainer.new(); box.add_theme_constant_override("separation", 14); mg.add_child(box)
	var title := Label.new(); title.text = "PAUSED"; title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32); box.add_child(title)
	_vol_label = Label.new(); box.add_child(_vol_label)
	box.add_child(_slider(0.0, 1.0, volume, func(v: float) -> void: volume = v; _apply()))
	_sens_label = Label.new(); box.add_child(_sens_label)
	box.add_child(_slider(0.2, 3.0, mouse_sens, func(v: float) -> void: mouse_sens = v; _apply()))
	_gfx_button = _button("", func() -> void: quality = (quality + 1) % 3; _apply_gfx()); box.add_child(_gfx_button)
	for c: Node in get_parent().get_children():       # atmosphere/ adds its time-of-day controls here
		if c.has_method("build_menu"): c.call("build_menu", box)
	box.add_child(_button("Resume  (Esc)", func() -> void: set_paused(false)))
	box.add_child(_button("Spawn 10 zombies near me", _spawn_test_zombies))
	box.add_child(_button("Open bug reports folder", func() -> void: get_parent().get("bug_report").call("open_folder")))
	box.add_child(_button("Quit game", func() -> void: get_tree().quit()))
	_apply(); _apply_gfx()
	panel.position = (Vector2(get_viewport().get_visible_rect().size) - Vector2(460, 760)) * 0.5

func _spawn_test_zombies() -> void:
	var main := get_parent()
	var p := main.get("player") as Node3D
	if p == null: return
	main.call("spawn_zombies", 10, p.global_position, 8.0, 18.0)
	set_paused(false)

func _slider(lo: float, hi: float, value: float, on_change: Callable) -> HSlider:
	var s := HSlider.new(); s.min_value = lo; s.max_value = hi; s.step = 0.01; s.value = value
	s.custom_minimum_size = Vector2(400, 28); s.value_changed.connect(on_change)
	return s

func _button(text: String, on_press: Callable) -> Button:
	var b := Button.new(); b.text = text; b.custom_minimum_size = Vector2(0, 44); b.pressed.connect(on_press)
	return b

func _apply_gfx() -> void:
	Gfx.apply(self, quality)
	_gfx_button.text = "Graphics: %s   (Low / Medium / High)" % Gfx.NAMES[quality]
	_save()

func _apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
	AudioServer.set_bus_mute(0, volume <= 0.001)
	if _vol_label: _vol_label.text = "Volume: %d%%" % int(round(volume * 100.0))
	if _sens_label: _sens_label.text = "Mouse sensitivity: %d%%" % int(round(mouse_sens * 100.0))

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
