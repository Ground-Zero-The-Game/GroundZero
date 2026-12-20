extends Node
# Sky extras (thread GZ · Atmosphere): a sun disc that follows the clock, a moon and stars at night, on a big sphere that follows
# the camera. The Synty painted dome has a baked sun disc at a fixed spot, so around the default golden hour the dome stays as
# it is (the look the user likes) and this sphere stays dark; away from it the dome fades out and these take over.
# Data: atmosphere.tres sky_*: how long the dome stays, star strength.
const SHADER := preload("res://atmosphere/skyfx.gdshader")
var data: Resource
var atmo: Node
var _mat: ShaderMaterial
var _sphere: MeshInstance3D
var dome_weight: float = 1.0         # 1 = the painted dome at full (golden hour), 0 = gone; atmosphere.gd multiplies the dome with it

func setup(d: Resource, a: Node) -> void:
	data = d; atmo = a
	var m := SphereMesh.new(); m.radius = 1100.0; m.height = 2200.0; m.radial_segments = 32; m.rings = 16
	_mat = ShaderMaterial.new(); _mat.shader = SHADER; m.material = _mat
	_sphere = MeshInstance3D.new(); _sphere.mesh = m; _sphere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sphere.extra_cull_margin = 4000.0; _sphere.visible = false; add_child(_sphere)

func _process(_dt: float) -> void:
	var key := atmo.get("_key") as DirectionalLight3D
	var cam := get_viewport().get_camera_3d()
	if key == null or cam == null: return
	var hour := atmo.get("hour") as float; var def := (data.get("default_time") as float)
	var away := absf(hour - def); away = minf(away, 24.0 - away)
	dome_weight = 1.0 - smoothstep(float(data.get("dome_hold")), float(data.get("dome_hold")) + float(data.get("dome_fade")), away)
	var touched := atmo.get("touched") as bool
	if not touched and not _sphere.visible: return           # default golden hour: nothing to update
	var lamp := atmo.get("lamp_level") as float
	var grey := 0.0
	var wx := atmo.get("weather") as Node
	if wx != null: grey = (wx.get("cur") as Dictionary)["grey"] as float
	var to_sun := key.global_transform.basis.z.normalized()
	var day := clampf(key.light_energy / 0.6, 0.0, 1.0)
	var sun_amount := (1.0 - dome_weight) * day * (1.0 - 0.85 * grey) if touched else 0.0
	var night := clampf((lamp - 0.6) / 0.4, 0.0, 1.0) * (1.0 - day) if touched else 0.0
	_sphere.visible = touched and (sun_amount > 0.01 or night > 0.01 or dome_weight < 0.99)
	_sphere.global_position = cam.global_position
	_sphere.scale = Vector3.ONE * ((atmo.get("sky_radius") as float) * 0.95 / 1100.0)
	var fog := (atmo.get("_env") as Environment).fog_light_color if atmo.get("_env") != null else Color(0.6, 0.4, 0.4)
	_mat.set_shader_parameter("horizon_color", fog.lerp(key.light_color, 0.35))
	_mat.set_shader_parameter("horizon_amount", (1.0 - dome_weight) * 0.55 * (1.0 - 0.6 * grey) if touched else 0.0)
	_mat.set_shader_parameter("twinkle", 0.1 + 0.9 * (atmo.call("eff_motion") as float))
	_mat.set_shader_parameter("sun_dir", to_sun)
	_mat.set_shader_parameter("sun_color", key.light_color.lerp(Color(1.0, 0.75, 0.4), 0.4))
	_mat.set_shader_parameter("sun_amount", sun_amount)
	var moon := Vector3(-to_sun.x, 0.0, -to_sun.z).normalized() * 0.78 + Vector3(0, 0.62, 0)
	_mat.set_shader_parameter("moon_dir", moon.normalized())
	_mat.set_shader_parameter("moon_amount", night * (1.0 - grey))
	_mat.set_shader_parameter("star_amount", night * (1.0 - grey) * (data.get("star_amount") as float))
