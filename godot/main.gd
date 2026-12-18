extends Node3D
# Ground Zero Godot POC: step 1 = Apocalypse demo city + golden-hour light.
const CITY := "res://Assets/Synty/PolygonApocalypse/Scenes/Demo_City.tscn"

func _ready() -> void:
	var city: Node = load(CITY).instantiate()
	add_child(city)
	var cam := city.get_node_or_null("Main Camera")
	if cam: cam.queue_free()
	_tune_env(city.get_node("WorldEnvironment").environment)
	var v := Camera3D.new(); v.name = "ViewCam"; add_child(v); v.current = true
	v.fov = 55; v.position = Vector3(24.7, 12, 41.7); v.look_at(Vector3(0, 1, 0))

func _tune_env(e: Environment) -> void:
	e.fog_enabled = true
	e.fog_light_color = Color(1.0, 0.72, 0.45)
	e.fog_density = 0.002
	e.volumetric_fog_enabled = true
	e.volumetric_fog_density = 0.006
	e.volumetric_fog_albedo = Color(1.0, 0.78, 0.55)
	e.glow_enabled = true
	e.glow_intensity = 0.3
	e.glow_bloom = 0.1
