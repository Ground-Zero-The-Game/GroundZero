extends SceneTree
# Stage-by-stage look sheets for the line tool: for each profile, the drag at 1/3, 2/3 and released (software GL; see line_shots.gd for the command).
#   xvfb-run -a -s "-screen 0 1600x900x24" godot --rendering-driver opengl3 --rendering-method gl_compatibility --path godot -s res://tests/line_stages.gd -- out_dir fence,barbed,jersey
var out := "/tmp/line_stages"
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
	var profs: Array = (args[1] if args.size() > 1 else "fence,barbed,jersey").split(",")
	DirAccess.make_dir_recursive_absolute(out)
	m = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(m)
	while m.get("player") == null: await create_timer(0.5).timeout
	var lv: Node = m.get("level")
	await create_timer(8.0).timeout
	var mu: Node = m.get("menu_ui")
	if mu != null and mu.has_method("_start"): mu.call("_start", false); await create_timer(1.0).timeout
	ed = m.get("map_editor"); ed.set_active(true); await process_frame
	var sp: Vector3 = lv.player_start(); var lt = ed.lt
	var tid: int = ed.new_terrain_cell(Vector3(sp.x + 200.0, 0, sp.z + 200.0)); var cp: Vector3 = ed.map.pos_of(tid)    # open flat ground, no street clutter
	var k := 0
	for pr: String in profs:
		lt.profile = pr; lt.courses = 0
		var z0 := cp.z - 40.0 + k * 40.0; var x0 := cp.x - 10.0; k += 1       # rows far apart so nothing of the other rows is in view
		var pts: Array = []
		for i in 41: pts.append(Vector3(x0 + i * 0.5, 0.0, z0 + sin(i * 0.2) * 2.0))
		lt.press(ed, pts[0], false)
		for i in range(1, 41):
			lt.move(ed, pts[i])
			if i == 14 or i == 28:
				await shot("%s_stage%d" % [pr, 1 if i == 14 else 2], Vector3(x0 + 3, 3.5, z0 - 8), Vector3(x0 + i * 0.4, 0.5, z0))
		lt.release(ed, pts[40])
		for i in 4: await process_frame
		await shot("%s_stage3_done" % pr, Vector3(x0 + 8, 3.5, z0 - 10), Vector3(x0 + 10, 0.5, z0))
	print("LINE STAGES DONE ", out)
	quit(0)
