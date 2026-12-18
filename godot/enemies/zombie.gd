extends "res://core/actor.gd"
# Zombie: shambles toward the nearest living person, bites in reach, staggers when shot, dies.
const ZombieStats := preload("res://enemies/zombie_stats.gd")
const Zone := preload("res://enemies/zombie_zone.gd")
const LimbCut := preload("res://enemies/limb_cut.gd")
const Gore := preload("res://enemies/gore.gd")
const BODY_LAYER := 32      # the walking capsule: not hit by shots (they hit the zones, layer 2)
var stats: ZombieStats
var zones: Array[StaticBody3D] = []
var zone_dmg: Dictionary = {}          # zone -> damage taken there so far (limb reactions build on this)
var last_zone: StringName = &""
var severed: Array[StringName] = []     # zones that have been shot off
var cutter: LimbCut
var crawling: bool = false             # a leg is gone: lies down and drags itself along
var _limp: float = 0.0                 # 0..1, worst leg damage / leg_break
var _neck: int = -1
var speed: float = 1.0
var tgt: Node3D = null
var _think: float = 0.0
var _atk: float = 0.0
var _stagger: float = 0.0
var _sway: float = 0.0

func setup(m: Node, s: ZombieStats, art_key: String) -> void:
	main = m; stats = s; hp = s.max_hp
	speed = randf_range(s.walk_speed, s.run_speed)
	_think = randf() * 0.3; _sway = randf() * 10.0
	make_body(art_key, BODY_LAYER, 1)
	_make_zones(); _neck = skeleton.find_bone("Neck")
	cutter = LimbCut.new(); skeleton.add_child(cutter)                    # after the arm IK, so a cut arm stays cut
	arms.right_target = _reach(0.2); arms.left_target = _reach(-0.2)
	arms.finger_curl = 0.35; arms.support_curl = 0.35
	model.rotation.x = -0.14          # hunched forward
	rotation.y = randf() * TAU
	play("Idle_Standing")

func _reach(x: float) -> Marker3D:
	var mk := Marker3D.new(); mk.position = Vector3(x, 1.28, -0.5); add_child(mk)
	return mk

# Hit areas: a capsule per row of stats.zone_parts, each on its own bone, so they follow the animation.
func _make_zones() -> void:
	for row: Array in stats.zone_parts:
		var bone := skeleton.find_bone(row[1] as String)
		if bone < 0: continue
		var rest := skeleton.get_bone_global_rest(bone)
		var a := rest.origin
		var tip := skeleton.find_bone(row[2] as String)
		var b: Vector3 = skeleton.get_bone_global_rest(tip).origin if tip >= 0 else a + (row[4] as Vector3)
		var r := row[3] as float
		var at := BoneAttachment3D.new(); skeleton.add_child(at); at.bone_idx = bone
		var body := Zone.new(); body.zombie = self; body.zone = StringName(row[0] as String); body.bone = bone
		body.collision_layer = 2; body.collision_mask = 0
		var cap := CapsuleShape3D.new(); cap.radius = r; cap.height = a.distance_to(b) + r * 2.0
		var cs := CollisionShape3D.new(); cs.shape = cap
		var y := (b - a).normalized()
		var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
		cs.transform = rest.affine_inverse() * Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)
		body.add_child(cs); at.add_child(body); zones.append(body)

# The old call (weapon -> player -> here), kept for anything that has no zone to give.
func hit(dmg: float, head: bool) -> void:
	hit_zone(&"head" if head else &"torso", dmg)

