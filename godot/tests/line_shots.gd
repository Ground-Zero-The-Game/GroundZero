extends SceneTree
# Self-check screenshots of the map editor (software render, no GPU needed):
#   xvfb-run -a -s "-screen 0 1600x900x24" godot --rendering-driver opengl3 --rendering-method gl_compatibility --path godot -s res://tests/editor_shots.gd -- out_dir
# Line tool shots (sandbag, jersey, wire, slope). Based on editor_shots.gd. Takes: road tiles (top-down and low), a moved mountain landmark (before / after), a placed region plate, the editor UI.
# Uses the real game (main.tscn); looks are the compatibility renderer's, not the game's final look.
var out := "/tmp/line_shots"
var m: Node
var ed: Node

func shot(name: String, pos: Vector3, look_at: Vector3, hide_ui: bool = true) -> void:
	ed.cam.global_position = pos
	ed.cam.look_at(look_at, Vector3.UP if absf((look_at - pos).normalized().y) < 0.99 else Vector3(0, 0, -1))
	ed._yaw = ed.cam.rotation.y; ed._pitch = ed.cam.rotation.x
	if hide_ui: ed.set_ui_hidden(true)
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img: img.save_png("%s/%s.png" % [out, name]); print("SHOT saved ", name)
	if hide_ui: ed.set_ui_hidden(false)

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
	var sp: Vector3 = lv.player_start(); var x := sp.x; var z := sp.z + 22.0
	var lt = ed.lt
	for k in 3:                                                   # three structures side by side: sandbag, jersey, wire
		lt.profile = ["sandbag", "jersey", "wire"][k]; lt.courses = 0
		var zz := z + k * 7.0
		lt.press(ed, Vector3(x - 8, sp.y, zz), false)
		for i in range(1, 33): lt.move(ed, Vector3(x - 8 + i * 0.5, sp.y, zz + sin(i * 0.25) * 1.2))
		lt.release(ed, Vector3(x + 8, sp.y, zz))
	lt.profile = "sandbag"
	var ref := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.5, 1.8, 0.3); ref.mesh = bm; ref.position = Vector3(x - 9.5, sp.y + 0.9, z + 1.5); ed.add_child(ref)   # a 1.8 m person-sized box
	for i in 6: await process_frame
	await shot("line_top", Vector3(x, 60, z + 7), Vector3(x, 0, z + 7))
	await shot("line_three_quarter", Vector3(x - 12, 4.5, z - 6), Vector3(x - 4, 0.3, z + 1))
	await shot("line_close_sandbag", Vector3(x - 3, 1.6, z - 3.5), Vector3(x - 3, 0.2, z))
	await shot("line_low_side", Vector3(x, 1.0, z - 5), Vector3(x, 0.5, z + 14))
	var tx := sp.x + 200.0; var tz := sp.z + 200.0                   # a terrain cell away from the street, then a zig-zag trench across it
	var tid: int = ed.new_terrain_cell(Vector3(tx, 0, tz)); var cp: Vector3 = ed.map.pos_of(tid)
	lt.commit(ed, [[cp.x - 18.0, cp.z - 4.0], [cp.x - 6.0, cp.z + 2.0], [cp.x + 6.0, cp.z - 2.0], [cp.x + 18.0, cp.z + 4.0]], 0, 0.0, "trench")
	for i in 8: await process_frame
	var tn: Node = ed.world_map._nodes.get(tid) if ed.world_map != null else null
	var mn := 9.0
	for ch in (tn.get_children() if tn else []): if ch is MeshInstance3D and (ch as MeshInstance3D).mesh: mn = minf(mn, (ch as MeshInstance3D).get_aabb().position.y)
	print("SHOT terrain node ", tn, " mesh min y ", mn, " heights min ", (ed.map.objects[tid]["extra"]["heights"] as Array).min())
	await shot("trench_top", Vector3(cp.x, 45, cp.z), Vector3(cp.x, 0, cp.z))
	await shot("trench_angle", Vector3(cp.x - 14, 4.5, cp.z - 9), Vector3(cp.x - 4, -0.6, cp.z + 1))
	await shot("trench_inside", Vector3(cp.x - 15, 1.0, cp.z - 3.0), Vector3(cp.x - 4, 0.0, cp.z + 1))
	print("LINE SHOTS DONE ", out)
	quit(0)
