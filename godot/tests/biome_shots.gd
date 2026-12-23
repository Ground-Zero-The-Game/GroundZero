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
	ed.bb_recipe = "woodland"; ed.bb_radius = 24.0
	var views := {"a": [Vector3(c.x, 60, c.z + 65), c], "b": [Vector3(c.x + 90, 40, c.z + 40), c], "c": [Vector3(c.x, 105, c.z + 1), c]}
	for v: String in views: await shot("biome_before_" + v, views[v][0], views[v][1])
	ed._bb_begin(c + Vector3(-30, 0, 0), false)
	for k in 6: ed._bb_dab(c + Vector3(-30 + k * 14.0, 0, sin(k) * 8.0))
	ed._bb_end()
	await create_timer(1.0).timeout
	for v: String in views: await shot("biome_discs_" + v, views[v][0], views[v][1])
	ed.set_biome_preview(true)
	await create_timer(2.0).timeout
	for v: String in views: await shot("biome_after_" + v, views[v][0], views[v][1])
	print("BIOME SHOTS DONE ", out)
	quit(0)
