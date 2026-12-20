extends Node
# Ambient effects (thread GZ · Atmosphere): fires (firepits and some barrels) with flames, embers, smoke and a flickering warm light,
# far smoke columns for mood, and drifting ash near the camera. Textures: POLYGON Particle FX (atmosphere/fx/, private).
# Data: atmosphere.tres fx_* . Potato-safe: fires beyond fx_range are hidden, only the nearest fx_lights get a real light (no shadows),
# Low has fewer particles and no embers/ash. All particles are GPU billboards; one material per kind, shared.
const TEX := "res://atmosphere/fx/PolygonParticles_%s.png"
var data: Resource
var atmo: Node
var _fires: Array[Dictionary] = []     # {node, pos, light, phase}
var _lights: Array[OmniLight3D] = []
var _columns: Array[GPUParticles3D] = []
var _last_dark: float = -1.0
var _last_motion: float = -1.0
var _ash: GPUParticles3D
var _debris: GPUParticles3D          # leaves and paper blown along by atmo_wind
var _quality: int = -1
var _pick_in: float = 0.0
var _mat_flame: StandardMaterial3D
var _mat_ember: StandardMaterial3D
var _mat_smoke: StandardMaterial3D

func setup(d: Resource, a: Node, city: Node) -> void:
	data = d; atmo = a
	_mat_flame = _mat("Soft_Spot", true); _mat_ember = _mat("Sparkle", true); _mat_smoke = _mat("Smoke_01", false)
	if city != null: _place_fires(city)
	for p: Vector3 in data.get("fx_columns") as Array: _add_column(p)
	_ash = _make_ash(); add_child(_ash)
	_debris = _particles(40, 7.0, _mat_ember, 0.14, Vector2(0.1, 0.6), _ramp([Color(0.55, 0.42, 0.25, 0), Color(0.6, 0.45, 0.28, 0.9), Color(0.5, 0.4, 0.3, 0)], [0.0, 0.2, 1.0]), Vector3(1.5, -0.4, 0.5), 180.0, Vector3(14, 0.3, 14))
	_debris.emitting = false; add_child(_debris)
	_build_lights(2)

func _mat(tex: String, additive: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.billboard_keep_scale = true
	m.particles_anim_h_frames = 1; m.particles_anim_v_frames = 1
	m.vertex_color_use_as_albedo = true; m.albedo_texture = load(TEX % tex) as Texture2D
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	if additive: m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _ramp(cols: Array, offs: Array) -> GradientTexture1D:
	var g := Gradient.new(); g.colors = PackedColorArray(cols); g.offsets = PackedFloat32Array(offs)
	var t := GradientTexture1D.new(); t.gradient = g; return t

func _particles(amount: int, life: float, mat: StandardMaterial3D, size: float, vel: Vector2, ramp: GradientTexture1D, grav: Vector3, spread: float, box: Vector3, scale_curve: Vector2 = Vector2(1, 1)) -> GPUParticles3D:
	var p := GPUParticles3D.new(); p.amount = amount; p.lifetime = life; p.local_coords = false; p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-30, -5, -30), Vector3(60, 80, 60))
	var pm := ParticleProcessMaterial.new(); pm.direction = Vector3(0, 1, 0); pm.spread = spread
	pm.initial_velocity_min = vel.x; pm.initial_velocity_max = vel.y; pm.gravity = grav
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents = box
	pm.color_ramp = ramp; pm.scale_min = scale_curve.x; pm.scale_max = scale_curve.y
	pm.angle_min = -180.0; pm.angle_max = 180.0
	p.process_material = pm
	var q := QuadMesh.new(); q.size = Vector2(size, size); q.material = mat; p.draw_pass_1 = q
	return p

