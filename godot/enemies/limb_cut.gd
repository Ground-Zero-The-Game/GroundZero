extends SkeletonModifier3D
# Removes limbs: every bone in `cut` is shrunk to a point at its joint after animation and IK,
# so everything below it disappears and the mesh closes into a stump.
var cut: PackedInt32Array = []

func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null: return
	for b in cut:
		sk.set_bone_global_pose(b, Transform3D(Basis().scaled(Vector3.ONE * 0.001), sk.get_bone_global_pose(b).origin))
