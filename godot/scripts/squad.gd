extends "res://scripts/actor.gd"
# Squad member: holds cover, shoots the nearest visible zombie, walks where RTS orders it.
var cd := 0.0
var idx := 0
var dest := Vector3.ZERO
var moving := false
var gun: Node3D
var think := 0.0
var tgt: Node3D = null

func setup(m, chr: String, gun_scene: String, i: int) -> void:
	main = m; idx = i; hp = main.CFG["squad_hp"]; cd = randf() * 0.5
	make_body(chr, 8, 1, 0.4, 1.4)
	model.scale.y = 0.82   # placeholder "crouch in cover" pose
	init_pose(false)
	gun = load(gun_scene).instantiate(); gun.rotation.y = FACE; add_child(gun); gun.position = Vector3(0.3, 1.0, -0.3)

func move_to(p: Vector3) -> void:
	dest = p; moving = true

func _physics_process(dt: float) -> void:
	if dead: return
	var v := Vector3.ZERO
	if moving:
		var d := dest - global_position; d.y = 0
		if d.length() < 0.4: moving = false
		else: v = d.normalized() * 3.5; face(v, dt)
	velocity.x = v.x; velocity.z = v.z
	if not is_on_floor(): velocity.y -= 20.0 * dt
	elif velocity.y < 0: velocity.y = 0
	move_and_slide()
	think -= dt
	if think <= 0:
		think = 0.25; tgt = main.nearest_zombie(global_position, main.CFG["squad_range"])
		if tgt != null:
			var a := global_position + Vector3(0, 1.4, 0); var b: Vector3 = tgt.global_position + Vector3(0, 1.2, 0)
			var r: Dictionary = main._space().intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))
			if not r.is_empty(): tgt = null     # cover blocks the line of sight
	cd -= dt
	if tgt != null and is_instance_valid(tgt) and not tgt.dead:
		if not moving: face(tgt.global_position - global_position, dt, 14.0)
		if cd <= 0:
			cd = main.CFG["squad_rate"] * randf_range(0.7, 1.3)
			var a := global_position + Vector3(0, 1.3, 0) + (tgt.global_position - global_position).normalized() * 0.6
			var b: Vector3 = tgt.global_position + Vector3(0, 1.2, 0)
			main.tracer(a, b); main.sfx(a)
			if randf() < 0.6: tgt.hit(main.CFG["gun_dmg"], randf() < 0.15)

func damage(n: float) -> void:
	if dead: return
	hp -= n
	if hp <= 0:
		dead = true; collision_layer = 0
		create_tween().tween_property(model, "rotation:x", -PI / 2, 0.5)
