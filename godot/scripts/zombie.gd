extends "res://scripts/actor.gd"
# Zombie: shambles toward the nearest living person, bites in reach, staggers when shot, dies.
const CharacterStats := preload("res://data/character_stats.gd")
var stats: CharacterStats
var speed: float = 1.0
var tgt: Node3D = null
var _think: float = 0.0
var _atk: float = 0.0
var _stagger: float = 0.0
var _sway: float = 0.0

func setup(m: Node, s: CharacterStats, art_key: String) -> void:
	main = m; stats = s; hp = s.max_hp
	speed = randf_range(s.walk_speed, s.run_speed)
	_think = randf() * 0.3; _sway = randf() * 10.0
	make_body(art_key, 2, 1)
	arms.right_target = _reach(0.2); arms.left_target = _reach(-0.2)
	arms.finger_curl = 0.35; arms.support_curl = 0.35
	model.rotation.x = -0.14          # hunched forward
	rotation.y = randf() * TAU
	play("Idle_Standing")

func _reach(x: float) -> Marker3D:
	var mk := Marker3D.new(); mk.position = Vector3(x, 1.28, -0.5); add_child(mk)
	return mk

func hit(dmg: float, head: bool) -> void:
	if dead: return
	hp -= dmg * (2.0 if head else 1.0)
	if hp <= 0.0: die(); return
	_stagger = 0.45; arms.active = false
	anim.play("Hit_F_React", 0.08); anim.speed_scale = 1.4

func die() -> void:
	dead = true; collision_layer = 0; collision_mask = 1; arms.active = false
	model.rotation.x = 0.0
	anim.play("Death_B_01" if randf() < 0.5 else "Death_F_01", 0.1); anim.speed_scale = 1.0
	get_tree().create_timer(30.0).timeout.connect(queue_free)

func _physics_process(dt: float) -> void:
	apply_gravity(dt)
	if dead:
		velocity.x = 0.0; velocity.z = 0.0; move_and_slide(); return
	_sway += dt
	(arms.right_target as Node3D).position.y = 1.28 + sin(_sway * 2.1) * 0.06
	(arms.left_target as Node3D).position.y = 1.22 + sin(_sway * 1.7 + 1.0) * 0.06
	var v := Vector3.ZERO
	if _stagger > 0.0:
		_stagger -= dt
		if _stagger <= 0.0: arms.active = true
	else:
		_think -= dt
		if _think <= 0.0:
			_think = 0.3 + randf() * 0.2
			tgt = main.call("nearest_target", global_position) as Node3D
		if tgt != null and is_instance_valid(tgt) and not (tgt.get("dead") as bool):
			var d := tgt.global_position - global_position; d.y = 0.0
			var dist := d.length()
			if dist > stats.attack_range and dist < 80.0:
				v = d.normalized() * speed; face(d, dt, 4.0)
			elif dist <= stats.attack_range:
				face(d, dt, 8.0); _atk -= dt
				if _atk <= 0.0:
					_atk = stats.attack_interval; tgt.call("damage", stats.attack_damage)
		if v.length() > 0.1: play("Walk_F", speed / 1.5)
		else: play("Idle_Standing")
	velocity.x = lerpf(velocity.x, v.x, 0.2); velocity.z = lerpf(velocity.z, v.z, 0.2)
	step_up(dt)
	move_and_slide()
