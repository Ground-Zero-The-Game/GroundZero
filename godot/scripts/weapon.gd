extends Node3D
# A held gun: model by art key, hand targets, muzzle, firing, ammo and the reload motion.
# Space: forward -Z, up +Y. The owner parents it to its aim pivot and sets `hold`.
const Art := preload("res://scripts/art.gd")
const WeaponStats := preload("res://data/weapon_stats.gd")

signal fired(from: Vector3, to: Vector3, hit: Dictionary)

var stats: WeaponStats
var ammo: int = 0
var hold: Vector3 = Vector3.ZERO        # where the owner wants the gun (relative to the aim pivot)
var grip: Marker3D
var support: Marker3D
var muzzle: Marker3D
var flash: OmniLight3D
var _cool: float = 0.0
var _kick: float = 0.0
var _reload: float = 0.0                # seconds left of the reload, 0 = not reloading

func setup(s: WeaponStats) -> void:
	stats = s; ammo = s.mag_size
	var vis := Art.visual(s.art_key); vis.rotation.y = PI; add_child(vis)
	grip = _marker(s.grip, Basis(Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)))   # palm left, fingers forward
	var fingers := Vector3(0.85, 0.0, -0.5).normalized()
	var y := Vector3.DOWN; var z := -fingers
	support = _marker(s.support, Basis(y.cross(z).normalized(), y, z))                       # palm up, fingers across
	muzzle = _marker(s.muzzle, Basis())
	flash = OmniLight3D.new(); flash.light_color = Color(1.0, 0.8, 0.4); flash.omni_range = 8.0; flash.light_energy = 0.0
	muzzle.add_child(flash)

func _marker(p: Vector3, b: Basis) -> Marker3D:
	var m := Marker3D.new(); m.transform = Transform3D(b, p); add_child(m)
	return m

func is_reloading() -> bool: return _reload > 0.0

func reload() -> void:
	if _reload <= 0.0 and ammo < stats.mag_size: _reload = stats.reload_time

func can_fire() -> bool: return _cool <= 0.0 and _reload <= 0.0 and ammo > 0

# Hitscan from the camera (origin, dir); the tracer starts at the muzzle. Returns true if a shot left.
func try_fire(origin: Vector3, dir: Vector3, exclude: Array[RID], mask: int) -> bool:
	if not can_fire():
		if ammo <= 0: reload()
		return false
	_cool = stats.fire_interval; ammo -= 1; _kick = stats.recoil_kick; flash.light_energy = 6.0
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * stats.max_range, mask, exclude)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var end: Vector3 = hit.position if not hit.is_empty() else origin + dir * stats.max_range
	fired.emit(muzzle.global_position, end, hit)
	return true

func _process(dt: float) -> void:
	_cool -= dt
	_kick = lerpf(_kick, 0.0, clampf(dt * 18.0, 0.0, 1.0))
	flash.light_energy = maxf(0.0, flash.light_energy - dt * 80.0)
	var p := hold + Vector3(0, 0, _kick)
	var rot := Vector3(_kick * 1.2, 0, 0)
	support.position = stats.support
	if _reload > 0.0:
		_reload -= dt
		var k := 1.0 - _reload / stats.reload_time            # 0..1 through the reload
		var dip := sin(clampf(k, 0.0, 1.0) * PI)               # gun tilts down and rolls, then returns
		rot += Vector3(-0.35 * dip, 0.0, 0.5 * dip); p += Vector3(0, -0.06 * dip, 0)
		var grab := sin(clampf((k - 0.15) / 0.7, 0.0, 1.0) * PI)     # left hand: to the magazine, pull down, back
		var pull := sin(clampf((k - 0.3) / 0.4, 0.0, 1.0) * PI)
		support.position = stats.support.lerp(stats.magazine + Vector3(0, -0.12 * pull, 0), clampf(grab * 1.6, 0.0, 1.0))
		if _reload <= 0.0: ammo = stats.mag_size
	position = position.lerp(p, clampf(dt * 16.0, 0.0, 1.0))
	rotation = rotation.lerp(rot, clampf(dt * 16.0, 0.0, 1.0))
