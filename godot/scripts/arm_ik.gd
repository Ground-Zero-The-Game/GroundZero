extends SkeletonModifier3D
# Runs after the animation each frame: leans the spine with the aim, puts both hands on their
# targets (two-bone IK), curls the fingers and can hide the head for first person.
# Skeleton space for the Synty rig: forward +Z, up +Y, the character's left +X.
var right_target: Node3D
var left_target: Node3D
var spine_pitch: float = 0.0
var spine_yaw: float = 0.0        # bladed stance: negative turns the left shoulder forward
var hide_head: bool = false
var finger_curl: float = 0.9
var _ref_hand := {}       # side -> Basis: maps a "fingers -Z, palm -Y" frame onto the hand bone

func _ready() -> void:
	var sk := get_skeleton()
	if sk == null: return
	for side: String in ["L", "R"]:
		var h := sk.find_bone("Hand_" + side)
		var fingers := Vector3.RIGHT if side == "L" else Vector3.LEFT
		var frame := _frame(fingers, Vector3.DOWN)
		_ref_hand[side] = frame.inverse() * sk.get_bone_global_rest(h).basis.orthonormalized()

static func _frame(fingers: Vector3, palm: Vector3) -> Basis:
	var z := -fingers.normalized(); var y := -palm.normalized()
	return Basis(y.cross(z).normalized(), y, z)

func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null: return
	if absf(spine_pitch) > 0.001:
		for b: String in ["Spine_02", "Spine_03"]:
			var i := sk.find_bone(b)
			var g := sk.get_bone_global_pose(i)
			g.basis = Basis(Vector3.LEFT, spine_pitch * 0.35) * g.basis
			sk.set_bone_global_pose(i, g)
	if absf(spine_yaw) > 0.001:
		for b: String in ["Spine_01", "Spine_02", "Spine_03"]:
			var i := sk.find_bone(b)
			var g := sk.get_bone_global_pose(i)
			g.basis = Basis(Vector3.UP, spine_yaw / 3.0) * g.basis
			sk.set_bone_global_pose(i, g)
		var n := sk.find_bone("Neck")          # keep the head looking where the body faces
		var ng := sk.get_bone_global_pose(n)
		ng.basis = Basis(Vector3.UP, -spine_yaw) * ng.basis
		sk.set_bone_global_pose(n, ng)
	if right_target != null: _solve(sk, "R", right_target)
	if left_target != null: _solve(sk, "L", left_target)
	if hide_head:      # first person: shrink the head to a point tucked inside the chest, so nothing of it shows
		var hd := sk.find_bone("Head")
		var chest := sk.get_bone_global_pose(sk.find_bone("Spine_02")).origin
		sk.set_bone_global_pose(hd, Transform3D(Basis().scaled(Vector3.ONE * 0.001), chest))

func _solve(sk: Skeleton3D, side: String, target: Node3D) -> void:
	var s := sk.find_bone("Shoulder_" + side); var e := sk.find_bone("Elbow_" + side); var h := sk.find_bone("Hand_" + side)
	var t := sk.global_transform.affine_inverse() * target.global_transform
	var sp := sk.get_bone_global_pose(s).origin
	var ep := sk.get_bone_global_pose(e).origin
	var hp := sk.get_bone_global_pose(h).origin
	var a := sp.distance_to(ep); var b := ep.distance_to(hp)
	var to := t.origin - sp
	var d: float = clampf(to.length(), 0.05, a + b - 0.004)
	var dir := to.normalized()
	var outward := Vector3.RIGHT if side == "L" else Vector3.LEFT
	var pole := outward * 0.55 + Vector3.DOWN + Vector3.BACK * -0.25   # elbows down, a little out and back
	var perp := (pole - dir * pole.dot(dir)).normalized()
	var cos_a: float = clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)
	var new_e := sp + dir * (a * cos_a) + perp * (a * sqrt(1.0 - cos_a * cos_a))
	var new_h := sp + dir * d
	_aim_bone(sk, s, (ep - sp).normalized(), (new_e - sp).normalized())
	var e_now := sk.get_bone_global_pose(e).origin
	var h_now := sk.get_bone_global_pose(h).origin
	_aim_bone(sk, e, (h_now - e_now).normalized(), (new_h - e_now).normalized())
	var hg := sk.get_bone_global_pose(h)
	hg.basis = t.basis.orthonormalized() * (_ref_hand[side] as Basis)
	sk.set_bone_global_pose(h, hg)
	if finger_curl > 0.0: _curl(sk, side, hg.basis)

func _aim_bone(sk: Skeleton3D, bone: int, from: Vector3, to: Vector3) -> void:
	if from.distance_to(to) < 0.0001: return
	var g := sk.get_bone_global_pose(bone)
	g.basis = Basis(Quaternion(from, to)) * g.basis
	sk.set_bone_global_pose(bone, g)

func _curl(sk: Skeleton3D, side: String, hand: Basis) -> void:
	# fingers start along -Z of the hand frame and close toward the palm (-Y): axis = fingers x palm
	var frame := hand * (_ref_hand[side] as Basis).inverse()
	var axis := (frame * Vector3(0, 0, -1)).cross(frame * Vector3(0, -1, 0)).normalized()
	for base: String in ["IndexFinger", "Finger"]:
		for j in [1, 2, 3]:
			var i := sk.find_bone("%s_0%d_%s" % [base, j, side])
			if i < 0: continue
			var g := sk.get_bone_global_pose(i)
			g.basis = Basis(axis, finger_curl * 0.85) * g.basis
			sk.set_bone_global_pose(i, g)
