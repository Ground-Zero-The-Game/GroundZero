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
	# 3. placed regions: the real content must be there (outline instead of a solid plate once loaded)
	var city_id: int = ed.place("wr.apocalypse", Vector3(1400, 0, 0))
	var town_id: int = ed.place("wr.town", Vector3(0, 0, -1100))
	var w := 0.0
	while w < 150.0 and (ed.regions.state.get(city_id, "") == "loading" or ed.regions.state.get(town_id, "") == "loading"): await create_timer(1.0).timeout; w += 1.0
	print("SHOT regions: city=", ed.regions.state.get(city_id, "?"), " town=", ed.regions.state.get(town_id, "?"), " after ", w, " s")
	await shot("region_city", Vector3(1400, 520, 330), Vector3(1400, 0, 0))
	await shot("region_town", Vector3(0, 380, -900), Vector3(0, 0, -1100))
	# 4. land tiles + a hill painted on them
	for dx in [0, 1]:
		for dz in [0, 1]: ed.place_land(["grass", "dirt", "sand", "rock"][dx * 2 + dz], Vector3(-1500 + dx * 128 + 10, 0, 1500 + dz * 128 + 10))
	await create_timer(1.5).timeout
	var lc: int = ed.terrain_cell_at(-1500 + 64, 1500 + 64)
	if lc > 0:
		ed.tb_mode = "raise"; ed.tb_radius = 30.0; ed.tb_strength = 6.0
		var lp: Vector3 = ed.map.pos_of(lc)
		ed._stroke_begin(Vector3(lp.x + 20, 0, lp.z)); await create_timer(0.3).timeout; ed._stroke_dab(Vector3(lp.x + 24, 0, lp.z + 4), false); ed._stroke_end()
	await create_timer(1.0).timeout
	await shot("land_tiles", Vector3(-1372, 260, 1700), Vector3(-1372, 0, 1564))
	# 5. the editor UI with the Land palette open
	ed._cat.select(6); ed._fill_list()
	await shot("editor_ui", Vector3(0, 40, 60), Vector3(0, 0, 0), false)
	print("EDITOR SHOTS DONE ", out)
	quit(0)