func _make_fire(at: Vector3) -> Node3D:
	var f := Node3D.new(); add_child(f); f.global_position = at
	var warm := _ramp([Color(1.0, 0.85, 0.4, 0.0), Color(1.0, 0.55, 0.15, 0.9), Color(0.9, 0.2, 0.05, 0.0)], [0.0, 0.25, 1.0])
	var flame := _particles(14, 0.9, _mat_flame, 0.55, Vector2(0.8, 1.6), warm, Vector3(0, 1.0, 0), 12.0, Vector3(0.18, 0.05, 0.18), Vector2(0.7, 1.3))
	flame.name = "flame"; f.add_child(flame)
	var ember := _particles(8, 2.2, _mat_ember, 0.07, Vector2(0.6, 1.8), _ramp([Color(1, 0.8, 0.4, 0), Color(1, 0.6, 0.2, 1), Color(0.8, 0.2, 0.05, 0)], [0.0, 0.2, 1.0]), Vector3(0.15, 0.5, 0.05), 30.0, Vector3(0.2, 0.05, 0.2))
	ember.name = "ember"; f.add_child(ember)
	var smoke := _particles(8, 4.5, _mat_smoke, 1.1, Vector2(0.7, 1.2), _ramp([Color(0.3, 0.28, 0.27, 0.0), Color(0.3, 0.28, 0.27, 0.35), Color(0.25, 0.25, 0.27, 0.0)], [0.0, 0.2, 1.0]), Vector3(0.3, 0.35, 0.1), 15.0, Vector3(0.15, 0.05, 0.15), Vector2(1.0, 2.4))
	smoke.position = Vector3(0, 0.5, 0); smoke.name = "smoke"; f.add_child(smoke)
	return f

func _add_column(at: Vector3) -> void:      # a far smoke column: one tall slow smoke emitter, no light
	var f := Node3D.new(); add_child(f); f.global_position = at
	var smoke := _particles(24, 14.0, _mat_smoke, 14.0, Vector2(4.0, 6.0), _ramp([Color(0.2, 0.19, 0.2, 0.0), Color(0.22, 0.2, 0.2, 0.5), Color(0.3, 0.27, 0.28, 0.0)], [0.0, 0.15, 1.0]), Vector3(1.5, 0.8, 0.3), 6.0, Vector3(3, 1, 3), Vector2(1.0, 3.0))
	smoke.visibility_aabb = AABB(Vector3(-200, -10, -200), Vector3(400, 400, 400)); f.add_child(smoke); _columns.append(smoke)

func _make_ash() -> GPUParticles3D:
	var ash := _particles(120, 8.0, _mat_ember, 0.05, Vector2(0.05, 0.25), _ramp([Color(0.7, 0.65, 0.6, 0), Color(0.7, 0.65, 0.6, 0.55), Color(0.7, 0.65, 0.6, 0)], [0.0, 0.3, 1.0]), Vector3(0.25, -0.12, 0.1), 180.0, Vector3(16, 5, 16))
	ash.emitting = false; return ash

func _place_fires(city: Node) -> void:
	var names := data.get("fx_fire_props") as Array; var cap := data.get("fx_fire_max") as int; var share := data.get("fx_barrel_share") as float
	for n: Node in city.find_children("*", "MeshInstance3D", true, false):
		if _fires.size() >= cap: break
		var mi := n as MeshInstance3D
		if mi.mesh == null: continue
		var key := mi.mesh.resource_path.get_file().get_basename()
		if not names.has(key): continue
		var p := mi.global_position
		var r := fposmod(sin(p.x * 12.9898 + p.z * 78.233) * 43758.5453, 1.0)
		if key != "SM_Prop_FirePit_01" and r > share: continue
		var too_close := false
		for o in _fires:
			if (o["pos"] as Vector3).distance_to(p) < 30.0: too_close = true
		if too_close: continue
		var top := (mi.get_aabb().position.y + mi.get_aabb().size.y) * mi.global_transform.basis.get_scale().y
		var f := _make_fire(p + Vector3(0, maxf(top, 0.3), 0))
		_fires.append({"node": f, "pos": f.global_position, "phase": r * 50.0})

