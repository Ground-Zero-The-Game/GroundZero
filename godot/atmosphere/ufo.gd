extends Node
# Weird sky events (A11): a very rare tiny craft crosses the sky, mostly at dusk and night. Small, far, fast, faint coloured lights, 2-3 s,
# barely any sound, then a sudden hard turn: players should doubt what they saw. Idle cost: one timer. Toggle + debug button in the Debug tab.
const SHADER := preload("res://atmosphere/ufo.gdshader")
var data: Resource
var atmo: Node
var enabled: bool = true
var active: bool = false
var _quad: MeshInstance3D
var _mat: ShaderMaterial
var _t: float = 0.0
var _dur: float = 2.6
var _az: float = 0.0
var _el: float = 0.5
var _daz: float = 0.5
var _del: float = 0.0
var _turn_at: float = 0.6
var _next_in: float = 1200.0
var _rng := RandomNumberGenerator.new()

func setup(d: Resource, a: Node) -> void:
	data = d; atmo = a; _rng.randomize()
	var q := QuadMesh.new(); q.size = Vector2.ONE
	_mat = ShaderMaterial.new(); _mat.shader = SHADER
	_quad = MeshInstance3D.new(); _quad.mesh = q; _quad.material_override = _mat; _quad.visible = false
	_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _quad.extra_cull_margin = 4000.0; add_child(_quad)
	_schedule()

func _schedule() -> void:
	var ev := data.get("ufo_every") as Vector2
	_next_in = _rng.randf_range(ev.x, ev.y)

func trigger() -> void:          # debug button / smoke test
	_az = _rng.randf() * TAU; _el = deg_to_rad(_rng.randf_range(22.0, 48.0))
	_daz = deg_to_rad(_rng.randf_range(28.0, 45.0)) * (1.0 if _rng.randf() < 0.5 else -1.0); _del = deg_to_rad(_rng.randf_range(-6.0, 6.0))
	_dur = _rng.randf_range(2.2, 3.0); _turn_at = _rng.randf_range(0.45, 0.7); _t = 0.0; active = true; _quad.visible = true
	var amb := atmo.get("ambient") as Node
	if amb != null: amb.call("play_global", ["res://atmosphere/audio/ufo_hum.ogg"], -28.0)

func _process(dt: float) -> void:
	if not active:
		if enabled:
			_next_in -= dt
			if _next_in <= 0.0:
				_schedule()
				var wx := atmo.get("weather") as Node
				var grey := (wx.get("cur") as Dictionary)["grey"] as float if wx != null else 0.0
				if (atmo.get("lamp_level") as float) > 0.6 and grey < 0.4: trigger()      # dusk or night, fairly clear sky
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null: active = false; _quad.visible = false; return
	_t += dt
	if _t >= _dur: active = false; _quad.visible = false; return
	var u := _t / _dur
	var az := _az + _daz * _t * (1.0 if u < _turn_at else -0.35)           # hard turn and slow down partway
	var el := _el + _del * _t * (1.0 if u < _turn_at else -2.0)
	var dir := Vector3(cos(el) * sin(az), sin(el), cos(el) * cos(az))
	var r := (atmo.get("sky_radius") as float) * 0.8
	_quad.global_position = cam.global_position + dir * r
	_quad.scale = Vector3.ONE * (r * 0.032)                                # under 2 degrees across: tiny but readable
	_mat.set_shader_parameter("amount", sin(PI * clampf(u, 0.0, 1.0)) * 0.9)  # fades in and out

func build_menu(box: VBoxContainer) -> void:
	var tg := CheckButton.new(); tg.text = "Weird sky events"; tg.button_pressed = enabled; box.add_child(tg)
	tg.toggled.connect(func(on: bool) -> void: enabled = on; atmo.call("_save_settings"))
	var b := Button.new(); b.text = "Weird sky event now"; b.custom_minimum_size = Vector2(0, 36); box.add_child(b)
	b.pressed.connect(trigger)
