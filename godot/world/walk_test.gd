extends SceneTree
# Walkability survey (World thread). Walks the real player around the city by script and reports
# where he gets stuck on something low, falls or floats.
#   godot --headless --fixed-fps 60 --path godot -s res://world/walk_test.gd
# Env: GZ_WALK_STEP (grid spacing in m, default 12), GZ_WALK_R (half size of the area, default 150),
#      GZ_WALK_AT="x,z" (only walk from this one spot). Prints one line per finding, then "WALK done".
const DIRS := 8
const SECS := 5.0
const HEIGHTS: Array[float] = [0.1, 0.25, 0.45, 0.7, 1.0, 1.5]

var p: CharacterBody3D
var space: PhysicsDirectSpaceState3D

func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new(); e.keycode = code; e.physical_keycode = code; e.pressed = down
	Input.parse_input_event(e); Input.flush_buffered_events()

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _name(c: Object) -> String:   # "Group/Prefab" of whatever was hit
	if c == null: return "-"
	var parts := str((c as Node).get_path()).split("/")
	var i := parts.find("Ground"); for g: String in ["Props", "Buildings", "Vehicles", "Vehicles_Wrecked", "Terrain", "Trees", "DeadBodies", "Demo"]:
		if i < 0: i = parts.find(g)
	return "/".join(parts.slice(i, i + 2)) if i >= 0 else str((c as Node).name)

# A standable spot under (x, z): flat, at street level, with room for a person. Looks through roofs,
# so floors inside buildings are surveyed too, and unlike level.ground_at it accepts raised streets.
func _start(x: float, z: float) -> Variant:
	var from := 80.0
	for i in 8:
		var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, from, z), Vector3(x, -5, z), 1))
		if r.is_empty(): return null
		var at := r.position as Vector3
		from = at.y - 0.05
		if (r.normal as Vector3).y < 0.9 or at.y > 1.6:
			if "/Buildings/" in str((r.collider as Node).get_path()): continue   # look under roofs, not under hills
			return null
		var sh := CapsuleShape3D.new(); sh.radius = 0.4; sh.height = 1.8
		var q := PhysicsShapeQueryParameters3D.new(); q.shape = sh; q.collision_mask = 1
		q.transform = Transform3D(Basis(), at + Vector3(0, 1.0, 0))
		return at if space.intersect_shape(q, 1).is_empty() else null
	return null

func _blocker(pos: Vector3, dir: Vector3) -> Array:   # [highest ray that hit, name of the lowest thing hit]
	var top := -1.0; var who := "-"
	var side := dir.cross(Vector3.UP) * 0.3
	for h in HEIGHTS:
		for off: Vector3 in [Vector3.ZERO, side, -side]:   # the capsule is 0.7 m wide: look along its edges too
			var o := pos + Vector3(0, h, 0) + off
			var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + dir * 1.2, 1))
			if r.is_empty(): continue
			if who == "-": who = _name(r.collider)
			top = h
	return [top, who]

func _walk(s: Vector3, d: int) -> void:
	var yaw := TAU * d / DIRS
	var dir := Vector3(-sin(yaw), 0, -cos(yaw))
	p.global_position = s + Vector3(0, 0.1, 0); p.velocity = Vector3.ZERO; p.set("yaw", yaw)
	await _frames(12)
	var y0 := p.global_position.y
	_key(KEY_W, true)
	var last := p.global_position; var stuck := false
	for i in int(SECS * 2.0):
		await _frames(30)
		var now := p.global_position
		if Vector2(now.x - last.x, now.z - last.z).length() < 0.25:
			var b := _blocker(now, dir)
			if (b[0] as float) <= 0.7:    # a wall or a car is a fair stop; something below the waist is not
				print("WALK stuck  at (%.1f, %.2f, %.1f) dir %d  top %.2f  on %s" % [now.x, now.y, now.z, d, b[0], b[1]])
			stuck = true; break
		last = now
	_key(KEY_W, false)
	var e := p.global_position
	if e.y < y0 - 1.5: print("WALK fell   %.1f m  from (%.1f, %.2f, %.1f) dir %d to (%.1f, %.2f, %.1f)" % [y0 - e.y, s.x, y0, s.z, d, e.x, e.y, e.z])
	if e.y < -0.3: print("WALK under  the world at (%.1f, %.2f, %.1f)" % [e.x, e.y, e.z])
	var g := space.intersect_ray(PhysicsRayQueryParameters3D.create(e + Vector3(0, 1, 0), e + Vector3(0, -3, 0), 1))
	if p.is_on_floor() and (g.is_empty() or e.y - (g.position as Vector3).y > 0.45):
		print("WALK floats at (%.1f, %.2f, %.1f) dir %d" % [e.x, e.y, e.z, d])

func _init() -> void:
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	while m.get("player") == null: await create_timer(0.5).timeout
	p = m.get("player") as CharacterBody3D
	space = p.get_world_3d().direct_space_state
	for z: Node in m.get("zombies"): z.queue_free()
	(m.get("zombies") as Array).clear()
	var step := float(OS.get_environment("GZ_WALK_STEP")) if OS.has_environment("GZ_WALK_STEP") else 12.0
	var R := float(OS.get_environment("GZ_WALK_R")) if OS.has_environment("GZ_WALK_R") else 150.0
	var starts: Array[Vector3] = []
	if OS.has_environment("GZ_WALK_AT"):
		var a := OS.get_environment("GZ_WALK_AT").split_floats(",")
		var s: Variant = _start(a[0], a[1]); if s != null: starts.append(s)
	else:
		var x := -R
		while x <= R:
			var z := -R
			while z <= R:
				var s: Variant = _start(x, z); if s != null: starts.append(s)
				z += step
			x += step
	print("WALK starts: ", starts.size())
	var t0 := Time.get_ticks_msec()
	for s in starts:
		for d in DIRS: await _walk(s, d)
	print("WALK done: %d walks in %.0f s" % [starts.size() * DIRS, (Time.get_ticks_msec() - t0) / 1000.0])
	quit(0)