func _build_lights(n: int) -> void:
	for l in _lights: l.queue_free()
	_lights.clear()
	for i in n:
		var o := OmniLight3D.new(); o.omni_range = 9.0; o.omni_attenuation = 1.6; o.light_color = Color(1.0, 0.55, 0.22); o.shadow_enabled = false
		o.visible = false; o.light_energy = 0.0; add_child(o); _lights.append(o)

func set_quality(q: int) -> void:
	if q == _quality: return
	_quality = q
	var qd := (data.get("fx_by_quality") as Array)[clampi(q, 0, 2)] as Dictionary
	_build_lights(qd.get("lights", 2) as int)
	for f in _fires:
		var node := f["node"] as Node3D
		(node.get_node("ember") as GPUParticles3D).visible = qd.get("embers", true) as bool
		(node.get_node("flame") as GPUParticles3D).amount = qd.get("flame", 14) as int
	_ash.amount = maxi(qd.get("ash", 0) as int, 1)
	_debris.amount = maxi(qd.get("ash", 0) as int / 3, 1)

func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var qd := (data.get("fx_by_quality") as Array)[clampi(_quality, 0, 2)] as Dictionary
	var rng := data.get("fx_range") as float
	var cp := cam.global_position
	var near: Array[Dictionary] = []
	for f in _fires:
		var d := cp.distance_to(f["pos"] as Vector3)
		var node := f["node"] as Node3D
		node.visible = d < rng
		if node.visible: near.append({"d": d, "f": f})
	near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["d"] as float) < (b["d"] as float))
	var dark := 1.0 - 0.75 * (atmo.get("lamp_level") as float)        # unshaded smoke would glow grey at night: darken it with the light
	if absf(dark - _last_dark) > 0.01: _last_dark = dark; _mat_smoke.albedo_color = Color(dark, dark, dark, 1.0)
	var m := atmo.call("eff_motion") as float
	if absf(m - _last_motion) > 0.005:                      # speed scales only when the Calm setting changes
		_last_motion = m
		_ash.speed_scale = 0.1 + 0.9 * m; _debris.speed_scale = 0.1 + 0.9 * m
		for f in _fires: ((f["node"] as Node3D).get_node("smoke") as GPUParticles3D).speed_scale = 0.5 + 0.5 * m
		for c in _columns: c.speed_scale = 0.1 + 0.9 * m
	var t := Time.get_ticks_msec() * 0.001
	for i in _lights.size():
		var o := _lights[i]
		if i < near.size() and (near[i]["d"] as float) < 45.0:
			var f := near[i]["f"] as Dictionary
			o.visible = true; o.global_position = (f["pos"] as Vector3) + Vector3(0, 0.6, 0)
			var ph := f["phase"] as float
			o.light_energy = (data.get("fx_light_energy") as float) * (0.75 + 0.25 * sin(t * 11.0 + ph) * sin(t * 7.3 + ph * 2.0) + 0.1 * sin(t * 23.0 + ph))
		else: o.visible = false
	# ash drifts near the camera (not on Low), more in grey weather and at dusk
	var grey := 0.0
	var wx := atmo.get("weather") as Node
	if wx != null: grey = (wx.get("cur") as Dictionary)["grey"] as float
	var rain := (wx.get("cur") as Dictionary)["rain"] as float if wx != null else 0.0
	_ash.emitting = (qd.get("ash", 0) as int) > 0 and rain < 0.3
	if _ash.emitting: _ash.global_position = cp + Vector3(0, 3.0, 0)
	_debris.emitting = _ash.emitting
	if _debris.emitting:       # blown along the ground, faster in wind (atmo_wind: 1 calm .. 3 storm)
		var w := (wx.get("wind") as float) if wx != null else 1.0
		_debris.global_position = cp + Vector3(0, 0.4, 0)
		(_debris.process_material as ParticleProcessMaterial).gravity = Vector3(1.2 * w, -0.3, 0.4 * w)
