extends RefCounted
# Recoil for one gun. Three parts, all driven by numbers in the weapon .tres:
#  - climb: the aim walks along the recoil pattern during a burst, then recovers when you stop;
#  - punch: a quick camera snap per shot that springs back;
#  - gun: the model kicks back, tips up and rolls, then settles on a spring.
# The holder adds `view()` to its camera and lets `absorb()` eat mouse movement that fights the climb.
const WeaponStats := preload("res://weapons/weapon_stats.gd")

const PEAK := 1.9                       # impulse factor so a spring peaks at about the number in the .tres

var stats: WeaponStats
var climb: Vector2 = Vector2.ZERO       # (pitch up, yaw left) radians the aim has walked this burst
var punch: Vector2 = Vector2.ZERO       # camera snap on top of the climb
var back: float = 0.0                   # metres the gun sits back
var tip: float = 0.0                    # radians the muzzle is tipped up
var roll: float = 0.0
var shots: int = 0                      # shots so far in this burst (index into the pattern)
var _punch_v: Vector2 = Vector2.ZERO
var _back_v: float = 0.0
var _tip_v: float = 0.0
var _roll_v: float = 0.0
var _since: float = 99.0                # seconds since the last shot

func _init(s: WeaponStats) -> void:
	stats = s

# One shot left the gun. `scale` < 1 when the holder is steady (aiming, crouched).
func shot(scale: float) -> void:
	var s := stats
	if _since > s.recoil_reset_time: shots = 0
	var step := Vector2(s.recoil_pitch, 0.0)
	var n := s.recoil_pattern.size()
	if n > 0:        # past the end, the pattern loops over its tail so long bursts keep swaying
		var i := shots if shots < n else n - s.recoil_loop + (shots - n) % s.recoil_loop
		step = s.recoil_pattern[clampi(i, 0, n - 1)] * (PI / 180.0)
	step += Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * s.recoil_jitter * (PI / 180.0)
	climb += step * scale
	if climb.x > s.recoil_max_climb * PI / 180.0: climb.x = s.recoil_max_climb * PI / 180.0
	shots += 1; _since = 0.0
	_punch_v += Vector2(s.recoil_punch, randf_range(-s.recoil_side, s.recoil_side)) * scale * s.recoil_punch_speed * PEAK
	_back_v += s.recoil_kick * s.recoil_gun_speed * PEAK
	_tip_v += s.recoil_tip * s.recoil_gun_speed * scale * PEAK
	_roll_v += randf_range(-1.0, 1.0) * s.recoil_roll * s.recoil_gun_speed * PEAK

# A small shove with no shot (racking the bolt): `amount` is a fraction of a shot's kick.
func jolt(amount: float) -> void:
	_back_v += stats.recoil_kick * stats.recoil_gun_speed * PEAK * amount
	_roll_v += stats.recoil_roll * stats.recoil_gun_speed * PEAK * amount

func update(dt: float) -> void:
	var s := stats
	_since += dt
	if _since > s.recoil_recover_delay:
		climb = climb.lerp(Vector2.ZERO, clampf(dt * s.recoil_recover_speed, 0.0, 1.0))
		if climb.length() < 0.0002: climb = Vector2.ZERO
	# damped springs, stepped in small slices so a slow frame cannot blow them up
	var left := minf(dt, 0.1)
	while left > 0.0:
		var h := minf(left, 1.0 / 240.0); left -= h
		_punch_v += (-punch * s.recoil_punch_speed * s.recoil_punch_speed - _punch_v * 2.0 * s.recoil_punch_damp * s.recoil_punch_speed) * h
		punch += _punch_v * h
		var w := s.recoil_gun_speed; var d := 2.0 * s.recoil_gun_damp * w
		_back_v += (-back * w * w - _back_v * d) * h; back += _back_v * h
		_tip_v += (-tip * w * w - _tip_v * d) * h; tip += _tip_v * h
		_roll_v += (-roll * w * w - _roll_v * d) * h; roll += _roll_v * h

# Camera rotation offset (pitch, yaw).
func view() -> Vector2:
	return climb + punch

# The holder moved the aim by `d` (pitch, yaw). Movement against the climb cancels it instead of moving
# the aim, so pulling down during a burst is not paid twice when the gun recovers. Returns what is left.
func absorb(d: Vector2) -> Vector2:
	for a in 2:
		var c := climb[a]
		if c != 0.0 and d[a] * c < 0.0:
			var eat := minf(absf(d[a]), absf(c))
			climb[a] = c - eat * signf(c); d[a] += eat * signf(c)
	return d
