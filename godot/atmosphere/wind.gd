extends Node
# Wind sway: after the level has batched the city, the batches that draw trees, bushes and grass get a sway material (same look, moving
# vertices; atmo_wind drives the strength). The pack meshes have no names once batched, so a batch is recognised by where its instances stand:
# its first instance sits on a node whose name says it is a plant. Plants merged into a one-off static mesh stay still.
# Runs once (timer until the level is ready), then nothing per frame except the Calm value on change.
const SHADER := preload("res://atmosphere/foliage.gdshader")
const KINDS := [["SM_Env_Tree", 1.6, 6.0, 0.07], ["SM_Env_Bushes", 0.2, 1.6, 0.03], ["SM_Env_Grass", 0.0, 0.8, 0.04], ["SM_Env_Flowers", 0.0, 0.8, 0.03]]   # name, still height, span, amplitude
var atmo: Node
var swayed: int = 0                                 # batches given the sway material (tests)
var _mats: Dictionary = {}                          # source material + kind -> ShaderMaterial
var _motion: float = -1.0
var _tries: int = 0
var _timer: Timer

func setup(a: Node) -> void:
	atmo = a
	_timer = Timer.new(); _timer.wait_time = 1.0; _timer.autostart = true; add_child(_timer)
	_timer.timeout.connect(_tick)

func _tick() -> void:
	if swayed == 0 and _tries < 20:
		_tries += 1
		var lv := atmo.get_parent().get("level") as Node
		if lv != null and lv.get("city") != null and not (lv.get("batch_stats") as Dictionary).is_empty(): apply(lv); _tries = 20
	var m := atmo.call("eff_motion") as float
	m = clampf(m * 3.0, 0.0, 1.0)                        # the default Calm value (0.25) gives a gentle sway, Reduce motion nearly none
	if absf(m - _motion) > 0.005:
		_motion = m
		for mt: ShaderMaterial in _mats.values(): mt.set_shader_parameter("motion", m)

func apply(lv: Node) -> void:
	var spots := {}
	for kind: Array in KINDS:
		for n in (lv.get("city") as Node).find_children(str(kind[0]) + "*", "MeshInstance3D", true, false):
			var p := (n as MeshInstance3D).global_transform.origin
			spots[Vector3i((p * 20.0).round())] = kind
	for n in lv.find_children("*", "MultiMeshInstance3D", true, false):
		var inst := n as MultiMeshInstance3D
		var mm := inst.multimesh
		if mm == null or mm.mesh == null or mm.instance_count == 0 or inst.material_override != null or mm.mesh.get_surface_count() != 1: continue
		var key := Vector3i(((inst.global_transform * mm.get_instance_transform(0)).origin * 20.0).round())
		if not spots.has(key): continue
		var src := mm.mesh.surface_get_material(0) as StandardMaterial3D
		if src == null: continue
		inst.material_override = _sway(src, spots[key] as Array)
		inst.extra_cull_margin = 1.0
		swayed += 1

func _sway(s: StandardMaterial3D, kind: Array) -> ShaderMaterial:
	var key := "%d|%s" % [s.get_rid().get_id(), kind[0]]
	if _mats.has(key): return _mats[key]
	var m := ShaderMaterial.new(); m.shader = SHADER
	m.set_shader_parameter("albedo", s.albedo_color); m.set_shader_parameter("albedo_tex", s.albedo_texture)
	m.set_shader_parameter("use_scissor", s.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR)
	m.set_shader_parameter("scissor", s.alpha_scissor_threshold)
	m.set_shader_parameter("use_normal", s.normal_enabled and s.normal_texture != null)
	m.set_shader_parameter("normal_tex", s.normal_texture); m.set_shader_parameter("normal_depth", s.normal_scale)
	m.set_shader_parameter("use_emission", s.emission_enabled)
	m.set_shader_parameter("emission", s.emission * s.emission_energy_multiplier); m.set_shader_parameter("emission_tex", s.emission_texture)
	m.set_shader_parameter("emission_multiply", s.emission_operator == BaseMaterial3D.EMISSION_OP_MULTIPLY)
	m.set_shader_parameter("roughness", s.roughness); m.set_shader_parameter("specular", s.metallic_specular)
	m.set_shader_parameter("uv1_scale", s.uv1_scale); m.set_shader_parameter("uv1_offset", s.uv1_offset)
	m.set_shader_parameter("base_height", kind[1]); m.set_shader_parameter("span", kind[2]); m.set_shader_parameter("amplitude", kind[3])
	m.set_shader_parameter("motion", maxf(_motion, 0.0))
	_mats[key] = m
	return m
