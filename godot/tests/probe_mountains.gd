extends SceneTree
# Prints the legacy mountain landmarks east of x=250 with their deleted flag and whether the scene node is visible. GZ_MAP_FILE picks the map.
func _init() -> void:
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(m)
	while m.get("player") == null: await create_timer(0.5).timeout
	await create_timer(8.0).timeout
	var mw: Node = (m.get("level") as Node).get("map_world")
	var mp: Object = mw.get("map")
	for id: int in (mp.get("objects") as Dictionary):
		var o: Dictionary = (mp.get("objects") as Dictionary)[id]
		if o["kind"] != "landmark" or str((o["extra"] as Dictionary).get("geo", "")) != "mountain": continue
		var p := o["pos"] as Array
		if float(p[0]) < 250.0: continue
		var nd: Variant = (mw.get("_nodes") as Dictionary).get(id)
		print("MTN ", id, " ", str((o["extra"] as Dictionary).get("legacy", "")).get_slice("/", 1), " pos (", int(p[0]), ",", int(p[2]), ") deleted ", (o["extra"] as Dictionary).get("deleted", false), " node ", "none" if nd == null else ("visible %s" % str((nd as Node3D).is_visible_in_tree())))
	quit(0)
