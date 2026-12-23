extends SceneTree
# Bisects which visible geometry instance draws something in a screen box of a bookmark shot (hides halves, compares pixels).
#   ... -s res://tests/bisect_pixel.gd -- <bookmark_index> x0,y0,x1,y1
func _init() -> void:
	var args := OS.get_cmdline_user_args(); var idx := int(args[0])
	var rc := args[1].split(",")
	var box := Rect2i(int(rc[0]), int(rc[1]), int(rc[2]) - int(rc[0]), int(rc[3]) - int(rc[1]))
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(m)
	while m.get("player") == null: await create_timer(0.5).timeout
	await create_timer(6.0).timeout
	var mu: Node = m.get("menu_ui")
	if mu != null and mu.has_method("_start"): mu.call("_start", false); await create_timer(1.0).timeout
	var ed: Node = m.get("map_editor"); ed.main = m
	var src: RefCounted = (load("res://world/map_data.gd") as GDScript).new(); src.call("load_file", "res://editor/maps/steam_shots.json")
	for oid: int in (src.get("objects") as Dictionary): ed.map.call("add", ((src.get("objects") as Dictionary)[oid] as Dictionary).duplicate(true))
	ed.set_active(true); await process_frame
	ed.bm_jump(ed.bookmarks()[idx - 1], true); ed.set_ui_hidden(true); await create_timer(4.0).timeout
	var items: Array = []
	for n in m.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		if gi.is_visible_in_tree() and (gi.global_transform * gi.get_aabb()).size.length() < 150.0: items.append(n)
	print("BIS items ", items.size())
	var base := await _shot(box)
	var cand := items
	while cand.size() > 1:
		var half := cand.slice(0, cand.size() / 2)
		for n in half: (n as GeometryInstance3D).visible = false
		var im := await _shot(box)
		for n in half: (n as GeometryInstance3D).visible = true
		var d := _diff(base, im)
		print("BIS ", cand.size(), " first-half diff ", d)
		cand = half if d > 20.0 else cand.slice(cand.size() / 2)
	for n in cand: print("BIS RESULT ", (n as Node).get_path(), " ", (n as GeometryInstance3D).get_class(), " ", (n as GeometryInstance3D).global_transform * (n as GeometryInstance3D).get_aabb())
	quit(0)
func _shot(box: Rect2i) -> Image:
	await create_timer(0.5).timeout; for i in 3: await process_frame
	return root.get_viewport().get_texture().get_image().get_region(box)
func _diff(a: Image, b: Image) -> float:
	var t := 0.0
	for y in a.get_height():
		for x in a.get_width(): t += absf(a.get_pixel(x, y).r - b.get_pixel(x, y).r) + absf(a.get_pixel(x, y).g - b.get_pixel(x, y).g) + absf(a.get_pixel(x, y).b - b.get_pixel(x, y).b)
	return t
