extends SceneTree
# Zone fields + legend shot (software render): xvfb-run ... --resolution 1280x720 -s res://tests/zone_shot.gd -- out.png
func _init() -> void:
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(m)
	while m.get("player") == null: await create_timer(0.5).timeout
	await create_timer(6.0).timeout
	var mu: Node = m.get("menu_ui")
	if mu != null and mu.has_method("_start"): mu.call("_start", false); await create_timer(1.0).timeout
	var ed: Node = m.get("map_editor"); ed.set_active(true); await process_frame
	for i in 3: ed.place_land("grass", Vector3(1900 + i * 128, 0, 2000))
	var o := Vector3(2000, 0, 2000)
	ed.tool = "zone"; ed.art = "zone.turf"; ed._zone_faction = "wolves"; ed._zone_pool = "oddballs"; ed._zone_surface = "sand"; ed._zone_value = 0.7
	ed.pts = [[o.x - 60, o.z - 30], [o.x + 60, o.z - 30], [o.x + 60, o.z + 40], [o.x - 60, o.z + 40]]; ed.finish_path()
	ed.art = "zone.density_high"; ed._zone_pool = ""; ed._zone_surface = "dirt"; ed._zone_value = 0.9
	ed.pts = [[o.x + 70, o.z - 10], [o.x + 150, o.z - 10], [o.x + 150, o.z + 50], [o.x + 70, o.z + 50]]; ed.finish_path()
	var zid := 0
	for id: int in ed.map.objects: if ed.map.objects[id]["kind"] == "zone": zid = id; break
	ed.set_tool("select"); ed.selected.clear(); ed.selected.append(zid); ed._refresh()
	ed.set_legend_shown(true)
	ed.cam.global_position = Vector3(o.x + 30, 150, o.z + 100); ed.cam.look_at(Vector3(o.x + 30, 0, o.z))
	ed._yaw = ed.cam.rotation.y; ed._pitch = ed.cam.rotation.x
	var wide: Array = []
	for c in ed._ui.find_children("*", "Control", true, false):
		var ms: Vector2 = (c as Control).get_combined_minimum_size()
		if ms.x > 200.0: wide.append([ms.x, str(c.get_class()), str(c.name), str(c.get("text")) if c.get("text") != null else ""])
	wide.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for w in wide.slice(0, 8): print("WIDE ", w)
	await create_timer(3.0).timeout
	await RenderingServer.frame_post_draw
	var args := OS.get_cmdline_user_args(); root.get_texture().get_image().save_png(args[0] if args.size() > 0 else "/tmp/zone.png"); print("ZONE SHOT saved")
	quit(0)
