extends SceneTree
# Biome brush before/after shots (software render, no GPU needed):
#   xvfb-run -a -s "-screen 0 1600x900x24" godot --rendering-driver opengl3 --rendering-method gl_compatibility --path godot -s res://tests/biome_shots.gd -- out_dir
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
	await create_timer(8.0).timeout
	var mu: Node = m.get("menu_ui")
	if mu != null and mu.has_method("_start"): mu.call("_start", false); await create_timer(1.0).timeout
	ed = m.get("map_editor"); ed.set_active(true); await process_frame
	var c := Vector3(1200, 0, 1200)
	for dx in 3: for dz in 2: ed.place_land("grass", Vector3(c.x - 192 + dx * 128 + 10, 0, c.z - 128 + dz * 128 + 10))
	await create_timer(2.0).timeout
	var hid: int = ed.terrain_cell_at(c.x + 64, c.z - 64)                   # a gentle hill on the right-hand cell
	if hid > 0:
		var hp: Vector3 = ed.map.pos_of(hid); ed.tb_mode = "raise"; ed.tb_radius = 30.0; ed.tb_strength = 1.5
		ed._stroke_begin(Vector3(hp.x, 0, hp.z)); for k in 8: ed._stroke_dab(Vector3(hp.x + k * 3.0, 0, hp.z), false)
		ed._stroke_end()
	await create_timer(2.0).timeout
	ed.bb_radius = 26.0
	var views := {"a": [Vector3(c.x - 10, 45, c.z + 95), Vector3(c.x - 10, 0, c.z)], "b": [Vector3(c.x + 90, 30, c.z + 70), Vector3(c.x - 10, 0, c.z)], "c": [Vector3(c.x - 10, 150, c.z + 1), Vector3(c.x - 10, 0, c.z)], "d": [Vector3(c.x - 55, 14, c.z + 30), Vector3(c.x - 55, 3, c.z - 10)]}
	for v: String in views: await shot("biome_before_" + v, views[v][0], views[v][1])
	var recipes: Array = ed.BBrush.recipes()
	for ri in recipes.size():
		ed.bb_recipe = recipes[ri]
		var o := Vector3(c.x - 70 + ri * 110.0, 0, c.z)
		ed._bb_begin(o, false)
		for k in 5: ed._bb_dab(o + Vector3(k * 14.0 - 28.0, 0, sin(k * 1.3) * 10.0))
		ed._bb_end()
		var lab := Label3D.new(); lab.text = recipes[ri]; lab.font_size = 96; lab.pixel_size = 0.12; lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED; lab.no_depth_test = true; lab.position = o + Vector3(0, 22, 20); ed.root.add_child(lab)
	await create_timer(3.0).timeout
	for v: String in views: await shot("biome_discs_" + v, views[v][0], views[v][1])
	ed.set_biome_preview(true)
	await create_timer(3.0).timeout
	for v: String in views: await shot("biome_after_" + v, views[v][0], views[v][1])
	print("BIOME SHOTS DONE ", out)
	quit(0)
