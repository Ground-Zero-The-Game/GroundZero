extends Node
# Water mist (A10 follow-up): a low drifting mist over every water plane (World's terrain cells name theirs "Water"), so lakes and rivers breathe.
# No scanning: it hooks node_added once, plus one pass over what already exists. Two thin sheets per water plane, one shared material (the RTS mist
# shader), range-limited to the fog end so nothing far is drawn. Off on Low. Tinted by the fog colour at the same pace as the RTS mist.
const SHADER := preload("res://atmosphere/rtsmist.gdshader")
var data: Resource
var atmo: Node
var _mat: ShaderMaterial
var _count: int = 0
var _drift: float = 0.0
var _last: float = -1.0

func setup(d: Resource, a: Node) -> void:
	data = d; atmo = a
	_mat = ShaderMaterial.new(); _mat.shader = SHADER
	get_tree().node_added.connect(_on_node)
	set_process(false)
	_scan.call_deferred()

func _scan() -> void:
	var lv := atmo.get_parent().get("level") as Node
	if lv == null: return
	for n in lv.find_children("Water", "MeshInstance3D", true, false): _on_node(n)

func _on_node(n: Node) -> void:
	if n.name != &"Water" or not (n is MeshInstance3D) or n.has_meta("wmist"): return
	if (data.get("water_mist_by_quality") as PackedFloat32Array)[clampi(atmo.get("_quality") as int, 0, 2)] <= 0.0: return
	n.set_meta("wmist", true)
	var pm := (n as MeshInstance3D).mesh as PlaneMesh
	var size := pm.size if pm != null else Vector2(128, 128)
	for h: float in [0.35, 1.1]:
		var q := MeshInstance3D.new(); var m := PlaneMesh.new(); m.size = size; q.mesh = m; q.material_override = _mat
		q.position = Vector3(0, h, 0); q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.visibility_range_end = 160.0; q.name = "WaterMist"
		n.add_child(q); _count += 1
	set_process(true)

func _process(dt: float) -> void:
	_drift += dt * 0.025 * (atmo.call("eff_motion") as float)
	_mat.set_shader_parameter("drift", _drift)
	var q := clampi(atmo.get("_quality") as int, 0, 2)
	var amount := snappedf((data.get("water_mist_by_quality") as PackedFloat32Array)[q], 0.01)
	if absf(amount - _last) > 0.005:
		_last = amount; _mat.set_shader_parameter("amount", amount)
		var env := atmo.get("_env") as Environment
		if env != null: _mat.set_shader_parameter("tint", env.fog_light_color.lerp(Color(0.85, 0.9, 1.0), 0.45))
