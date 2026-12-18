extends SkeletonModifier3D
# Makes a human clip read as a zombie: bends the spine forward and to one side, lets the head hang and
# wander, and rocks the trunk with each step. Runs after the clip and the arm IK. Angles in radians,
# set per zombie from zombie_stats so no two stand alike.
var hunch: float = 0.4          # spine bent forward
var lean: float = 0.0           # spine bent sideways (one shoulder low)
var head_roll: float = 0.0      # head hanging to one side
var head_pitch: float = 0.0     # head up (+) or down (-) against the hunch
var lurch: float = 0.0          # extra sideways rock, driven by the walk cycle
var _t: float = 0.0
var _spine: PackedInt32Array = []
var _neck: int = -1
var _head: int = -1

func _turn(sk: Skeleton3D, bone: int, b: Basis) -> void:
	var g := sk.get_bone_global_pose(bone)
	g.basis = b * g.basis
	sk.set_bone_global_pose(bone, g)

func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null: return
	if _head < 0:
		for n: String in ["Spine_01", "Spine_02", "Spine_03"]: _spine.append(sk.find_bone(n))
		_neck = sk.find_bone("Neck"); _head = sk.find_bone("Head"); _t = randf() * 20.0
	_t += delta
	var bend := Basis(Vector3.RIGHT, hunch / 3.0) * Basis(Vector3.BACK, (lean + lurch) / 3.0)   # the model faces +Z
	for b in _spine: _turn(sk, b, bend)
	_turn(sk, _neck, Basis(Vector3.RIGHT, -hunch * 0.5 - head_pitch))                          # looks ahead out of the hunch
	_turn(sk, _head, Basis(Vector3.UP, sin(_t * 0.6) * 0.18) * Basis(Vector3.BACK, head_roll + sin(_t * 0.9) * 0.06))
