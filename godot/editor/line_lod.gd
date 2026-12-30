extends Node3D
# Root of a built line (line_build.gd node()): hides its meshes when the camera is far (performance rules: tiering). Collision is untouched.
# A timer, not per-frame work. `centre`/`radius` are the line's footprint, set by the builder.
const FAR := 250.0
var centre := Vector3.ZERO
var radius := 0.0
func _ready() -> void:
	var t := Timer.new(); t.wait_time = 0.5; t.autostart = true; t.process_callback = Timer.TIMER_PROCESS_IDLE; add_child(t); t.timeout.connect(update_lod)
	update_lod()
func update_lod() -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null: return
	var p := cam.global_position
	var near := Vector2(p.x - centre.x, p.z - centre.z).length() - radius < FAR
	for c: Node in get_children():
		if c is GeometryInstance3D: (c as GeometryInstance3D).visible = near
