extends SceneTree
# Run against an EXPORTED pack: godot --headless --main-pack game.pck -s res://tests/packed_regions.gd
# Places every region art through the level's spawn_region and checks it reaches "ready" with real content: the case the user hit in the
# itch build ("it's still a square"). Prints one PACKED-REGION line per art and "PACKED REGIONS OK" or "PACKED REGIONS FAIL: ...".
func _init() -> void:
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(m)
	var t := 0.0
	while m.get("player") == null and t < 180.0: await create_timer(0.5).timeout; t += 0.5
	await create_timer(3.0).timeout
	var lv: Node = m.get("level"); var fails: Array[String] = []
	var x := 3000.0
	for art: String in ["wr.apocalypse", "wr.town", "wr.prison"]:
		var h: int = lv.call("spawn_region", art, Transform3D(Basis.IDENTITY, Vector3(x, 0, 0))); x += 900.0
		var st := ""; var w := 0.0
		while w < 120.0:
			await create_timer(0.5).timeout; w += 0.5
			st = lv.call("region_state", h)
			if st != "loading": break
		var n: Node3D = lv.call("region_node", h)
		var kids := n.find_children("*", "MeshInstance3D", true, false).size() + n.find_children("*", "MultiMeshInstance3D", true, false).size() if n else 0
		print("PACKED-REGION ", art, " state=", st, " meshes=", kids, " after ", w, " s")
		if st != "ready" or kids < 20: fails.append("%s: state %s, %d meshes" % [art, st, kids])
	print("PACKED REGIONS OK" if fails.is_empty() else "PACKED REGIONS FAIL: " + "; ".join(fails))
	quit(0)
