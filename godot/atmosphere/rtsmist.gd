extends Node
# RTS ground mist (A10 follow-up): a flat noise sheet low over the city, only while the camera is high (the RTS view), tinted by the fog colour,
# denser in rain/fog and at dawn/night, drifting at the Calm setting's pace. Off on Low. One quad, one material, nothing per frame when hidden.
const SHADER := preload("res://atmosphere/rtsmist.gdshader")
var data: Resource
var atmo: Node
var _sheet: MeshInstance3D
var _mat: ShaderMaterial
var _drift: float = 0.0
var _last_amount: float = -1.0

func setup(d: Resource, a: Node) -> void:
	data = d; atmo = a
	var q := QuadMesh.new(); q.size = Vector2(900, 900); q.orientation = PlaneMesh.FACE_Y
	_mat = ShaderMaterial.new(); _mat.shader = SHADER
	_sheet = MeshInstance3D.new(); _sheet.mesh = q; _sheet.material_override = _mat; _sheet.visible = false
	_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _sheet.extra_cull_margin = 500.0; add_child(_sheet)

func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var q := clampi(atmo.get("_quality") as int, 0, 2)
	var base := (data.get("rts_mist_by_quality") as PackedFloat32Array)[q]
	if cam == null or base <= 0.0 or cam.global_position.y < (data.get("rts_mist_min_height") as float):
		if _sheet.visible: _sheet.visible = false
		return
	_sheet.visible = true
	_sheet.global_position = Vector3(cam.global_position.x, data.get("rts_mist_y") as float, cam.global_position.z)
	_drift += dt * 0.02 * (atmo.call("eff_motion") as float)
	var wx := atmo.get("weather") as Node
	var m := 1.0
	if wx != null: m = ((wx.get("cur") as Dictionary).get("mist", 1.0) as float)
	var amount := snappedf(base * clampf(m, 0.5, 2.0), 0.01)
	if absf(amount - _last_amount) > 0.005:
		_last_amount = amount; _mat.set_shader_parameter("amount", amount)
		var env := atmo.get("_env") as Environment
		if env != null: _mat.set_shader_parameter("tint", env.fog_light_color.lerp(Color(0.8, 0.85, 0.95), 0.4))
	_mat.set_shader_parameter("drift", _drift)
