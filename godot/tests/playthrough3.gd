extends SceneTree
# Bug hunt part 3 (headless): map editor + regions: place an Apocalypse region, move a mountain, lay a road, save, reload, walk across
# Prints "PT ..." lines and frame-time stats.
#   godot --headless --fixed-fps 60 --path godot -s res://tests/playthrough3.gd 2>&1 | grep -E "PT |SCRIPT ERROR|^ERROR"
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
	var ed := m.get("map_editor") as Node
	if ed == null: _fail("main has no map_editor"); quit(1); return
	var start := p.global_position
	ed.call("set_active", true); await _wait(1.0)
	step = "place region"
	var rid := ed.call("place", "wr.apocalypse", start + Vector3(300, 0, 0), 0.0) as int
	print("PT region id ", rid)
	await _wait(10.0)
	var rg := ed.get("regions") as Node
	print("PT region state ", (rg.get("state") as Dictionary).get(rid, "?"), " handles ", (rg.get("_handles") as Dictionary).size())
	step = "move region"
	ed.set("selected", [rid]); ed.call("move_selected", Vector3(40, 0, 20)); await _wait(5.0)
	print("PT region state after move ", (rg.get("state") as Dictionary).get(rid, "?"))
	step = "geo mountain"
	var mts := m.find_children("*Mountain*", "Node3D", true, false)
	print("PT mountain nodes ", mts.size())
	if mts.size() > 0:
		var mn := mts[0] as Node3D
		var gid := ed.call("adopt_node", mn) as int
		ed.set("selected", [gid]); ed.call("move_selected", Vector3(15, 0, 0)); await _wait(3.0)
		print("PT mountain moved id ", gid)
	step = "road"
	ed.set("tool", "road"); ed.set("pts", [[start.x + 5.0, start.z + 5.0], [start.x + 60.0, start.z + 5.0], [start.x + 90.0, start.z + 30.0]])
	ed.call("finish_path"); await _wait(4.0)
	step = "save"
	if not (ed.call("save_map", "bh_playthrough") as bool): _fail("save failed")
	var path := (ed.get("map") as Object).get("path") as String
	print("PT saved ", path)
	ed.call("set_active", false); await _wait(2.0)
	step = "reload"
	if not (ed.call("load_map", path) as bool): _fail("reload failed")
	await _wait(10.0)
	print("PT state after reload ", (rg.get("state") as Dictionary))
	await _wait(40.0)
	print("PT state 40 s later ", (rg.get("state") as Dictionary), " handles ", (rg.get("_handles") as Dictionary).size())
	_stats("editor + region")
	step = "walk"
	for i in 6:
		p.global_position = start + Vector3(60.0 * i, 1.0, 0.0) + Vector3(0, 0, 0)
		await _wait(2.0)
		var gy := p.global_position.y
		print("PT walk ", i, " at ", p.global_position.snapped(Vector3(0.1,0.1,0.1)), " on_floor ", p.is_on_floor())
		if gy < -20.0: _fail("player fell through the world at step %d (y=%s)" % [i, gy])
	p.global_position = start + Vector3(320, 3.0, 20); await _wait(4.0)
	print("PT inside region at ", p.global_position, " floor ", p.is_on_floor())
	if p.global_position.y < -20.0: _fail("fell through the moved region")
	_stats("walk across")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("PT DONE fails=", fails.size())
	quit(0 if fails.is_empty() else 1)
