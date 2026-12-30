extends SceneTree
# Writes the outline (convex hull, XZ) of the sea mesh (SM_Env_SemiCircle_01) to tests/world_disc.json: the area content may use. Run: -s res://tests/probe_disc.gd
func _init() -> void:
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(m)
	while m.get("player") == null: await create_timer(0.5).timeout
	await create_timer(8.0).timeout
	var pts := PackedVector2Array()
	for n in m.find_children("SM_Env_SemiCircle_01*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null: continue
		for s in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(s)
			for v: Vector3 in (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				var g := mi.global_transform * v; pts.append(Vector2(g.x, g.z))
	var hull := Geometry2D.convex_hull(pts)
	var out: Array = []
	for p: Vector2 in hull: out.append([snappedf(p.x, 1.0), snappedf(p.y, 1.0)])
	var f := FileAccess.open("res://tests/world_disc.json", FileAccess.WRITE); f.store_string(JSON.stringify({"note": "convex hull (x, z) of the sea mesh SM_Env_SemiCircle_01; content must stay inside, with a margin", "hull": out}, "\t"))
	print("DISC points ", pts.size(), " hull ", out.size())
	quit(0)
