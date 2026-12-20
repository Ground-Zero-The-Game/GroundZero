extends SceneTree
# Palette-only screenshots of the map editor (Editor Polish). Same recipe as editor_shots.gd.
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
	var pal: Node = ed._pal
	await shot("palette_buildings", Vector3(0, 40, 60), Vector3(0, 0, 0), false)
	pal._tab_btns["Props"].button_pressed = true; pal.cat = "Props"; pal.fill()
	for i in 20: await process_frame
	await create_timer(4.0).timeout
	await shot("palette_props", Vector3(0, 40, 60), Vector3(0, 0, 0), false)
	pal._search.text = "police"; pal.fill()
	await create_timer(3.0).timeout
	await shot("palette_search", Vector3(0, 40, 60), Vector3(0, 0, 0), false)
	print("PALETTE SHOTS DONE ", out)
	quit(0)
