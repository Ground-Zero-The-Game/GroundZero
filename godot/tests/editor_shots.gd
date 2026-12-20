extends SceneTree
# Self-check screenshots of the map editor (software render, no GPU needed):
#   xvfb-run -a -s "-screen 0 1600x900x24" godot --rendering-driver opengl3 --rendering-method gl_compatibility --path godot -s res://tests/editor_shots.gd -- out_dir
# Takes: road tiles (top-down and low), a moved mountain landmark (before / after), a placed region plate, the editor UI.
# Uses the real game (main.tscn); looks are the compatibility renderer's, not the game's final look.
var out := "/tmp/editor_shots"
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
	await create_timer(8.0).timeout                      # no wait for the navmesh bake: the shots do not need it (and software rendering is slow)
	var mu: Node = m.get("menu_ui")
	if mu != null and mu.has_method("_start"): mu.call("_start", false); await create_timer(1.0).timeout            # leave the main menu (it holds its own camera and the pause)
	ed = m.get("map_editor")
	ed.set_active(true)
	await process_frame
	print("SHOT editor active=", ed.active, " cam current=", ed.cam.current, " menu=", mu, " paused=", paused)
	# 1. road: 3 lanes, an L shape, laid by the real tool
	var sp: Vector3 = lv.player_start()                      # on land: next to the start street
	var rx := sp.x; var rz := sp.z + 22.0
	ed.tool = "road"; ed._road_lanes = 3; ed.pts = [[rx - 30.0, rz], [rx + 20.0, rz], [rx + 20.0, rz + 40.0]]; ed.finish_path()
	for i in 6: await process_frame
	await shot("road_topdown", Vector3(rx, 80, rz + 10), Vector3(rx, 0, rz + 10))
	await shot("road_low", Vector3(rx - 10, 22, rz - 24), Vector3(rx + 5, 0, rz + 10))
	# 2. a mountain landmark, before and after a move
	var mid := 0
	for id: int in ed.map.objects: if (ed.map.objects[id]["extra"] as Dictionary).get("geo", "") == "mountain": mid = id; break
	if mid > 0:
		var mp: Vector3 = ed.map.pos_of(mid)
		await shot("mountain_before", mp + Vector3(0, 60, 120), mp)
		ed.selected.clear(); ed.selected.append(mid); ed.move_selected(Vector3(0, 0, -150))
		for i in 4: await process_frame
		await shot("mountain_after", mp + Vector3(0, 60, 120), mp + Vector3(0, 0, -75))
	# 3. a placed region (the plate while it loads)
	var rid: int = ed.place("wr.forest_256", Vector3(1280, 0, 0))
	for i in 4: await process_frame
	print("SHOT region node: ", ed.nodes.get(rid), " vis=", (ed.nodes[rid] as Node3D).visible if ed.nodes.has(rid) else "-", " pos=", (ed.nodes[rid] as Node3D).global_position if ed.nodes.has(rid) else "-", " cam far=", ed.cam.far, " state=", ed.regions.state.get(rid, "?"))
	await shot("region_plate", Vector3(1280, 300, 350), Vector3(1280, 0, 0))
	# 4. the editor UI as the user sees it
	await shot("editor_ui", Vector3(0, 40, 60), Vector3(0, 0, 0), false)
	print("EDITOR SHOTS DONE ", out)
	quit(0)
