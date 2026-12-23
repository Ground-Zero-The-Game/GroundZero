extends SkeletonModifier3D
# Runs after the animation each frame: leans the spine with the aim, puts both hands on their
# targets (two-bone IK), curls the fingers and can hide the head for first person.
# Skeleton space for the Synty rig: forward +Z, up +Y, the character's left +X.
var right_target: Node3D
var left_target: Node3D
var follow_hand: float = 0.0           # 0..1: carry the gun with the clip's own right hand (walk/run clips are authored holding a rifle)
var anim_chest: Basis = Basis()         # chest (Spine_03) pose from the animation alone, before this modifier leans the spine; skeleton space
var spine_pitch: float = 0.0
var prone: float = 0.0                # 0..1: lying on the belly (the hips tip forward to horizontal and drop to the ground, the neck lifts the head; RTS ghosts set it too)
const PROBE_ANGLE := 1.5708
const PRONE_DROP := 0.8
const LEAN_COUNTER_YAW := 0.6
const LEAN_COUNTER_YAW_R := 1.1       # a right peek starts from the rifle side of the bladed stance and needs more correcting
const LEAN_SIDE := 1.0                # sign of the sideways shift in skeleton space (+x = the character's left here)
var lean: float = 0.0                 # radians, + = lean / peek to the LEFT: the spine rolls round the forward axis (corner peek; RTS ghosts set it too)
var spine_yaw: float = 0.0        # bladed stance: negative turns the left shoulder forward
var hands_weight: float = 1.0           # 1 = the IK pulls both hands onto the gun; 0 = the playing clip's own arm pose wins (clips flagged in clip_table.gd KEEP_HANDS)
var left_free: float = 0.0              # 0..1: the left arm keeps the clip's own pose instead of reaching for the support point (one-handed melee swings)
var recoil_clip: Animation = null      # an authored Rifle_Recoil clip, added on top of the pose (additive: its change from its first frame)
var recoil_t: float = -1.0             # seconds into the recoil clip, < 0 = not playing
var hide_head: bool = false
var anim_elbow: bool = true             # elbow bends the way the clip's elbow does (off in first person: a steady elbow-down pose)
var hand_scale: float = 1.0           # first person: a smaller hand (the nearest thing to the camera looked huge)
var thumb_curl: float = 0.0           # how far the thumb wraps over the grip (0 = as the clip has it); the player sets it per weapon
var finger_curl: float = 0.9          # right hand (pistol grip)
var support_curl: float = 0.5
var support_curl_boost: float = 0.0   # extra support-hand curl (first person, aiming: fingers wrap tight under the handguard)         # left hand (wraps a thick handguard, so it stays more open)
var _last_twist := {}
var _perp_last := {}
var _rel_rest := {}       # side -> Basis: hand relative to forearm in the T-pose
var _ref_hand := {}       # side -> Basis: maps a "fingers -Z, palm -Y" frame onto the hand bone

var _ids := {}        # bone name -> index, looked up once (no string building or find_bone every frame)
var _side := {}       # side -> {s, e, h, fingers: [bone indices]}
func _id(sk: Skeleton3D, n: String) -> int:
	if not _ids.has(n): _ids[n] = sk.find_bone(n)
	return _ids[n]

func _ready() -> void:
	var sk := get_skeleton()
	if sk == null: return
	for side: String in ["L", "R"]:
		var fing: Array = []
		for base: String in ["IndexFinger", "Finger"]:
			for j in [1, 2, 3]:
				var fi := sk.find_bone("%s_0%d_%s" % [base, j, side])
				if fi >= 0: fing.append(fi)
		var thumb: Array = []
		for j in [1, 2, 3]:
			var ti := sk.find_bone("Thumb_0%d_%s" % [j, side])
			if ti >= 0: thumb.append(ti)
		_side[side] = {"thumb": thumb, "s": sk.find_bone("Shoulder_" + side), "e": sk.find_bone("Elbow_" + side), "h": sk.find_bone("Hand_" + side), "fingers": fing}
	for side: String in ["L", "R"]:
		var h := sk.find_bone("Hand_" + side)
		var fingers := Vector3.RIGHT if side == "L" else Vector3.LEFT
		var frame := _frame(fingers, Vector3.DOWN)
		_ref_hand[side] = frame.inverse() * sk.get_bone_global_rest(h).basis.orthonormalized()
		var e := sk.find_bone("Elbow_" + side)
		_rel_rest[side] = sk.get_bone_global_rest(e).basis.orthonormalized().inverse() * sk.get_bone_global_rest(h).basis.orthonormalized()

