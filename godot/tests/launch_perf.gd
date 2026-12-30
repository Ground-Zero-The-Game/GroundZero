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
	var by := {}
	var got := {"visible_meshes": 0, "multimeshes": 0, "multimesh_instances": 0, "lights": 0, "shadow_lights": 0}
	for n: Node in root.find_children("*", "VisualInstance3D", true, false):
		var vi := n as VisualInstance3D
		if not vi.is_visible_in_tree(): continue
		if vi is MultiMeshInstance3D:
			got["multimeshes"] += 1; var mm := (vi as MultiMeshInstance3D).multimesh
			if mm:
				var cnt: int = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
				got["multimesh_instances"] += cnt
				var pp := str(vi.get_path()).split("/"); var key := "/".join(pp.slice(2, mini(pp.size() - 1, 7)))
				by[key] = int(by.get(key, 0)) + cnt
		elif vi is MeshInstance3D: got["visible_meshes"] += 1
		elif vi is Light3D:
			got["lights"] += 1
			if (vi as Light3D).shadow_enabled: got["shadow_lights"] += 1
	got["nodes"] = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var bodies := 0
	for n: Node in root.find_children("*", "CollisionObject3D", true, false): bodies += 1
	got["physics_bodies"] = bodies
	var bad := 0
	var outside := _outside_disc()                                              # nothing may sit on the void beyond the sea mesh
	got["outside_disc"] = outside.size()
	for o: String in outside.slice(0, 8): print("LAUNCH PERF   outside the sea disc: ", o)
	var ks := by.keys(); ks.sort_custom(func(a: Variant, b: Variant) -> bool: return by[a] > by[b])
	for k in ks.slice(0, 12):
		var nd := root.get_node_or_null("/root/" + str(k)); var info := ""
		if nd != null: info = str(nd.get_meta("id", -1)) + " " + (str(((m.get("map_editor") as Object).get("map") as Object).call("get_obj", int(nd.get_meta("id", -1)))) if nd.has_meta("id") and ((m.get("map_editor") as Object).get("map") as Object).has_method("get_obj") else "") + " pos " + str((nd as Node3D).global_position if nd is Node3D else "") + " kids " + str(nd.get_children().slice(0, 3).map(func(c: Node) -> String: return str(c.name)))
		print("LAUNCH PERF   instances ", by[k], "  ", k, " ", info)
	print("LAUNCH PERF (waited %.0f s)   %-22s %10s %10s  %s" % [waited, "metric", "measured", "limit", ""])
	for k: String in ["outside_disc", "nodes", "multimeshes", "multimesh_instances", "visible_meshes", "lights", "shadow_lights", "physics_bodies"]:
		var lm := int(lim.get(k + "_max", 0 if k == "outside_disc" else (1 << 30))); var over: bool = int(got[k]) > lm
		if over: bad += 1
		print("LAUNCH PERF                    %-22s %10d %10d  %s" % [k, int(got[k]), lm, "OVER x%.1f" % (float(got[k]) / float(lm)) if over else "ok"])
	# a big horde on this map (Zombies · Spawning): 150 zombies spawned the debug way, measured headless (CPU only): the frame cost they add and the worst frame
	var hp := m.get("player") as Node3D
	var hh := (load("res://enemies/horde.gd") as GDScript).call("of", m) as Node
	var sim := root.get_tree().get_first_node_in_group("zombie_sim")
	if sim != null: sim.set("force", true)
	await create_timer(5.0).timeout                                    # the regions' background work settles first: the base must be a quiet frame, not a loading one
	var cpu := func() -> float: return (Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0     # engine CPU ms per frame (script + physics), updated once a second
	m.set_meta("fog_end", maxf(m.get_meta("fog_end", 100.0) as float, 130.0))      # the horde is awake and near (inside the fog): the cost we want to know, not 150 sleepers
	m.call("spawn_horde", 150, hp.global_position, 20.0, 60.0)             # the way the game makes a horde: crowd records, only the nearest become real zombies
	while (hh.call("spawning") as int) > 0: await process_frame
	await create_timer(3.0).timeout
	# the zombies' own cost = the same moment with their scripts running vs switched off (alternating windows, so loading noise cancels out)
	var after := {"visible_meshes": 0, "multimesh_instances": 0}
	for n: Node in root.find_children("*", "VisualInstance3D", true, false):
		var vi2 := n as VisualInstance3D
		if not vi2.is_visible_in_tree(): continue
		if vi2 is MultiMeshInstance3D:
			var mm2 := (vi2 as MultiMeshInstance3D).multimesh
			if mm2: after["multimesh_instances"] += mm2.visible_instance_count if mm2.visible_instance_count >= 0 else mm2.instance_count
		elif vi2 is MeshInstance3D: after["visible_meshes"] += 1
	print("LAUNCH PERF with a 150 horde:  visible_meshes %d (was %d, limit %d)   multimesh_instances %d (was %d, limit %d)   actors %d, crowd records %d" % [after["visible_meshes"], got["visible_meshes"], int(lim.get("visible_meshes_max", 0)), after["multimesh_instances"], got["multimesh_instances"], int(lim.get("multimesh_instances_max", 0)), (m.get("zombies") as Array).size(), sim.call("records_alive") if sim != null else 0])
	var on_s: Array = []; var off_s: Array = []
	for round in 3:
		for z in (m.get("zombies") as Array): if is_instance_valid(z): (z as Node).set_process(true); (z as Node).set_physics_process(true)
		if sim != null: sim.set_process(true)
		await create_timer(0.5).timeout
		for k in 120:
			var a1 := Time.get_ticks_usec(); await process_frame; on_s.append((Time.get_ticks_usec() - a1) / 1000.0)
		for z in (m.get("zombies") as Array): if is_instance_valid(z): (z as Node).set_process(false); (z as Node).set_physics_process(false)
		if sim != null: sim.set_process(false)
		await create_timer(0.5).timeout
		for k in 120:
			var a2 := Time.get_ticks_usec(); await process_frame; off_s.append((Time.get_ticks_usec() - a2) / 1000.0)
	on_s.sort(); off_s.sort()
	var hw := on_s[on_s.size() - 1] as float
	var add_ms := (on_s[on_s.size() / 2] as float) - (off_s[off_s.size() / 2] as float)         # median frame with the zombies' scripts on minus off
	var hl := float(lim.get("horde150_add_ms_max", 1.0e9)); var hover := add_ms > hl
	if hover: bad += 1
	print("LAUNCH PERF                    %-22s %10.1f %10.1f  %s   (150 awake zombies, scripts on minus off, worst frame %.0f ms, separation %.2f ms)" % ["horde150_add_ms", add_ms, hl, "OVER" if hover else "ok", hw, hh.get("sep_ms")])
	# dynamic extras on top of the static map: the same counts with the 150 horde awake, and again right after a napalm blast (fire, smoke, light)
	for z in (m.get("zombies") as Array): if is_instance_valid(z): (z as Node).set_process(true); (z as Node).set_physics_process(true)
	await create_timer(1.0).timeout
	var c_h := _counts()
	var atmo: Node = null
	for ch in m.get_children(): if ch.get("blaster") != null: atmo = ch; break
	var c_b := c_h
	if atmo != null:
		(atmo.get("blaster") as Node).call("blast", hp.global_position + Vector3(0, 0, 12), "napalm")
		await create_timer(0.8).timeout
		c_b = _counts()
	for key: String in ["multimesh_instances", "visible_meshes", "nodes", "physics_bodies"]:
		var lm2 := int(lim.get(key + "_max", 1 << 30)); var over2: bool = int(c_h[key]) > lm2 or int(c_b[key]) > lm2
		if over2: bad += 1
		print("LAUNCH PERF   dynamic   %-22s start %6d  horde %6d  blast %6d  limit %6d  %s" % [key, int(got.get(key, 0)), int(c_h[key]), int(c_b[key]), lm2, "OVER" if over2 else "ok (headroom %.1f%% at its worst)" % (100.0 * (1.0 - float(maxi(int(c_h[key]), int(c_b[key]))) / float(lm2)))])
	print("LAUNCH PERF RESULT ", "FAIL (%d over budget)" % bad if bad > 0 else "OK")
	quit(1 if bad > 0 else 0)

# Every region corner, biome patch centre, ground cell centre and prop/building of the launch map east of the city (x > 335) must lie inside the sea mesh outline.
func _outside_disc() -> Array:
	var out: Array = []
	var path := OS.get_environment("GZ_MAP_FILE")
	if path == "" or not FileAccess.file_exists(path): return out
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)); var h: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tests/world_disc.json"))
	if not (d is Dictionary) or not (h is Dictionary): return out
	var hull := PackedVector2Array()
	for p: Variant in ((h as Dictionary)["hull"] as Array): hull.append(Vector2(float(p[0]), float(p[1])))
	var pal: GDScript = load("res://editor/palette.gd") as GDScript
	for o: Dictionary in ((d as Dictionary)["objects"] as Array):
		var k := str(o["kind"]); var pos := o["pos"] as Array; var p := Vector2(float(pos[0]), float(pos[2]))
		if (o.get("extra", {}) as Dictionary).has("legacy") or p.x <= 335.0 and k != "world_region": continue
		var pts: Array = [p]
		if k == "world_region":
			var sz: Vector2 = pal.call("region_size", str(o["art"])); pts = [p + sz * 0.5, p - sz * 0.5, p + Vector2(sz.x, -sz.y) * 0.5, p + Vector2(-sz.x, sz.y) * 0.5]
			if p.x - sz.x * 0.5 < 300.0: pts = [p + sz * 0.5, p + Vector2(sz.x, -sz.y) * 0.5]       # the west edge touches the city: only the east corners must be in the disc
		elif not (k in ["biome", "terrain", "building", "prop", "line_build"]): continue
		for q: Variant in pts:
			if not Geometry2D.is_point_in_polygon(q as Vector2, hull): out.append("%s %s at (%d, %d)" % [k, str(o["art"]), int((q as Vector2).x), int((q as Vector2).y)]); break
	return out

func _counts() -> Dictionary:
	var r := {"multimesh_instances": 0, "visible_meshes": 0, "nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), "physics_bodies": 0}
	for n: Node in root.find_children("*", "VisualInstance3D", true, false):
		var vi := n as VisualInstance3D
		if not vi.is_visible_in_tree(): continue
		if vi is MultiMeshInstance3D:
			var mm := (vi as MultiMeshInstance3D).multimesh
			if mm: r["multimesh_instances"] += mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		elif vi is MeshInstance3D: r["visible_meshes"] += 1
	for n: Node in root.find_children("*", "CollisionObject3D", true, false): r["physics_bodies"] += 1
	return r
