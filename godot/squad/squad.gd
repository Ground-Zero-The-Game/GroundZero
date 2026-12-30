extends "res://core/actor.gd"
const Infection := preload("res://enemies/infection.gd")
const Reactions := preload("res://animation/reactions.gd")
const Ambient := preload("res://animation/ambient.gd")
const ClipTable := preload("res://animation/clip_table.gd")
const AnimLod := preload("res://animation/lod.gd")
# Squad member (kept for the RTS view; not spawned in Milestone 1): holds position, shoots the
# nearest visible zombie, walks where the RTS view orders it.
const Weapon := preload("res://weapons/weapon.gd")
const WeaponStats := preload("res://weapons/weapon_stats.gd")
var weapon: Weapon
var dest: Vector3 = Vector3.ZERO
var moving: bool = false
var tgt: Node3D = null
var idle_clip: String = "Idle_Standing"   # "Idle_Crouching" while an RTS crouch stance is set
var forced_tgt: Node3D = null       # an RTS attack order: shoot this one, not the nearest
var speed_mult: float = 1.0          # RTS stance (stealth walks slower)
var smooth_move: bool = false        # RTS units: ease into and out of a walk (no instant starts and stops)
var _vs: Vector3 = Vector3.ZERO
const ACCEL := 14.0                  # m/s^2: full walking speed in about a quarter of a second
const DECEL := 24.0
var move_clip: String = "Run_F"      # RTS stealth uses the crouch walk
var noise_mult: float = 1.0          # read by the zombie side: how loud this unit is (stance data)
var visibility_mult: float = 1.0     # ... and how easily seen
var action_lock: bool = false          # an RTS action clip (animation/actions.gd) is playing: do not overwrite it with idle or run
var avoid: Vector3 = Vector3.ZERO     # sideways push from rts/unit.gd so squad mates do not stack
var hold_fire: bool = false        # tests and "hold fire" orders switch the auto-fire off
var _think: float = 0.0
var _cd: float = 0.0
const RANGE := 45.0
const RATE := 0.7

func setup(m: Node, art_key: String, w: WeaponStats, max_hp: float) -> void:
	main = m; hp = max_hp; _cd = randf() * 0.5
	make_body(art_key, 8, 1)
	var pivot := Node3D.new(); pivot.position.y = 1.5; add_child(pivot)
	weapon = Weapon.new(); pivot.add_child(weapon); weapon.setup(w); weapon.hold = w.hold_hip; weapon.positional_sound = true
	arms.right_target = weapon.grip; arms.left_target = weapon.support
	weapon.fired.connect(_on_fired)
	play("Idle_Standing")

func move_to(p: Vector3) -> void:
	dest = p; moving = true

var idle_state: String = "alert"       # relaxed / alert / wounded / tired / afraid / bored: which idle pool the variations come from
var _idle_dir := Ambient.Director.new()
const _NO_CLIPS: Array = []
var _len_of := func(c): return anim.get_animation(c as String).length      # made once, not every frame
var _lod := AnimLod.new()      # off screen or far away: no animation, no arm IK, no idle variations (animation/lod.gd)
var _names_cache: Array = []
func _clip_names() -> Array:
	if _names_cache.is_empty():
		for n in anim.get_animation_list(): _names_cache.append(String(n))
	return _names_cache

var _mv_cache := {}
# Each soldier runs or crouch-walks with one of the packs' rifle clips (picked by its id), so a squad does not move in lockstep: Run_F / Rifle_Run_Forward / Pistol_Run ...
func _move_variant() -> String:
	if _mv_cache.has(move_clip): return _mv_cache[move_clip] as String
	var names: Array = []
	for n in anim.get_animation_list(): names.append(String(n))
	var list: Array = [move_clip]
	if weapon != null:
		if move_clip == "Run_F": list.append_array(ClipTable.dir_clips(names, "run", "f", "rifle"))
		elif move_clip == "Rifle_Crouch_Walk": list.append_array(ClipTable.dir_clips(names, "walk", "f", "rifle", "crouch"))
	var pick := list[int(get_instance_id()) % list.size()] as String
	_mv_cache[move_clip] = pick
	return pick

func _clip_speed(clip: String) -> float:
	if not anim.has_animation(clip): return 3.8
	return maxf(anim.get_animation(clip).get_meta("speed", 3.8) as float, 0.3)