static func _frame(fingers: Vector3, palm: Vector3) -> Basis:
	var z := -fingers.normalized(); var y := -palm.normalized()
	return Basis(y.cross(z).normalized(), y, z)

func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null: return
	anim_chest = sk.get_bone_global_pose(_id(sk, "Spine_03")).basis.orthonormalized()
	if follow_hand > 0.001 and right_target != null and right_target.get_parent() is Node3D:
		# slide the gun so its grip sits on the animated right hand (rotation untouched: aim and carry pitch stay as set);
		# the IK then has almost nothing to do, so the elbows keep the clip's own motion instead of swinging
		var anim_hand: Vector3 = sk.global_transform * sk.get_bone_global_pose((_side["R"] as Dictionary).h as int).origin
		(right_target.get_parent() as Node3D).global_position += (anim_hand - right_target.global_position) * clampf(follow_hand, 0.0, 1.0)
	if prone > 0.001:      # procedural prone (no human prone clips in the packs): everything hangs off the hips, so tipping them forward lays the body flat
		var hi := _id(sk, "Hips")
		var hg := sk.get_bone_global_pose(hi)
		hg.basis = Basis(Vector3.LEFT, -prone * PROBE_ANGLE) * hg.basis
		hg.origin.y -= prone * PRONE_DROP
		sk.set_bone_global_pose(hi, hg)
		for lb: String in ["UpperLeg_L", "UpperLeg_R", "LowerLeg_L", "LowerLeg_R", "Ankle_L", "Ankle_R"]:      # straight legs (the idle's bent knee left a boot floating apart from the shin when lying)
			var lbi := _id(sk, lb)
			sk.set_bone_pose_rotation(lbi, sk.get_bone_pose_rotation(lbi).slerp(sk.get_bone_rest(lbi).basis.get_rotation_quaternion(), clampf(prone, 0.0, 1.0)))
		var nk := _id(sk, "Neck")
		var nkg := sk.get_bone_global_pose(nk)
		nkg.basis = Basis(Vector3.LEFT, prone * PROBE_ANGLE * 0.8) * nkg.basis      # the head comes back up to look forward
		sk.set_bone_global_pose(nk, nkg)
	if absf(spine_pitch) > 0.001:
		for b: String in ["Spine_02", "Spine_03"]:
			var i := _id(sk, b)
			var g := sk.get_bone_global_pose(i)
			g.basis = Basis(Vector3.LEFT, spine_pitch * 0.35) * g.basis
			sk.set_bone_global_pose(i, g)
	if absf(lean) > 0.001:      # peek: the upper body shifts out sideways (the head and shoulders clear the corner) and rolls toward that side
		var first := true
		for b: String in ["Spine_01", "Spine_02", "Spine_03"]:
			var li := _id(sk, b)
			var lg := sk.get_bone_global_pose(li)
			lg.basis = Basis(Vector3.BACK, -lean * 0.7 / 3.0) * lg.basis
			if first: lg.origin += Vector3(LEAN_SIDE * lean * 0.5, 0.0, 0.0); first = false      # 0.5 rad of lean = 0.25 m out
			sk.set_bone_global_pose(li, lg)
		var cw := clampf(absf(lean) / 0.36, 0.0, 1.0) * (LEAN_COUNTER_YAW if lean > 0.0 else LEAN_COUNTER_YAW_R)      # the aim clips are bladed (torso yawed to the right): square the torso up so a left and a right peek mirror
		for b: String in ["Spine_01", "Spine_02", "Spine_03"]:
			var yi := _id(sk, b)
			var yg := sk.get_bone_global_pose(yi)
			yg.basis = Basis(Vector3.UP, cw / 3.0) * yg.basis
			sk.set_bone_global_pose(yi, yg)
		var yn := _id(sk, "Neck")
		var yng := sk.get_bone_global_pose(yn)
		yng.basis = Basis(Vector3.UP, -cw * 0.7) * yng.basis
		sk.set_bone_global_pose(yn, yng)
	if absf(spine_yaw) > 0.001:
		for b: String in ["Spine_01", "Spine_02", "Spine_03"]:
			var i := _id(sk, b)
			var g := sk.get_bone_global_pose(i)
			g.basis = Basis(Vector3.UP, spine_yaw / 3.0) * g.basis
			sk.set_bone_global_pose(i, g)
		var n := _id(sk, "Neck")          # keep the head looking where the body faces
		var ng := sk.get_bone_global_pose(n)
		ng.basis = Basis(Vector3.UP, -spine_yaw) * ng.basis
		sk.set_bone_global_pose(n, ng)
	var arm_bones: Array = _arm_bones(sk)
	var need_clip := hands_weight < 0.999 or left_free > 0.001
	if need_clip:
		_clip_rot.resize(arm_bones.size())
		for k in arm_bones.size(): _clip_rot[k] = sk.get_bone_pose_rotation(arm_bones[k] as int)
	if right_target != null: _solve(sk, "R", right_target)
	if left_target != null: _solve(sk, "L", left_target)
	if need_clip:      # blend from the clip's own arm pose (weight 0) to the IK pose (weight 1), bone by bone
		var hw := clampf(hands_weight, 0.0, 1.0)
		var lw := hw * (1.0 - clampf(left_free, 0.0, 1.0))      # the left arm can be freed on its own
		for k in arm_bones.size():
			var bi: int = arm_bones[k]
			sk.set_bone_pose_rotation(bi, (_clip_rot[k] as Quaternion).slerp(sk.get_bone_pose_rotation(bi), lw if (_arm_left[k] as bool) else hw))
	if recoil_clip != null and recoil_t >= 0.0:
		recoil_t += _delta
		if recoil_t > recoil_clip.length: recoil_t = -1.0
		else: _apply_recoil(sk)
	if hide_head:      # first person: shrink the head to a point tucked inside the chest, so nothing of it shows
		var hd := _id(sk, "Head")
		var chest := sk.get_bone_global_pose(_id(sk, "Spine_02")).origin
		sk.set_bone_global_pose(hd, Transform3D(Basis().scaled(Vector3.ONE * 0.001), chest))

