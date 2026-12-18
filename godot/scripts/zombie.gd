extends "res://scripts/actor.gd"
# Zombie: shambles toward the nearest living person, bites on contact, dies to shots.
var speed := 1.8
var t := 0.0
var atk := 0.0
var think := 0.0
var tgt: Node3D = null

func setup(m, chr: String) -> void:
	main = m; t = randf() * 10; think = randf() * 0.3
	hp = main.CFG["zombie_hp"]
	var sp: Array = main.CFG["zombie_speed"]; speed = randf_range(sp[0], sp[1])
	make_body(chr, 2, 1, 0.4, 1.8)
	init_pose(true)
	rotation.y = randf() * TAU

func hit(dmg: float, head: bool) -> void:
	if dead: return
	hp -= dmg * (2.0 if head else 1.0)
	if hp <= 0: die()
	else: velocity += -global_basis.z * -2.0

func die() -> void:
	dead = true; collision_layer = 0
	var tw := create_tween(); tw.tween_property(model, "rotation:x", -PI / 2 * (1 if randf() < 0.5 else -1), 0.45)
	get_tree().create_timer(25.0).timeout.connect(queue_free)

func _physics_process(dt: float) -> void:
	if dead: return
	t += dt
	think -= dt
	if think <= 0:
		think = 0.3 + randf() * 0.2; tgt = main.nearest_target(global_position)
	var v := Vector3.ZERO
	if tgt != null and is_instance_valid(tgt) and not tgt.dead:
		var d := tgt.global_position - global_position; d.y = 0
		if d.length() < 80.0 and d.length() > 1.1:
			v = d.normalized() * speed; face(d, dt, 5.0)
		elif d.length() <= 1.1:
			face(d, dt, 8.0); atk -= dt
			if atk <= 0: atk = 1.0; tgt.damage(9.0)
	velocity.x = lerp(velocity.x, v.x, 0.2); velocity.z = lerp(velocity.z, v.z, 0.2)
	if not is_on_floor(): velocity.y -= 20.0 * dt
	elif velocity.y < 0: velocity.y = 0
	move_and_slide()
	# placeholder shamble: sway + bob + lean forward
	if v.length() > 0.1: walk_cycle(t * speed * 2.0, 0.5)
	model.rotation.z = sin(t * 4.0) * 0.07
	model.position.y = abs(sin(t * 4.0)) * 0.05
	model.rotation.x = 0.12 if v.length() > 0.1 else 0.0
