extends Node3D
# A held gun: model by art key, hand targets, muzzle, firing, ammo and the reload motion.
# Space: forward -Z, up +Y. The owner parents it to its aim pivot and sets `hold`.
const Art := preload("res://core/art.gd")
const WeaponStats := preload("res://weapons/weapon_stats.gd")
const Recoil := preload("res://weapons/recoil.gd")
const Attachment := preload("res://weapons/attachment.gd")

signal fired(from: Vector3, to: Vector3, hit: Dictionary)

var stats: WeaponStats
var ammo: int = 0
var hold: Vector3 = Vector3.ZERO        # where the owner wants the gun (relative to the aim pivot)
var hold_rot: Vector3 = Vector3.ZERO    # carry rotation the owner wants (for example the sprint carry)
var floor_y: float = 0.0                # ground height under the holder, for falling casings
var grip: Marker3D
var support: Marker3D
var muzzle: Marker3D
var flash: OmniLight3D
var _cool: float = 0.0
var recoil: Recoil
var aimed: bool = false                 # set by the holder: steadier, so less recoil
var braced: bool = false
var _base: Vector3 = Vector3.ZERO       # smoothed hold position, before recoil
var _rbase: Vector3 = Vector3.ZERO      # smoothed rotation from the reload motion
var _heat: float = 0.0                  # barrel heat in shots; drives the lingering smoke
var _since_shot: float = 99.0
var _wisp: float = 0.0
var _reload_k: float = 0.0              # how far the reload was last frame (0..1), to fire its sounds once
var _dry_wait: float = 0.0              # after a dry click: time until the reload starts
var dry_fires: int = 0
var _reload: float = 0.0                # seconds left of the reload, 0 = not reloading
var suppressed: bool = false           # a fitted attachment is quietening the gun
var attachments := {}                   # slot -> Attachment
var _att_nodes := {}                    # slot -> its model
var positional_sound: bool = false      # true for anyone who is not the player (sound comes from the gun)
var _fx: Node

func setup(s: WeaponStats) -> void:
	stats = s; ammo = s.mag_size; recoil = Recoil.new(s)
	var vis := Art.visual(s.art_key); vis.rotation.y = PI; add_child(vis)
	grip = _marker(s.grip, Basis(Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)))   # palm left, fingers forward
	var fingers := Vector3(0.85, 0.0, -0.5).normalized()
	var y := Vector3.DOWN; var z := -fingers
	support = _marker(s.support, Basis(y.cross(z).normalized(), y, z))                       # palm up, fingers across
	muzzle = _marker(s.muzzle, Basis())
	flash = OmniLight3D.new(); flash.light_color = Color(1.0, 0.8, 0.4); flash.omni_range = s.flash_range; flash.light_energy = 0.0
	muzzle.add_child(flash)
	if s.suppressed: set_suppressed(true)

# Fits an attachment (replacing whatever is in its slot). Its model comes from its art key.
func attach(a: Attachment) -> void:
	detach(a.slot)
	attachments[a.slot] = a
	var vis := Art.visual(a.art_key); vis.rotation.y = PI; add_child(vis)
	if a.slot == "muzzle": vis.position = stats.muzzle
	_att_nodes[a.slot] = vis
	_refresh()

func detach(slot: String) -> void:
	if not attachments.has(slot): return
	(_att_nodes[slot] as Node).queue_free()
	attachments.erase(slot); _att_nodes.erase(slot)
	_refresh()

func _refresh() -> void:
	var m := attachments.get("muzzle") as Attachment
	muzzle.position = stats.muzzle + Vector3(0, 0, -(m.length if m != null else 0.0))
	suppressed = false
	for a: Attachment in attachments.values():
		if a.suppresses: suppressed = true

# Product of one number over every fitted attachment (for example "flash_mult").
func _mult(prop: String) -> float:
	var v := 1.0
	for a: Attachment in attachments.values(): v *= a.get(prop) as float
	return v

func set_suppressed(on: bool) -> void:
	if stats.suppressor == null: return
	if on: attach(stats.suppressor)
	else: detach(stats.suppressor.slot)

func _effects() -> Node:
	if _fx == null: _fx = get_tree().get_first_node_in_group("fx")
	return _fx

func _marker(p: Vector3, b: Basis) -> Marker3D:
	var m := Marker3D.new(); m.transform = Transform3D(b, p); add_child(m)
	return m

func is_reloading() -> bool: return _reload > 0.0

func reload() -> void:
	if _reload <= 0.0 and ammo < stats.mag_size:
		_reload = stats.reload_time; _reload_k = 0.0; _dry_wait = 0.0