var _arm_cache: Array = []
var _arm_left: Array = []       # parallel to the arm bones: true for the left arm
var _clip_rot: Array = []      # reused every frame, no allocation
func _arm_bones(sk: Skeleton3D) -> Array:      # every bone below the shoulders (arms, hands, fingers)
	if not _arm_cache.is_empty(): return _arm_cache
	for i in sk.get_bone_count():
		var b := sk.get_bone_parent(i)
		while b >= 0:
			var n := sk.get_bone_name(b)
			if n == "Shoulder_L" or n == "Shoulder_R": break
			b = sk.get_bone_parent(b)
		if b >= 0 or sk.get_bone_name(i).begins_with("Shoulder_"):
			_arm_cache.append(i)
			_arm_left.append(sk.get_bone_name(b if b >= 0 else i) == "Shoulder_L")
	return _arm_cache

# Additive recoil: for each rotation track of the clip, add its change since the first frame on top of the current pose.
func _apply_recoil(sk: Skeleton3D) -> void:
	for t in recoil_clip.get_track_count():
		if recoil_clip.track_get_type(t) != Animation.TYPE_ROTATION_3D: continue
		var i := _id(sk, String(recoil_clip.track_get_path(t).get_concatenated_subnames()))
		if i < 0 or recoil_clip.track_get_key_count(t) == 0: continue
		var q0: Quaternion = recoil_clip.track_get_key_value(t, 0)
		var qt: Quaternion = recoil_clip.rotation_track_interpolate(t, recoil_t)
		sk.set_bone_pose_rotation(i, sk.get_bone_pose_rotation(i) * (q0.inverse() * qt))

