extends SceneTree
# Lists nodes whose name contains a word, near a point: ... -s res://tests/probe_names.gd -- Mannequin -135,12 90
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var word: String = a[0]; var c := Vector2(float(a[1].get_slice(",", 0)), float(a[1].get_slice(",", 1))); var r := float(a[2])
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(m)
	while m.get("player") == null: await create_timer(0.5).timeout
	await create_timer(8.0).timeout
	var n := 0
	for node in m.find_children("*" + word + "*", "Node3D", true, false):
		var p := (node as Node3D).global_position
		if Vector2(p.x, p.z).distance_to(c) <= r: n += 1; print("PROBE ", node.name, " ", p, " ", node.get_path())
	print("PROBE total ", n)
	quit(0)
