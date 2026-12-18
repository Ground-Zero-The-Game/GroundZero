extends CharacterBody3D
# Shared base for player / squad / zombie: model, hp, facing. Art is loaded by key (a data change later).
var main
var model: Node3D
var hp := 100.0
var dead := false
const FACE := PI   # Synty models face +Z; Godot forward is -Z. One place to change if a model is flipped.

func make_body(scene_path: String, layer: int, mask: int, radius := 0.4, height := 1.8) -> void:
	collision_layer = layer; collision_mask = mask
	var cs := CollisionShape3D.new(); var cap := CapsuleShape3D.new(); cap.radius = radius; cap.height = height
	cs.shape = cap; cs.position.y = height * 0.5; add_child(cs)
	model = Node3D.new(); add_child(model)
	var m: Node3D = load(scene_path).instantiate(); m.rotation.y = FACE; model.add_child(m)

func face(dir: Vector3, dt: float, rate := 10.0) -> void:
	if dir.length() < 0.01: return
	var target := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, target, clamp(dt * rate, 0, 1))

# --- procedural pose (the Synty characters ship without animation clips; placeholder until the UAL retarget) ---
var sk: Skeleton3D
var _right := Vector3.RIGHT

func init_pose(zombie: bool) -> void:
	sk = model.find_child("Skeleton3D", true, false)
	if sk == null: return
	var b := sk.global_basis.inverse()
	var down := (b * Vector3.DOWN).normalized()
	var fwd := (b * (global_basis * Vector3(0, 0, -1))).normalized()
	_right = (b * (global_basis * Vector3.RIGHT)).normalized()
	for side in ["L", "R"]:
		if zombie:
			_point(side, "Shoulder", "Elbow", (fwd + down * 0.15).normalized())
			_point(side, "Elbow", "Hand", (fwd + down * 0.1).normalized())
		else:
			_point(side, "Shoulder", "Elbow", (down * 0.9 + fwd * 0.45).normalized())
			_point(side, "Elbow", "Hand", (fwd * 0.9 - down * 0.1).normalized())

func _point(side: String, bone_n: String, child_n: String, dir: Vector3) -> void:
	var bi := sk.find_bone(bone_n + "_" + side); var ci := sk.find_bone(child_n + "_" + side)
	if bi < 0 or ci < 0: return
	var g := sk.get_bone_global_pose(bi); var cg := sk.get_bone_global_pose(ci)
	var v := (cg.origin - g.origin).normalized()
	var axis := v.cross(dir)
	if axis.length() < 0.001: return
	var pg := sk.get_bone_global_pose(sk.get_bone_parent(bi)).basis
	var desired := Basis(axis.normalized(), v.angle_to(dir)) * g.basis
	sk.set_bone_pose_rotation(bi, (pg.orthonormalized().inverse() * desired.orthonormalized()).get_rotation_quaternion())

func walk_cycle(ph: float, amp: float) -> void:
	if sk == null: return
	for k in 2:
		var side := "L" if k == 0 else "R"
		var i := sk.find_bone("UpperLeg_" + side)
		if i < 0: continue
		var axis := (sk.get_bone_global_rest(i).basis.orthonormalized().inverse() * _right).normalized()
		sk.set_bone_pose_rotation(i, sk.get_bone_rest(i).basis.get_rotation_quaternion() * Quaternion(axis, sin(ph) * amp * (1.0 if k == 0 else -1.0)))
