extends SceneTree
# Clean top-down of the police yard: a straight-down orthographic camera (no editor, no zone overlays, no fog), plus the screen position of each
# fence end and the gate so the frame can be marked. Args: out_dir  (run with GZ_MAP_FILE=res://editor/maps/launch_draft.json)
func _init() -> void:
	var out := OS.get_cmdline_user_args()[0]; DirAccess.make_dir_recursive_absolute(out)
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(m)
	while m.get("player") == null: await create_timer(0.5).timeout
	await create_timer(20.0).timeout
	var mu: Node = m.get("menu_ui")
	if mu != null and mu.has_method("_start"): mu.call("_start", false); await create_timer(1.0).timeout
	var ed: Node = m.get("map_editor")
	var mw: Node = ed.get("world_map"); (mw.get("stream") as Node).set("focus_override", Vector3(520, 0, -210))
	await create_timer(30.0).timeout
	(m.get("player") as Node3D).global_position = Vector3(520, 1, -150)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 90.0; cam.far = 400.0; m.add_child(cam)
	cam.global_position = Vector3(525, 90, -215); cam.rotation = Vector3(-PI / 2.0, 0, 0); cam.current = true
	var env := cam.get_world_3d().environment
	if env: env = env.duplicate(); env.fog_enabled = false; cam.environment = env
	for c: Node in root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	for i in 40: await process_frame
	cam.current = true
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/plan.png")
	for spec: Array in [["gate_w", Vector3(523.5, 0, -240)], ["gate_e", Vector3(531.0, 0, -240)], ["nw", Vector3(472, 0, -240)], ["ne", Vector3(581, 0, -240)], ["sw", Vector3(472, 0, -213)], ["se", Vector3(581, 0, -213)]]:
		print("PLAN ", spec[0], " ", cam.unproject_position(spec[1]))
	quit(0)
