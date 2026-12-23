extends SceneTree
# Trench close-ups: cross view, 10 m top-down, end cap, along the floor (software GL; see line_shots.gd for the command).
#   xvfb-run -a -s "-screen 0 1600x900x24" godot --rendering-driver opengl3 --rendering-method gl_compatibility --path godot -s res://tests/trench_shots.gd -- out_dir
var out := "/tmp/trench_shots"
var m: Node
var ed: Node

func shot(name: String, pos: Vector3, look_at: Vector3) -> void:
	ed.cam.global_position = pos; ed.cam.look_at(look_at, Vector3.UP)
	ed._yaw = ed.cam.rotation.y; ed._pitch = ed.cam.rotation.x
	ed.set_ui_hidden(true)
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img: img.save_png("%s/%s.png" % [out, name]); print("SHOT saved ", name)
	ed.set_ui_hidden(false)

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	m = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(m)
	while m.get("player") == null: await create_timer(0.5).timeout
	var lv: Node = m.get("level")
	await create_timer(8.0).timeout
	var mu: Node = m.get("menu_ui")
	if mu != null and mu.has_method("_start"): mu.call("_start", false); await create_timer(1.0).timeout
	ed = m.get("map_editor"); ed.set_active(true); await process_frame
	var sp: Vector3 = lv.player_start()
	var tid: int = ed.new_terrain_cell(Vector3(sp.x + 200.0, 0, sp.z + 200.0)); var cp: Vector3 = ed.map.pos_of(tid)
	ed.lt.commit(ed, [[cp.x - 12.0, cp.z], [cp.x + 12.0, cp.z]], 0, 0.0, "trench")
	if ed._path_mi: ed._path_mi.visible = false                         # hide the yellow guide lines
	if ed._lines: ed._lines.visible = false
	for i in 8: await process_frame
	await shot("cross", Vector3(cp.x, 2.2, cp.z - 4.5), Vector3(cp.x, -0.4, cp.z))
	await shot("top_10m", Vector3(cp.x - 6, 10, cp.z + 0.01), Vector3(cp.x - 6, 0, cp.z))
	await shot("end_cap", Vector3(cp.x + 16, 3.0, cp.z - 3.0), Vector3(cp.x + 12, -0.3, cp.z))
	await shot("along", Vector3(cp.x - 14, 1.8, cp.z), Vector3(cp.x + 4, -0.8, cp.z))
	await shot("wall_close", Vector3(cp.x, 1.2, cp.z - 2.2), Vector3(cp.x, 0.2, cp.z - 0.9))
	print("TRENCH SHOTS DONE ", out)
	quit(0)
