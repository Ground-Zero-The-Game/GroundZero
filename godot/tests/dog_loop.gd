extends SceneTree
# The smoke test's zombie dog / wolf check (copied unchanged), repeated 30 times in one game. For hunting flakes, e.g. on one CPU:
#   taskset -c 0 godot --headless --fixed-fps 60 --path godot -s res://tests/dog_loop.gd
var fails: Array[String] = []
func _wait(s: float) -> void: await create_timer(s).timeout
func _set_aside(m: Node, at: Vector3, within: float, keep: Node = null) -> Array:
	var out: Array = []
	for z in (m.get("zombies") as Array):
		if not is_instance_valid(z) or z == keep or (z as Node3D).global_position.distance_to(at) >= within: continue
		out.append([z, (z as Node3D).global_position, (z as Node).is_physics_processing()])
		(z as Node).set_physics_process(false); (z as Node3D).global_position += Vector3(0, -60, 0)
	return out
func _bring_back(put: Array) -> void:
	for e: Array in put:
		if is_instance_valid(e[0]): (e[0] as Node3D).global_position = e[1]; (e[0] as Node).set_physics_process(e[2])

func _init() -> void:
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(m)
	while m.get("player") == null: await create_timer(0.5).timeout
	await create_timer(8.0).timeout
	var p := m.get("player") as Node3D
	p.set("hp", 1.0e9); for sq in (m.get("squad") as Array): sq.set("hold_fire", true); sq.set("hp", 1.0e9)
	var bad := 0
	for round_i in 30:
		var before := fails.size()
		await _check(m, p)
		p.set("hp", 1.0e9)
		if fails.size() > before: bad += 1; print("DOGLOOP fail ", round_i, ": ", "; ".join(fails.slice(before)))
	print("DOGLOOP rounds 30 failed ", bad)
	quit(0)

func _check(m: Node, p: Node3D) -> void:
	var Dog := load("res://enemies/dogs/dog.gd") as GDScript                      # zombie dog / wolf prototype: builds at dog size, has its clips, sees and chases the player, a shot kills it
	for kk: String in ["zombie_dog", "wolf"]:
		var dg := Dog.new() as CharacterBody3D
		m.add_child(dg); dg.call("setup", m, kk)
		for c: String in ["Idle", "Walk", "Gallop", "Attack", "Death"]:
			if not (dg.get("anim") as AnimationPlayer).has_animation(c): fails.append("%s model has no %s clip" % [kk, c])
		# the dog runs straight (no pathfinding yet) and goes for whoever is nearest: zombies out of its way, a lane with nothing to run into, and the distance measured to the one it chose
		var dog_put := _set_aside(m, p.global_position, 14.0)
		var lane := Vector3.INF
		for far: float in [8.0, 6.0, 4.0]:
			for k in 16:
				var at := p.global_position + Vector3(far, 0.4, 0.0).rotated(Vector3.UP, k * TAU / 16.0)
				var to := p.global_position - at; to.y = 0.0
				dg.global_position = at
				if not dg.test_move(dg.global_transform, to.normalized() * (to.length() - 2.0)) and dg.call("can_see", p): lane = at; dg.rotation.y = atan2(-to.x, -to.z); break
			if lane != Vector3.INF: break
		if lane == Vector3.INF: fails.append("no clear lane within 8 m of the player for the %s check (player at %s)" % [kk, p.global_position])
		else:
			await _wait(0.8)
			var prey := dg.get("tgt") as Node3D
			var st_d := dg.get("state") as StringName
			if not (st_d in [&"chase", &"attack"]) or prey == null: fails.append("a %s did not go for anybody (state %s, tgt %s)" % [kk, st_d, prey])
			elif dg.global_position.distance_to(prey.global_position) > lane.distance_to(prey.global_position) - 1.0 and st_d != &"attack": fails.append("a %s did not run at its prey (%.1f -> %.1f m, state %s, pos %s from %s)" % [kk, lane.distance_to(prey.global_position), dg.global_position.distance_to(prey.global_position), st_d, dg.global_position, lane])
		_bring_back(dog_put)
		if lane != Vector3.INF:                                                 # the nearest target hidden behind a wall, another in view: it goes for the one it sees
			var sq0: Variant = (m.get("squad") as Array)[0] if not (m.get("squad") as Array).is_empty() else null
			if sq0 != null and not (sq0 as Object).get("dead") as bool:
				var was_at := (sq0 as Node3D).global_position
				dg.global_position = lane; dg.set("tgt", null); dg.look_at(Vector3(p.global_position.x, lane.y, p.global_position.z), Vector3.UP)      # turned back to the player: after its run it can be facing anywhere, and it does not see behind
				var side := (p.global_position - lane).normalized().rotated(Vector3.UP, PI / 2.0)
				(sq0 as Node3D).global_position = lane + side * 2.5
				var blind := StaticBody3D.new(); blind.collision_layer = 1
				var bcs := CollisionShape3D.new(); var bbx := BoxShape3D.new(); bbx.size = Vector3(3.0, 3.0, 0.2); bcs.shape = bbx; blind.add_child(bcs); m.add_child(blind)
				blind.look_at_from_position(lane + side * 1.2 + Vector3(0, 1.0, 0), lane + side * 2.5 + Vector3(0, 1.0, 0), Vector3.UP)
				await physics_frame; await physics_frame
				var picked := dg.call("nearest_seen") as Node3D
				if dg.call("can_see", sq0): print("note: the test wall did not hide the squad member")
				if picked == null or picked == sq0 or not dg.call("can_see", picked): fails.append("a %s with its nearest target behind a wall did not pick one in view (picked %s)" % [kk, picked])
				blind.free(); (sq0 as Node3D).global_position = was_at
		(dg.get("_hitbody") as Object).call("hit", 10.0)
		if not (dg.get("dead") as bool): fails.append("a shot %s did not die" % kk)
		dg.free()