func _sound(l: Resource) -> void:
	var fx := _effects()
	if fx != null: fx.call("play_layer", l, muzzle.global_position if positional_sound else Vector3.INF)

func can_fire() -> bool: return _cool <= 0.0 and _reload <= 0.0 and ammo > 0

# Hitscan from the camera (origin, dir); the tracer starts at the muzzle. Returns true if a shot left.
func try_fire(origin: Vector3, dir: Vector3, exclude: Array[RID], mask: int) -> bool:
	if not can_fire():
		if ammo <= 0 and _reload <= 0.0 and _dry_wait <= 0.0:     # empty: the hammer clicks, then the reload starts by itself
			_sound(stats.dry_sound); dry_fires += 1; _dry_wait = stats.dry_reload_delay
		return false
	_cool = stats.fire_interval; ammo -= 1; flash.light_energy = stats.flash_light * _mult("light_mult")
	_heat = minf(_heat + 1.0, stats.smoke_heat_max); _since_shot = 0.0
	recoil.shot((stats.recoil_aim_mult if aimed else 1.0) * (stats.recoil_crouch_mult if braced else 1.0) * _mult("recoil_mult"))
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * stats.max_range, mask, exclude)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var end: Vector3 = hit.position if not hit.is_empty() else origin + dir * stats.max_range
	var fx := _effects()
	if fx != null:
		var mpos := muzzle.global_position
		var sparks := true
		for a: Attachment in attachments.values(): sparks = sparks and a.sparks
		fx.call("muzzle_flash", muzzle, stats.flash_size * _mult("flash_mult"), _mult("smoke_mult"), sparks)
		fx.call("tracer", mpos, end)
		fx.call("shell", global_transform * Transform3D(Basis(), stats.eject), floor_y)
		if not hit.is_empty():
			fx.call("impact", hit.position, hit.normal, hit.collider)
		fx.call("play_layers", stats.suppressed_layers if suppressed else stats.shot_layers, mpos if positional_sound else Vector3.INF)
	fired.emit(muzzle.global_position, end, hit)
	return true

func _process(dt: float) -> void:
	_cool -= dt
	recoil.update(dt)
	# a hot barrel keeps smoking for a moment after a long burst
	_since_shot += dt; _heat = maxf(0.0, _heat - dt * stats.smoke_cool)
	if _heat > stats.smoke_heat_min and _since_shot > 0.2:
		_wisp -= dt
		if _wisp <= 0.0:
			_wisp = 0.07
			var fx := _effects()
			if fx != null: fx.call("barrel_smoke", muzzle)
	flash.light_energy = maxf(0.0, flash.light_energy - dt * stats.flash_light * 13.0)
	var p := hold
	var rot := hold_rot
	support.position = stats.support
	if _dry_wait > 0.0:
		_dry_wait -= dt
		if _dry_wait <= 0.0 and ammo <= 0: reload()
	if _reload > 0.0:
		_reload -= dt
		var k := 1.0 - _reload / stats.reload_time            # 0..1 through the reload
		for i in mini(stats.reload_sounds.size(), stats.reload_sound_times.size()):     # each sound as the motion reaches it
			if _reload_k <= stats.reload_sound_times[i] and k > stats.reload_sound_times[i]: _sound(stats.reload_sounds[i])
		if _reload_k <= stats.reload_rack_time and k > stats.reload_rack_time: recoil.jolt(0.4)
		_reload_k = k
		var dip := sin(clampf(k, 0.0, 1.0) * PI)               # gun tilts down and rolls, then returns
		rot += Vector3(-0.35 * dip, 0.0, 0.5 * dip); p += Vector3(0, -0.06 * dip, 0)
		var grab := sin(clampf((k - 0.15) / 0.7, 0.0, 1.0) * PI)     # left hand: to the magazine, pull down, back
		var pull := sin(clampf((k - 0.3) / 0.4, 0.0, 1.0) * PI)
		support.position = stats.support.lerp(stats.magazine + Vector3(0, -0.12 * pull, 0), clampf(grab * 1.6, 0.0, 1.0))
		if _reload <= 0.0: ammo = stats.mag_size
	_base = _base.lerp(p, clampf(dt * 16.0, 0.0, 1.0))
	_rbase = _rbase.lerp(rot, clampf(dt * 16.0, 0.0, 1.0))
	# recoil goes on top, unsmoothed: the gun swings with the view (so the sights stay on the aim), then kicks
	var v := recoil.view()
	position = Basis.from_euler(Vector3(v.x, v.y, 0.0)) * (_base + Vector3(0, 0, recoil.back))
	rotation = _rbase + Vector3(v.x + recoil.tip, v.y, recoil.roll)
