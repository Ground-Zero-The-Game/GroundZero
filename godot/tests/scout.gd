extends SceneTree
# Scout: top-down shots of the city at three zoom levels (software render), to pick bookmark spots.
func _init() -> void:
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(m)
	while m.get("player") == null: await create_timer(0.5).timeout
	await create_timer(6.0).timeout
	var mu: Node = m.get("menu_ui")
	if mu != null and mu.has_method("_start"): mu.call("_start", false); await create_timer(1.0).timeout
	var ed: Node = m.get("map_editor"); ed.main = m; ed.set_active(true); await process_frame
	for spec: Array in [["wide", Vector3(0, 520, 1), 0.0], ["c1", Vector3(-110, 190, -110), 0.0], ["c2", Vector3(110, 190, 110), 0.0]]:
		ed.cam.global_position = spec[1]; ed.cam.look_at(Vector3(spec[1].x, 0, spec[1].z - 1.0)); ed._yaw = ed.cam.rotation.y; ed._pitch = ed.cam.rotation.x
		ed.set_ui_hidden(true); await create_timer(4.0).timeout; await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/scout_%s.png" % spec[0]); print("SCOUT ", spec[0]); ed.set_ui_hidden(false)
	quit(0)
