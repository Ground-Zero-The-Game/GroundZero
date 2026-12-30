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
	var ks := by.keys(); ks.sort_custom(func(a: Variant, b: Variant) -> bool: return by[a] > by[b])
	for k in ks.slice(0, 12):
		var nd := root.get_node_or_null("/root/" + str(k)); var info := ""
		if nd != null: info = str(nd.get_meta("id", -1)) + " " + (str(((m.get("map_editor") as Object).get("map") as Object).call("get_obj", int(nd.get_meta("id", -1)))) if nd.has_meta("id") and ((m.get("map_editor") as Object).get("map") as Object).has_method("get_obj") else "") + " pos " + str((nd as Node3D).global_position if nd is Node3D else "") + " kids " + str(nd.get_children().slice(0, 3).map(func(c: Node) -> String: return str(c.name)))
		print("LAUNCH PERF   instances ", by[k], "  ", k, " ", info)
	print("LAUNCH PERF (waited %.0f s)   %-22s %10s %10s  %s" % [waited, "metric", "measured", "limit", ""])
	for k: String in ["nodes", "multimeshes", "multimesh_instances", "visible_meshes", "lights", "shadow_lights", "physics_bodies"]:
		var lm := int(lim.get(k + "_max", 1 << 30)); var over: bool = int(got[k]) > lm
		if over: bad += 1
		print("LAUNCH PERF                    %-22s %10d %10d  %s" % [k, int(got[k]), lm, "OVER x%.1f" % (float(got[k]) / float(lm)) if over else "ok"])
	print("LAUNCH PERF RESULT ", "FAIL (%d over budget)" % bad if bad > 0 else "OK")
	quit(1 if bad > 0 else 0)
