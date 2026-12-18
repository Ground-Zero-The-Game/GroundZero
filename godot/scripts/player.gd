extends "res://scripts/actor.gd"
var yaw := 0.0
var pitch := 0.0
var fp := false
var cam: Camera3D
var head: Node3D
var gun: Node3D
var flash: OmniLight3D
var cd := 0.0
var crouch := false
var regen := 0.0
var ph := 0.0

func setup(m, chr: String, gun_scene: String) -> void:
	main = m; hp = 100.0
	make_body(chr, 4, 1, 0.4, 1.8)
	head = Node3D.new(); head.position.y = 1.6; add_child(head)
	cam = Camera3D.new(); cam.fov = 70; cam.near = 0.05; cam.far = 1500; head.add_child(cam); cam.current = true
	init_pose(false)
	gun = load(gun_scene).instantiate(); gun.rotation.y = FACE; add_child(gun); gun.position = Vector3(0.3, 1.2, -0.3)
	flash = OmniLight3D.new(); flash.light_color = Color(1, 0.8, 0.4); flash.omni_range = 8; flash.light_energy = 0; gun.add_child(flash)
	_view()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _view() -> void:
	model.visible = not fp
	cam.position = Vector3(0, 0, 0) if fp else Vector3(0.75, 0.25, 3.4)
	gun.position = Vector3(0.28, 1.35, -0.55) if fp else Vector3(0.3, 1.2, -0.3)

func _unhandled_input(e: InputEvent) -> void:
	if main.rts or dead: return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= e.relative.x * 0.0025; pitch = clamp(pitch - e.relative.y * 0.0025, -1.3, 1.3)
	elif e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_V:
		fp = not fp; _view()
	elif e is InputEventMouseButton and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _physics_process(dt: float) -> void:
	if dead:
		if Input.is_key_pressed(KEY_R): get_tree().reload_current_scene()
		return
	rotation.y = yaw; head.rotation.x = pitch
	crouch = Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_C)
	head.position.y = lerp(head.position.y, 1.05 if crouch else 1.6, dt * 10)
	model.scale.y = lerp(model.scale.y, 0.7 if crouch else 1.0, dt * 10)
	if not main.rts:
		var v := Vector3.ZERO
		if Input.is_key_pressed(KEY_W): v.z -= 1
		if Input.is_key_pressed(KEY_S): v.z += 1
		if Input.is_key_pressed(KEY_A): v.x -= 1
		if Input.is_key_pressed(KEY_D): v.x += 1
		var sp := 6.5 if Input.is_key_pressed(KEY_SHIFT) else (1.8 if crouch else 3.6)
		var w := global_transform.basis * v.normalized() * sp
		velocity.x = w.x; velocity.z = w.z
		if v.length() > 0:
			ph += dt * sp * 2.2; walk_cycle(ph, 0.6)
			model.position.y = abs(sin(ph)) * 0.03
	else:
		velocity.x = 0; velocity.z = 0
	if not is_on_floor(): velocity.y -= 20.0 * dt
	elif velocity.y < 0: velocity.y = 0
	if is_on_floor() and Input.is_key_pressed(KEY_SPACE) and not main.rts: velocity.y = 6.0
	move_and_slide()
	if not fp:
		var want := head.global_transform * Vector3(0.75, 0.25, 3.4)
		var rr: Dictionary = main._space().intersect_ray(PhysicsRayQueryParameters3D.create(head.global_position, want, 1))
		cam.global_position = (rr.position + (head.global_position - rr.position).normalized() * 0.25) if not rr.is_empty() else want
	cd -= dt
	flash.light_energy = max(0.0, flash.light_energy - dt * 80)
	if not main.rts and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and cd <= 0:
		cd = main.CFG["gun_rate"]; fire()
	regen += dt
	if regen > 6 and hp < 100: hp = min(100.0, hp + dt * 4)

func fire() -> void:
	var o := cam.global_position; var d := -cam.global_basis.z
	var r: Dictionary = main._space().intersect_ray(PhysicsRayQueryParameters3D.create(o, o + d * 150, 3, [get_rid()]))
	var muzzle := gun.global_position + (-cam.global_basis.z) * 0.6
	var end: Vector3 = r.position if not r.is_empty() else o + d * 150
	main.tracer(muzzle if not fp else muzzle - Vector3(0, 0.1, 0), end)
	main.sfx(muzzle); flash.light_energy = 6.0
	pitch = min(1.3, pitch + 0.004)
	if not r.is_empty() and r.collider.has_method("hit"):
		r.collider.hit(main.CFG["gun_dmg"], r.position.y - r.collider.global_position.y > 1.5)

func damage(n: float) -> void:
	if dead: return
	hp -= n; regen = 0
	if hp <= 0:
		dead = true; main.hud.text = "YOU DIED - press R"
		var tw := create_tween(); tw.tween_property(model, "rotation:x", -PI / 2, 0.5)
		model.visible = true; cam.position = Vector3(0, 1.5, 3)
