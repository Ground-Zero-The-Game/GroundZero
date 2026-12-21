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
	# 1. painted ground: four land tiles side by side, ground layers painted across them, a hill on one
	var base_x := -1500.0; var base_z := 1500.0
	for dx in 3: ed.place_land("grass", Vector3(base_x + dx * 128 + 10, 0, base_z + 10))
	await create_timer(1.5).timeout
	ed.tb_radius = 22.0; ed.tb_strength = 1.0
	for spec: Array in [["dirt", 0, 40.0, 64.0], ["sand", 1, 64.0, 40.0], ["rock", 2, 80.0, 70.0]]:
		var cid: int = ed.terrain_cell_at(base_x + int(spec[1]) * 128 + 64, base_z + 64)
		if cid == 0: continue
		var cp: Vector3 = ed.map.pos_of(cid)
		ed.tb_mode = "paint"; ed.tb_layer = spec[0]
		ed._stroke_begin(Vector3(cp.x - 64 + float(spec[2]), 0, cp.z - 64 + float(spec[3])))
		for k in 6: ed._stroke_dab(Vector3(cp.x - 64 + float(spec[2]) + k * 5.0, 0, cp.z - 64 + float(spec[3]) + k * 2.0), false)
		ed._stroke_end()
	var mid: int = ed.terrain_cell_at(base_x + 128 + 64, base_z + 64)
	if mid > 0:
		var mp2: Vector3 = ed.map.pos_of(mid); ed.tb_mode = "raise"; ed.tb_radius = 26.0; ed.tb_strength = 2.0
		ed._stroke_begin(Vector3(mp2.x, 0, mp2.z)); for k in 6: ed._stroke_dab(Vector3(mp2.x + k * 2.0, 0, mp2.z), false)
		ed._stroke_end()
	await create_timer(1.5).timeout
	await shot("land_painted", Vector3(base_x + 192, 190, base_z + 190), Vector3(base_x + 192, 0, base_z + 64))
	# 3. placed regions: the real content must be there (outline instead of a solid plate once loaded)
	var city_id: int = ed.place("wr.apocalypse", Vector3(1400, 0, 0))
	var town_id: int = ed.place("wr.town", Vector3(0, 0, -1100))
	var w := 0.0
	while w < 150.0 and (ed.regions.state.get(city_id, "") == "loading" or ed.regions.state.get(town_id, "") == "loading"): await create_timer(1.0).timeout; w += 1.0
	print("SHOT regions: city=", ed.regions.state.get(city_id, "?"), " town=", ed.regions.state.get(town_id, "?"), " after ", w, " s")
	await shot("region_city", Vector3(1400, 520, 330), Vector3(1400, 0, 0))
	await shot("region_town", Vector3(0, 380, -900), Vector3(0, 0, -1100))
	# 5. the editor UI with the Land palette open
	ed._cat.select(6); ed._fill_list()
	await shot("editor_ui", Vector3(0, 40, 60), Vector3(0, 0, 0), false)
	print("EDITOR SHOTS DONE ", out)
	quit(0)