# zone: "head", "torso", "arm_l", "arm_r", "leg_l", "leg_r". pos/dir: where the shot landed and its direction.
func hit_zone(zone: StringName, dmg: float, pos: Vector3 = Vector3.INF, dir: Vector3 = Vector3.ZERO) -> void:
	if dead: return
	var kind := String(zone).get_slice("_", 0)
	var d := dmg * (stats.zone_mult.get(kind, 1.0) as float)
	if stats.gore > 0.0:                                                   # blood scales with the damage done
		if pos == Vector3.INF: pos = global_position + Vector3(0, 1.2, 0)
		var gore := Gore.of(main); var feet := global_position
		gore.call("spray", pos, dir.normalized(), d * stats.gore, feet.y)
		if d >= 1.0: gore.call("pool", Vector3(pos.x, feet.y, pos.z) + dir.normalized() * 0.4, stats.pool_hit * minf(d, 5.0) * stats.gore)
	last_zone = zone; zone_dmg[zone] = (zone_dmg.get(zone, 0.0) as float) + d
	hp -= d
	if hp <= 0.0:
		if kind == "head" and randf() < stats.head_pop: _sever(zone, kind, dir)
		die(); return
	if stats.sever.has(kind) and (zone_dmg[zone] as float) >= (stats.sever[kind] as float): _sever(zone, kind, dir)
	_react(zone, kind, d, dir)

# Takes a limb off: hides it from its cut bone down, switches off its hit areas, throws a piece and gore.
func _sever(zone: StringName, kind: String, dir: Vector3) -> void:
	if severed.has(zone): return
	var suffix := "_" + String(zone).get_slice("_", 1).to_upper() if String(zone).contains("_") else ""
	var bone := skeleton.find_bone((stats.sever_bone[kind] as String) + suffix)
	if bone < 0: return
	severed.append(zone); cutter.cut.append(bone)
	var length := 0.0; var radius := 0.06
	for zb in zones:
		var b := (zb as Zone).bone
		while b >= 0 and b != bone: b = skeleton.get_bone_parent(b)
		if b == bone:                                                     # this hit area is on the lost part
			zb.collision_layer = 0
			var cap := (zb.get_child(0) as CollisionShape3D).shape as CapsuleShape3D
			length += cap.height - cap.radius; radius = maxf(radius, cap.radius)
	var at := skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
	dir.y = 0.0; dir = dir.normalized()
	var gore := Gore.of(main)
	gore.call("chunks", at, dir, 6, 3.0, 0.5, global_position.y)
	if kind == "head": gore.call("chunks", at + Vector3(0, 0.1, 0), Vector3.UP, 8, 3.5, 0.6, global_position.y)
	else: gore.call("limb", at, dir * 2.0 + Vector3(randf_range(-1, 1), 3.0, randf_range(-1, 1)), length, radius, global_position.y)
	if stats.gore > 0.0: gore.call("pool", Vector3(at.x, global_position.y, at.z), stats.pool_sever * stats.gore)
	if kind == "arm":
		if zone == &"arm_r": arms.right_target = null
		else: arms.left_target = null

# What a hit does besides damage: shove and turn away from the shot, lose an arm's reach, limp, drop to a crawl.
func _react(zone: StringName, kind: String, d: float, dir: Vector3) -> void:
	dir.y = 0.0
	if dir.length() < 0.01 and tgt != null and is_instance_valid(tgt):     # no direction given: assume the target shot
		dir = global_position - tgt.global_position; dir.y = 0.0
	dir = dir.normalized()
	velocity += dir * stats.knockback * d
	var fwd := -global_basis.z; var side := global_basis.x.dot(dir)       # side > 0: pushed to its right
	var twist := 0.5 if kind == "arm" else 0.25
	if String(zone).ends_with("_l"): rotation.y -= twist                 # the hit side is thrown back
	elif String(zone).ends_with("_r"): rotation.y += twist
	else: rotation.y -= side * twist
	_stagger = stats.stagger.get(kind, 0.4) as float
	var total := zone_dmg[zone] as float
	if kind == "arm" and total >= stats.arm_break:
		if zone == &"arm_r": arms.right_target = null
		else: arms.left_target = null
	if kind == "leg":
		_limp = maxf(_limp, clampf(total / stats.leg_break, 0.0, 1.0))
		if total >= stats.leg_break and not crawling: _drop(); return
	if crawling: return                                                   # already down: no standing flinch clip
	arms.active = false
	anim.play("Hit_B_React" if fwd.dot(dir) > 0.3 else "Hit_F_React", 0.08); anim.speed_scale = 1.4

