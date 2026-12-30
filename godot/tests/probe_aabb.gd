extends SceneTree
# Prints the world bounding box of every MeshInstance3D whose path matches a word: ... -s res://tests/probe_aabb.gd -- Water Ocean Sea
func _init() -> void:
	var words := OS.get_cmdline_user_args()
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(m)
	while m.get("player") == null: await create_timer(0.5).timeout
	await create_timer(8.0).timeout
	for n in m.find_children("*", "MeshInstance3D", true, false):
		var p := str(n.get_path()).to_lower()
		for w in words:
			if w.to_lower() in p:
				var mi := n as MeshInstance3D
				if mi.mesh == null: break
				var b: AABB = mi.global_transform * mi.get_aabb()
				print("AABB ", str(n.get_path()).get_slice("/", str(n.get_path()).get_slice_count("/") - 1), " pos ", b.position, " size ", b.size)
				break
	quit(0)