func _physics_process(dt: float) -> void:
	apply_gravity(dt)
	_lod.tick(self, dt)
	if dead:
		velocity.x = 0.0; velocity.z = 0.0; move_and_slide(); return
	var v := Vector3.ZERO
	if moving:
		var d := dest - global_position; d.y = 0.0
		if d.length() < 0.4: moving = false
		else: v = d.normalized() * 3.8 * speed_mult; face(v, dt)
	if smooth_move: _vs = _vs.move_toward(v, (ACCEL if v.length() > 0.1 else DECEL) * dt); v = _vs
	velocity.x = v.x + avoid.x; velocity.z = v.z + avoid.z
	step_up(dt)
	move_and_slide()
	if action_lock: _idle_dir.cancel()
	elif v.length() > 0.1:
		_idle_dir.cancel(); var mc := _move_variant(); play(mc, minf(v.length() / _clip_speed(mc), 3.0))      # the feet move at the ground speed: the clip is scaled by speed / its measured planted-foot speed
	else:
		# standing still a while: a random variation from the idle pool of the current state (relaxed / alert ...), never twice in a row;
		# orders, movement, alerts and damage cut it at once
		var fighting := tgt != null or _cd > 0.0      # has a target or has just fired: no idle variations in a fight
		if fighting: _idle_dir.cancel()
		var pick := _idle_dir.tick(dt, _lod.ambient_ok and not fighting, Ambient.pool(_clip_names(), idle_state, "rifle", idle_clip) if _idle_dir.wait <= dt else _NO_CLIPS, _len_of)
		if pick != "": play(pick, 1.0, Ambient.BLEND)
		elif not _idle_dir.playing(): play(idle_clip, 1.0, Ambient.BLEND)
	_think -= dt
	if _think <= 0.0:
		_think = 0.25
		tgt = main.call("nearest_zombie", global_position, RANGE) as Node3D
		if forced_tgt != null and is_instance_valid(forced_tgt) and not (forced_tgt.get("dead") as bool): tgt = forced_tgt
		if tgt != null:
			var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.4, 0), tgt.global_position + Vector3(0, 1.2, 0), 1)
			if not get_world_3d().direct_space_state.intersect_ray(q).is_empty(): tgt = null
	_cd -= dt
	if tgt != null and not hold_fire and is_instance_valid(tgt) and not (tgt.get("dead") as bool):
		if not moving: face(tgt.global_position - global_position, dt, 14.0)
		if _cd <= 0.0:
			_cd = RATE * randf_range(0.7, 1.3)
			var a := weapon.muzzle.global_position
			var aim := (tgt.global_position + Vector3(0, 0.4 if tgt.get("crawling") else 1.2, 0) - a).normalized() + Vector3(randf_range(-0.03, 0.03), randf_range(-0.03, 0.03), randf_range(-0.03, 0.03))
			weapon.floor_y = global_position.y
			weapon.try_fire(a, aim.normalized(), [get_rid()], 3)

# dir/zone are optional (reactions.gd): where the blow came from and which body part took it.
func damage(n: float, dir: Vector3 = Vector3.ZERO, zone: String = "torso", cause: String = "") -> void:      # cause: "melee", "fire", "explosion"... when the caller knows it (enemies/infection.gd rise chance by cause)
	if dead: return
	if main != null and main.get("god_mode") == true: return                 # god mode (main.gd)
	_idle_dir.cancel()
	hp -= n
	var side := Reactions.side_of(global_basis, dir) if dir != Vector3.ZERO else "F"
	if hp <= 0.0:
		dead = true; collision_layer = 0; arms.active = false; weapon.visible = false
		Infection.of(main).died(self, cause if cause != "" else ("head" if zone == "head" else "shot"))      # a dead person may rise as a zombie (enemies/infection.gd); cause is only known coarsely here
		play(Reactions.death_clip(side, zone, randf()), 1.0, 0.1)
	elif n >= 5.0 and velocity.length() < 0.5:        # a flinch while standing still
		play(Reactions.hit_clip(zone, side, n), Reactions.SPEED, 0.1)

func _on_fired(_from: Vector3, _to: Vector3, hit: Dictionary) -> void:
	if not hit.is_empty() and (hit.collider as Object).has_method("hit"):
		(hit.collider as Node).call("hit", weapon.stats.damage, randf() < 0.15)