func _solve(sk: Skeleton3D, side: String, target: Node3D) -> void:
	var sd: Dictionary = _side[side]; var s: int = sd.s; var e: int = sd.e; var h: int = sd.h
	var t := sk.global_transform.affine_inverse() * target.global_transform
	var sp := sk.get_bone_global_pose(s).origin
	var ep := sk.get_bone_global_pose(e).origin
	var hp := sk.get_bone_global_pose(h).origin
	var a := sp.distance_to(ep); var b := ep.distance_to(hp)
	var to := t.origin - sp
	var d: float = clampf(to.length(), 0.05, a + b - 0.004)
	var dir := to.normalized()
	var outward := Vector3.RIGHT if side == "L" else Vector3.LEFT
	# Elbow hint: where the animation put the elbow (the clips are authored holding a rifle). The old fixed hint
	# ("down") became parallel to the arm when the gun was held low, and the elbow flipped 20 cm in one frame.
	var pole := outward * 0.55 + Vector3.DOWN + Vector3.BACK * -0.25         # fallback: elbows down, a little out and back
	var anim_off := (ep - sp) - dir * (ep - sp).dot(dir)
	if anim_elbow and anim_off.length() > 0.03: pole = anim_off.normalized() * 1.0 + pole.normalized() * 0.25
	var perp := (pole - dir * pole.dot(dir)).normalized()
	if _perp_last.has(side):          # never swing more than a fraction of the way to a new hint in one frame
		var last: Vector3 = _perp_last[side]
		last = (last - dir * last.dot(dir)).normalized()
		perp = last.slerp(perp, 0.35).normalized()
	_perp_last[side] = perp
	var cos_a: float = clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)
	var new_e := sp + dir * (a * cos_a) + perp * (a * sqrt(1.0 - cos_a * cos_a))
	var new_h := sp + dir * d
	_aim_bone(sk, s, (ep - sp).normalized(), (new_e - sp).normalized())
	var e_now := sk.get_bone_global_pose(e).origin
	var h_now := sk.get_bone_global_pose(h).origin
	_aim_bone(sk, e, (h_now - e_now).normalized(), (new_h - e_now).normalized())
	var hand_basis := t.basis.orthonormalized() * (_ref_hand[side] as Basis)
	# Share the wrist twist with the forearm; otherwise the sleeve pinches flat at the wrist.
	var fg := sk.get_bone_global_pose(e)
	var axis := (sk.get_bone_global_pose(h).origin - fg.origin).normalized()
	var fb := fg.basis.orthonormalized()
	var delta := (fb.inverse() * hand_basis * (_rel_rest[side] as Basis).inverse()).get_rotation_quaternion()
	var al := (fb.inverse() * axis).normalized()
	var twist := 2.0 * atan2(Vector3(delta.x, delta.y, delta.z).dot(al), delta.w)
	twist = wrapf(twist, -PI, PI)
	# a half-turn can be read as +180 or -180 degrees; stay on the side used last frame so the arm never flips
	var last: float = _last_twist.get(side, twist)
	if twist - last > PI: twist -= TAU
	elif last - twist > PI: twist += TAU
	_last_twist[side] = twist
	fg.basis = Basis(axis, twist * 0.65) * fg.basis
	sk.set_bone_global_pose(e, fg)
	var hg := sk.get_bone_global_pose(h)
	hg.basis = hand_basis * Basis.from_scale(Vector3.ONE * hand_scale) if hand_scale != 1.0 else hand_basis
	sk.set_bone_global_pose(h, hg)
	var curl := finger_curl if side == "R" else minf(1.0, support_curl + support_curl_boost)
	if curl > 0.0: _curl(sk, side, hg.basis, curl)
	if thumb_curl > 0.0 and side == "R": _curl_thumb(sk, side, hg.basis, thumb_curl)

func _aim_bone(sk: Skeleton3D, bone: int, from: Vector3, to: Vector3) -> void:
	if from.distance_to(to) < 0.0001: return
	var g := sk.get_bone_global_pose(bone)
	g.basis = Basis(Quaternion(from, to)) * g.basis
	sk.set_bone_global_pose(bone, g)

func _curl_thumb(sk: Skeleton3D, side: String, hand: Basis, amount: float) -> void:
	var frame := hand * (_ref_hand[side] as Basis).inverse()
	var axis := (frame * Vector3(0, 0, -1)).cross(frame * Vector3(0, -1, 0)).normalized()
	for i: int in ((_side[side] as Dictionary).thumb as Array):
		var g := sk.get_bone_global_pose(i)
		g.basis = Basis(axis, amount) * g.basis
		sk.set_bone_global_pose(i, g)

func _curl(sk: Skeleton3D, side: String, hand: Basis, amount: float) -> void:
	# fingers start along -Z of the hand frame and close toward the palm (-Y): axis = fingers x palm
	var frame := hand * (_ref_hand[side] as Basis).inverse()
	var axis := (frame * Vector3(0, 0, -1)).cross(frame * Vector3(0, -1, 0)).normalized()
	for i: int in ((_side[side] as Dictionary).fingers as Array):
		var g := sk.get_bone_global_pose(i)
		g.basis = Basis(axis, amount * 0.85) * g.basis
		sk.set_bone_global_pose(i, g)
