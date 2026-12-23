extends SceneTree
# Which mesh is drawn at a pixel of a bookmark shot? Prints the nearest mesh hit along the pixel's ray (AABB test).
#   ... -s res://tests/pick_pixel.gd -- <bookmark_index> x,y [x,y ...]     (pixels in the 1280x720 render)
func _init() -> void:
	var args := OS.get_cmdline_user_args(); var idx := int(args[0])
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(m)
	while m.get("player") == null: await create_timer(0.5).timeout
	await create_timer(6.0).timeout
	var mu: Node = m.get("menu_ui")
	if mu != null and mu.has_method("_start"): mu.call("_start", false); await create_timer(1.0).timeout
	var ed: Node = m.get("map_editor"); ed.main = m
	var src: RefCounted = (load("res://world/map_data.gd") as GDScript).new(); src.call("load_file", "res://editor/maps/steam_shots.json")
	for oid: int in (src.get("objects") as Dictionary): ed.map.call("add", ((src.get("objects") as Dictionary)[oid] as Dictionary).duplicate(true))
	ed.set_active(true); await process_frame
	ed.bm_jump(ed.bookmarks()[idx - 1]); await create_timer(2.0).timeout
	var cam: Camera3D = ed.cam
	for i in range(1, args.size()):
		var px := Vector2(float(args[i].get_slice(",", 0)), float(args[i].get_slice(",", 1)))
		var o := cam.project_ray_origin(px); var d := cam.project_ray_normal(px)
		var best := INF; var bn: Node = null; var bsz := Vector3.ZERO
		for n in m.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi.mesh == null or not mi.is_visible_in_tree(): continue
			var box: AABB = mi.global_transform * mi.get_aabb()
			var hit: Variant = box.intersects_ray(o, d)
			if hit != null and box.size.length() < 400.0 and o.distance_to(hit as Vector3) < best: best = o.distance_to(hit as Vector3); bn = mi; bsz = box.size
		print("PICK ", px, " -> ", str(bn.get_path()) if bn else "-", " dist ", best, " size ", bsz, " mesh ", (bn as MeshInstance3D).mesh.resource_path if bn else "")
	quit(0)
