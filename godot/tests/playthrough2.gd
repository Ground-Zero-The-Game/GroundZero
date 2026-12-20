extends SceneTree
# Bug hunt part 2 (headless): loot a container, use a door, open the gear screen and the container panel, then a zombie horde
# (150 spawned like the debug menu does) in third person and in the RTS view, shooting into it. Prints "PT ..." lines and frame-time stats.
#   godot --headless --fixed-fps 60 --path godot -s res://tests/playthrough2.gd 2>&1 | grep -E "PT |SCRIPT ERROR|^ERROR"
var m: Node
var p: CharacterBody3D
var fails: Array[String] = []
var worst_ms: float = 0.0
var sum_ms: float = 0.0
var frames: int = 0
var step: String = ""

func _init() -> void:
	m = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	_run()

func _wait(s: float) -> void:
	var t := 0.0
	var last := Time.get_ticks_usec()
	while t < s:
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := float(now - last) / 1000.0; last = now
		worst_ms = maxf(worst_ms, ms); sum_ms += ms; frames += 1
		if ms > 250.0: print("PT spike ", snappedf(ms, 1.0), " ms during: ", step)
		t += 1.0 / 60.0

func _tap(action: String) -> void:
	for ev in InputMap.action_get_events(action):
		var e := ev.duplicate() as InputEvent
		if e is InputEventKey:
			(e as InputEventKey).pressed = true; Input.parse_input_event(e); await process_frame
			(e as InputEventKey).pressed = false; Input.parse_input_event(e)
			return

func _fail(s: String) -> void:
	fails.append(s); print("PT FAIL ", s)

func _stats(label: String) -> void:
	var avg := sum_ms / maxf(frames, 1.0)
	print("PT ", label, ": avg frame ", snappedf(avg, 0.1), " ms (", snappedf(1000.0 / maxf(avg, 0.1), 0.1), " fps), worst ", snappedf(worst_ms, 1.0), " ms, over ", frames, " frames")
	worst_ms = 0.0; sum_ms = 0.0; frames = 0

func _run() -> void:
	var t := 0.0
	while m.get("player") == null and t < 180.0:
		await create_timer(0.5).timeout; t += 0.5
	p = m.get("player") as CharacterBody3D
	if p == null: _fail("player never spawned"); quit(1); return
	await _wait(3.0)
	var lvl := m.get("level") as Node
	var cont := lvl.get("containers") as Node
	var inv_ui := m.get("inv_ui") as Node
	var gear_ui := m.get("gear_ui") as Node
	# 1. containers: stand at the nearest one, search it, the panel opens, close it
	step = "container"
	if cont == null: _fail("level has no containers node")
	else:
		var list := cont.get("list") as Array
		print("PT containers ", list.size(), " doors ", (cont.get("doors") as Array).size())
		var id := cont.call("nearest", p.global_position, 400.0) as int
		if id < 0: _fail("no container within 400 m")
		else:
			var c := list[id] as Dictionary
			p.global_position = (c["pos"] as Vector3) + Vector3(0.0, 0.3, 1.0); await _wait(1.0)
			print("PT searching ", c["name"], " in ", c["building"], " at ", c["pos"])
			cont.call("search", id, p); await _wait(3.5)
			if not (inv_ui.call("is_open") as bool): _fail("container search did not open the loot panel for %s" % c["name"])
			await _tap("inventory"); await _wait(0.5)       # I closes the container panel
			if inv_ui.call("is_open") as bool: print("PT note: I did not close the container panel (Esc?)")
	# 2. a door: open, close
	step = "door"
	if cont != null and (cont.get("doors") as Array).size() > 0:
		var did := cont.call("nearest_door", p.global_position, 500.0) as int
		if did >= 0:
			var door := (cont.get("doors") as Array)[did] as Dictionary
			p.global_position = (door["pos"] as Vector3) + Vector3(0.0, 0.3, 1.5); await _wait(1.0)
			print("PT door ", did, " state ", cont.call("door_state", did))
			cont.call("use_door", did, p); await _wait(1.5)
			print("PT door after use: ", cont.call("door_state", did))
	# 3. gear screen
	step = "gear screen"
	await _tap("inventory"); await _wait(1.0)
	if not (gear_ui.call("is_open") as bool): _fail("I did not open the gear screen")
	await _tap("inventory"); await _wait(0.8)
	if gear_ui.call("is_open") as bool: _fail("I did not close the gear screen")
	_stats("loot and menus")
	# 4. a horde in third person: spawn 150 like the debug menu, shoot into it
	step = "horde spawn"
	p.global_position = lvl.call("player_start") as Vector3; await _wait(1.0)
	var made := m.call("spawn_zombies", 150, p.global_position, 15.0, 60.0) as int
	print("PT spawned ", made, " zombies (total ", (m.get("zombies") as Array).size(), ")")
	step = "horde third person"
	_stats("before horde settles"); await _wait(8.0)
	_stats("horde 3rd person")
	step = "shooting"
	for i in 25: p.call("fire"); await _wait(0.15)
	_stats("shooting into the horde")
	var alive := 0
	for z in (m.get("zombies") as Array): if is_instance_valid(z) and not (z.get("dead") as bool): alive += 1
	print("PT zombies alive after 25 shots: ", alive, " of ", (m.get("zombies") as Array).size())
	# 5. the same horde in the RTS view
	step = "horde rts"
	m.call("toggle_rts"); await _wait(2.0); _stats("rts switch")
	await _wait(8.0); _stats("horde RTS view")
	m.call("toggle_rts"); await _wait(1.0)
	print("PT DONE fails=", fails.size())
	quit(0 if fails.is_empty() else 1)
