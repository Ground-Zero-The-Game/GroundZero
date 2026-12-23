extends Node
# God rays + dust motes (thread GZ · Atmosphere). A fullscreen screen-space pass (godray.gdshader) and a small particle field of
# dust motes near the camera, both tinted by the sun and strongest when the sun is low and in front of the camera.
# Per preset (data: atmosphere.tres godray_by_quality): Low off, Medium 10 samples, High 20 samples; dust 0 / 120 / 260 motes.
const RAY_SHADER := preload("res://atmosphere/godray.gdshader")
const SHAFT_SHADER := preload("res://atmosphere/shaft.gdshader")
const DUST_SHADER := preload("res://atmosphere/dust.gdshader")
var data: Resource
var atmo: Node
var rays: MeshInstance3D
var _mat: ShaderMaterial
var dust: GPUParticles3D
var _dust_mat: ShaderMaterial
var _quality: int = -1
var _shafts: Array[MeshInstance3D] = []
var _shaft_mats: Array[ShaderMaterial] = []
var _shaft_t: float = 0.0
var _g: Dictionary = {}
var _last_dust: Color = Color(0, 0, 0, -1)
var _last_speed: float = -1.0
var amount: float = 0.0              # 0..1 how strong the rays are right now (for tests and tuning)

func setup(d: Resource, a: Node) -> void:
	data = d; atmo = a
	var q := QuadMesh.new(); q.size = Vector2(2, 2)
	_mat = ShaderMaterial.new(); _mat.shader = RAY_SHADER
	rays = MeshInstance3D.new(); rays.mesh = q; rays.material_override = _mat; rays.extra_cull_margin = 16384.0
	rays.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; rays.visible = false; add_child(rays)
	dust = GPUParticles3D.new(); dust.local_coords = false; dust.lifetime = 9.0; dust.emitting = false
	dust.visibility_aabb = AABB(Vector3(-30, -12, -30), Vector3(60, 24, 60)); dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents = Vector3(14, 5, 14)
	pm.direction = Vector3(0.3, 0.1, 0.2); pm.spread = 180.0; pm.initial_velocity_min = 0.05; pm.initial_velocity_max = 0.3
	pm.gravity = Vector3(0.04, -0.01, 0.02); pm.scale_min = 0.5; pm.scale_max = 1.4
	pm.turbulence_enabled = false
	var fade := Gradient.new(); fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)]); fade.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var gt := GradientTexture1D.new(); gt.gradient = fade; pm.color_ramp = gt
	dust.process_material = pm
	var m := QuadMesh.new(); m.size = Vector2(0.09, 0.09)
	_dust_mat = ShaderMaterial.new(); _dust_mat.shader = DUST_SHADER; m.material = _dust_mat; dust.draw_pass_1 = m
	add_child(dust)
	for i in 5:                                       # five shafts (data: shafts per preset); hidden until the preset asks for them
		var sh := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(1, 1); sh.mesh = qm
		var sm := ShaderMaterial.new(); sm.shader = SHAFT_SHADER; sm.set_shader_parameter("seed", float(i) * 1.7)
		sh.material_override = sm; sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; sh.visible = false; sh.extra_cull_margin = 200.0
		add_child(sh); _shafts.append(sh); _shaft_mats.append(sm)

func set_quality(q: int) -> void:
	if q == _quality: return
	_quality = q
	var g := (data.get("godray_by_quality") as Array)[clampi(q, 0, 2)] as Dictionary
	if OS.has_environment("GZ_NORAYS"): g = {"samples": 0, "dust": 0}     # for before/after screenshots
	_mat.set_shader_parameter("samples", g.get("samples", 0) as int)
	dust.amount = maxi(g.get("dust", 0) as int, 1)
	_g = g
	if OS.has_environment("GZ_SHAFTS"): _g["shafts"] = OS.get_environment("GZ_SHAFTS").to_int()
	if OS.has_environment("GZ_SCREENRAYS"): _g["samples"] = OS.get_environment("GZ_SCREENRAYS").to_int()
	_mat.set_shader_parameter("samples", _g.get("samples", 0) as int)

