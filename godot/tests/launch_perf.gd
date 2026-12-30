extends SceneTree
# Launch-map performance table (run: tests/run.sh launch). Loads the game on the launch map (live.json, else launch_draft.json), waits for the
# regions to finish, and prints measured numbers against tests/perf_budget.json. Exit code 1 when any is over: the check for World's streaming work.
func _init() -> void:
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(m)
	while m.get("player") == null: await create_timer(0.5).timeout
	var waited := 0.0
	while waited < 120.0:                       # regions load in the background: wait until every region of the map reports ready (or 2 minutes)
		await create_timer(2.0).timeout; waited += 2.0
		var lv: Node = m.get("level"); var pend := 0
		if lv != null and lv.get("regions") != null:
			var recs: Variant = (lv.get("regions") as Object).get("_r")
			if recs is Dictionary: for k in (recs as Dictionary): if str(((recs as Dictionary)[k] as Dictionary).get("state", "")) == "loading": pend += 1
		if pend == 0 and waited >= 20.0: break
	await create_timer(5.0).timeout
	var lim := JSON.parse_string(FileAccess.get_file_as_string("res://tests/perf_budget.json")) as Dictionary
	var got := {"visible_meshes": 0, "multimeshes": 0, "multimesh_instances": 0, "lights": 0, "shadow_lights": 0}
	for n: Node in root.find_children("*", "VisualInstance3D", true, false):
		var vi := n as VisualInstance3D
		if not vi.is_visible_in_tree(): continue
		if vi is MultiMeshInstance3D:
			got["multimeshes"] += 1; var mm := (vi as MultiMeshInstance3D).multimesh
			if mm: got["multimesh_instances"] += mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		elif vi is MeshInstance3D: got["visible_meshes"] += 1
		elif vi is Light3D:
			got["lights"] += 1
			if (vi as Light3D).shadow_enabled: got["shadow_lights"] += 1
	got["nodes"] = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var bodies := 0
	for n: Node in root.find_children("*", "CollisionObject3D", true, false): bodies += 1
	got["physics_bodies"] = bodies
	var bad := 0
	print("LAUNCH PERF (waited %.0f s)   %-22s %10s %10s  %s" % [waited, "metric", "measured", "limit", ""])
	for k: String in ["nodes", "multimeshes", "multimesh_instances", "visible_meshes", "lights", "shadow_lights", "physics_bodies"]:
		var lm := int(lim.get(k + "_max", 1 << 30)); var over: bool = int(got[k]) > lm
		if over: bad += 1
		print("LAUNCH PERF                    %-22s %10d %10d  %s" % [k, int(got[k]), lm, "OVER x%.1f" % (float(got[k]) / float(lm)) if over else "ok"])
	# a big horde on this map (Zombies · Spawning): 150 zombies spawned the debug way, measured headless (CPU only): the frame cost they add and the worst frame
	var hp := m.get("player") as Node3D
	var hh := (load("res://enemies/horde.gd") as GDScript).call("of", m) as Node
	var sim := root.get_tree().get_first_node_in_group("zombie_sim")
	if sim != null: sim.set("force", true)
	var base_t := 0.0
	for k in 120:
		var a := Time.get_ticks_usec(); await process_frame; base_t += (Time.get_ticks_usec() - a) / 1000.0
	m.call("spawn_zombies", 150, hp.global_position, 60.0, 120.0)
	while (hh.call("spawning") as int) > 0: await process_frame
	await create_timer(3.0).timeout
	var ht := 0.0; var hw := 0.0
	for k in 240:
		var a2 := Time.get_ticks_usec(); await process_frame; var d := (Time.get_ticks_usec() - a2) / 1000.0; ht += d; hw = maxf(hw, d)
	var add_ms := ht / 240.0 - base_t / 120.0
	var hl := float(lim.get("horde150_add_ms_max", 1.0e9)); var hover := add_ms > hl
	if hover: bad += 1
	print("LAUNCH PERF                    %-22s %10.1f %10.1f  %s   (150 zombies, worst frame %.0f ms, separation %.2f ms)" % ["horde150_add_ms", add_ms, hl, "OVER" if hover else "ok", hw, hh.get("sep_ms")])
	print("LAUNCH PERF RESULT ", "FAIL (%d over budget)" % bad if bad > 0 else "OK")
	quit(1 if bad > 0 else 0)