func _drop() -> void:
	crawling = true; arms.active = false; model.rotation.x = 0.0; model.rotation.z = 0.0
	anim.play("Death_F_01", 0.1); anim.speed_scale = 1.3                  # falls on its face and stays in that pose
	_stagger = anim.current_animation_length / 1.3 + 0.3

func die() -> void:
	dead = true; collision_layer = 0; collision_mask = 1; arms.active = false
	for zb in zones: zb.collision_layer = 0
	model.rotation.x = 0.0; model.rotation.z = 0.0
	var fall := -global_basis.z * 1.0                                     # where the chest ends up: a crawler lies ahead of its feet
	if not crawling:                                                      # a crawler is already on the ground
		var back := randf() < 0.5
		anim.play("Death_B_01" if back else "Death_F_01", 0.1); anim.speed_scale = 1.0
		fall *= -0.8 if back else 0.8
	if stats.gore > 0.0: Gore.of(main).call("pool", global_position + fall, stats.pool_death * stats.gore)
	get_tree().create_timer(30.0).timeout.connect(queue_free)

func _physics_process(dt: float) -> void:
	apply_gravity(dt)
	if dead:
		velocity.x = 0.0; velocity.z = 0.0; move_and_slide(); return
	_sway += dt
	var pull := sin(_sway * 3.0)                                          # crawl stroke: right arm, then left
	if crawling:
		var chest := global_transform.affine_inverse() * (skeleton.global_transform * skeleton.get_bone_global_pose(_neck).origin)
		if arms.right_target != null: (arms.right_target as Node3D).position = Vector3(chest.x + 0.22, 0.08, chest.z - 0.45 - 0.2 * pull)
		if arms.left_target != null: (arms.left_target as Node3D).position = Vector3(chest.x - 0.22, 0.08, chest.z - 0.45 + 0.2 * pull)
	else:
		if arms.right_target != null: (arms.right_target as Node3D).position.y = 1.28 + sin(_sway * 2.1) * 0.06
		if arms.left_target != null: (arms.left_target as Node3D).position.y = 1.22 + sin(_sway * 1.7 + 1.0) * 0.06
	var v := Vector3.ZERO
	if _stagger > 0.0:
		_stagger -= dt
		if _stagger <= 0.0: arms.active = true
	else:
		_think -= dt
		if _think <= 0.0:
			_think = 0.3 + randf() * 0.2
			tgt = main.call("nearest_target", global_position) as Node3D
		var pace := speed * (1.0 - _limp * stats.limp_slow)
		var reach := stats.attack_range
		if crawling:
			pace = stats.crawl_speed * (0.3 + 0.7 * absf(pull)); reach += stats.crawl_reach     # moves in pulls
		if tgt != null and is_instance_valid(tgt) and not (tgt.get("dead") as bool):
			var d := tgt.global_position - global_position; d.y = 0.0
			var dist := d.length()
			if dist > reach and dist < 80.0:
				v = d.normalized() * pace; face(d, dt, 2.0 if crawling else 4.0)
			elif dist <= reach:
				face(d, dt, 8.0); _atk -= dt
				if _atk <= 0.0:
					_atk = stats.attack_interval; tgt.call("damage", stats.attack_damage)
		if not crawling:
			if v.length() > 0.1: play("Walk_F", pace / 1.5)
			else: play("Idle_Standing")
			model.rotation.z = sin(_sway * 4.0) * 0.12 * _limp if v.length() > 0.1 else 0.0   # limp: lurches side to side
	velocity.x = lerpf(velocity.x, v.x, 0.2); velocity.z = lerpf(velocity.z, v.z, 0.2)
	step_up(dt)
	move_and_slide()