func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var key := atmo.get("_key") as DirectionalLight3D
	var g := _g
	var samples := g.get("samples", 0) as int
	if cam == null or key == null: rays.visible = false; dust.emitting = false; amount = 0.0; return
	var to_sun := key.global_transform.basis.z.normalized()            # the light travels along -z, so the sun is along +z
	var facing := cam.global_transform.basis.z * -1.0
	var f := clampf((facing.dot(to_sun) - 0.05) / 0.6, 0.0, 1.0)         # sun in front of the camera
	var low := 1.0 - clampf((to_sun.y - 0.05) / 0.6, 0.0, 1.0)           # lower sun, stronger shafts
	var energy := clampf((key.light_energy / 1.8), 0.0, 1.0)
	var weather := atmo.get("weather") as Node
	var clear := 1.0 - (weather.get("cur") as Dictionary)["grey"] as float if weather != null else 1.0
	amount = f * (0.35 + 0.65 * low) * energy * clear
	var sun_pos := cam.global_position + to_sun * 500.0
	_update_shafts(cam, key, to_sun, amount)
	var on := samples > 0 and amount > 0.01 and not cam.is_position_behind(sun_pos)
	rays.visible = on
	if on:
		var vp := get_viewport().get_visible_rect().size
		var sp := cam.unproject_position(sun_pos)
		_mat.set_shader_parameter("sun_uv", sp / vp)
		_mat.set_shader_parameter("strength", amount * (data.get("godray_strength") as float))
		_mat.set_shader_parameter("tint", key.light_color.lerp(Color(1.0, 0.5, 0.22), 0.6))
		rays.global_position = cam.global_position - cam.global_transform.basis.z * 1.0
	var sp := 0.1 + 0.9 * (atmo.call("eff_motion") as float)
	if absf(sp - _last_speed) > 0.005: _last_speed = sp; dust.speed_scale = sp
	var dust_on := (g.get("dust", 0) as int) > 0 and (0.25 + 0.75 * low) * energy * clear > 0.05
	dust.emitting = dust_on
	if dust_on:
		dust.global_position = cam.global_position + Vector3(0, 2.0, 0)
		var c := key.light_color.lerp(Color(1.0, 0.8, 0.5), 0.4)
		var dc := Color(c.r, c.g, c.b, snappedf((0.25 + 0.75 * low) * energy * clear * (data.get("dust_alpha") as float), 0.02))
		if dc != _last_dust: _last_dust = dc; (dust.process_material as ParticleProcessMaterial).color = dc

# Sun shafts: a few tall additive quads along the sun's direction around the camera, refreshed on a timer, hidden when the sun is behind.
func _update_shafts(cam: Camera3D, key: DirectionalLight3D, to_sun: Vector3, amt: float) -> void:
	var n := _g.get("shafts", 0) as int
	var strength := amt * (data.get("shaft_strength") as float) * (1.0 - smoothstep(8.0, 22.0, cam.global_position.y))      # street-level effect: from rooftops the quads read as wedges
	for i in _shafts.size():
		_shafts[i].visible = i < n and strength > 0.01
	if n <= 0 or strength <= 0.01: return
	_shaft_t -= get_process_delta_time()
	if _shaft_t > 0.0: return
	_shaft_t = 0.25
	var flat := Vector3(to_sun.x, 0.0, to_sun.z).normalized()
	var side := flat.cross(Vector3.UP).normalized()
	var tint := key.light_color.lerp(Color(1.0, 0.6, 0.3), 0.5)
	var base := Vector3(cam.global_position.x, 0.0, cam.global_position.z)
	for i in mini(n, _shafts.size()):
		var u := float(i) - float(n - 1) * 0.5                      # spread across the view
		var ground := base + flat * (70.0 + 14.0 * float((i * 7) % 3)) + side * (u * 22.0)
		var length := 90.0
		var centre := ground + to_sun * (length * 0.5)
		var width := 15.0 + 6.0 * float(i % 2)
		var up_axis := to_sun
		var right := side
		var nrm := up_axis.cross(right).normalized()
		var b := Basis(right * width, up_axis * length, nrm)       # quad is 1x1: x = width, y = length
		_shafts[i].global_transform = Transform3D(b, centre)
		_shaft_mats[i].set_shader_parameter("tint", tint); _shaft_mats[i].set_shader_parameter("strength", strength)
