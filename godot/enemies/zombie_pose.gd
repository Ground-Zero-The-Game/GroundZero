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
# Hit springs: each is a rotation vector (axis * angle, radians) that a hit kicks and a spring then settles.
# Groups: head, trunk, arm_l, arm_r. `dip` lowers the hips (a stumble to the knee).
var _spr := {&"head": Vector3.ZERO, &"trunk": Vector3.ZERO, &"arm_l": Vector3.ZERO, &"arm_r": Vector3.ZERO}
var _vel := {&"head": Vector3.ZERO, &"trunk": Vector3.ZERO, &"arm_l": Vector3.ZERO, &"arm_r": Vector3.ZERO}
var dip: float = 0.0
var _dip_v: float = 0.0
const STIFF := {&"head": 90.0, &"trunk": 55.0, &"arm_l": 40.0, &"arm_r": 40.0}
const DAMP := {&"head": 9.0, &"trunk": 8.0, &"arm_l": 5.0, &"arm_r": 5.0}   # arms are loose: they swing back and forth
var _spine: PackedInt32Array = []
var _neck: int = -1
var _head: int = -1

# Hit kick: the part swings along `dir` (skeleton space, the way the bullet travels) by `angle` radians.
func kick(group: StringName, dir: Vector3, angle: float) -> void:
	var axis := Vector3.UP.cross(dir)
	if axis.length() < 0.01: axis = Vector3.RIGHT
	if not is_finite(angle) or axis.length() < 0.0001: return
	_vel[group] = ((_vel[group] as Vector3) + axis.normalized() * minf(angle, MAX_KICK) * 14.0).limit_length(MAX_KICK * 8.0)     # a speed that peaks near `angle`
func kick_dip(amount: float) -> void: _dip_v -= amount * 8.0

const MAX_KICK := 3.0                  # hard limit on any spring value (radians) and speed: a bad number must never reach a bone
func _settle(dt: float) -> void:
	var busy := absf(dip) > 0.0005 or absf(_dip_v) > 0.0005
	for g: StringName in _spr:
		if (_spr[g] as Vector3).length_squared() > 1e-8 or (_vel[g] as Vector3).length_squared() > 1e-8: busy = true
	if not busy: return
	var n := clampi(ceili(dt / 0.016), 1, 24)                              # small steps: a slow (far) zombie updates with a big dt and the spring must not blow up
	var h := minf(dt, 0.4) / float(n)
	for i in n:
		for g: StringName in _spr:
			var x := _spr[g] as Vector3; var v := _vel[g] as Vector3
			v += (-x * (STIFF[g] as float) - v * (DAMP[g] as float)) * h
			x += v * h
			_spr[g] = x.limit_length(MAX_KICK); _vel[g] = v.limit_length(MAX_KICK * 8.0)
		_dip_v += (-dip * 40.0 - _dip_v * 8.0) * h; dip += _dip_v * h
		dip = clampf(dip, -0.5, 0.5); _dip_v = clampf(_dip_v, -6.0, 6.0)

func _spin(sk: Skeleton3D, bone: int, v: Vector3) -> void:
	var l := v.length()
	if l > 0.002 and l < MAX_KICK * 2.0 and is_finite(l): _turn(sk, bone, Basis(v / l, l))     # never an unnormalised axis: that gives a zero basis and the mesh vanishes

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
	_settle(delta)
	var bend := Basis(Vector3.RIGHT, hunch / 3.0) * Basis(Vector3.BACK, (lean + lurch) / 3.0)   # the model faces +Z
	for b in _spine: _turn(sk, b, bend)
	_turn(sk, _neck, Basis(Vector3.RIGHT, -hunch * 0.5 - head_pitch))                          # looks ahead out of the hunch
	_turn(sk, _head, Basis(Vector3.UP, sin(_t * 0.6) * 0.18) * Basis(Vector3.BACK, head_roll + sin(_t * 0.9) * 0.06))
	var trunk := _spr[&"trunk"] as Vector3
	for b in _spine: _spin(sk, b, trunk / 3.0)
	_spin(sk, _head, _spr[&"head"] as Vector3)
	_spin(sk, sk.find_bone("Shoulder_L"), _spr[&"arm_l"] as Vector3)
	_spin(sk, sk.find_bone("Shoulder_R"), _spr[&"arm_r"] as Vector3)
	if absf(dip) > 0.002:
		var h := sk.find_bone("Hips"); var g := sk.get_bone_global_pose(h)
		g.origin.y -= dip; sk.set_bone_global_pose(h, g)
