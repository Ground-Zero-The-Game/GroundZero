extends SceneTree
# Menu thread: the 4K store-page backdrop (the F10 capture view) -> docs/shots/store-globe-4k.png.
# Run with GZ_GLOBE_SUBDIV=7 for the finest mesh.
#   xvfb-run -a -s "-screen 0 3840x2160x24" godot --rendering-driver opengl3 --resolution 3840x2160 --path godot -s res://tests/menu_still.gd
func _initialize() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED; root.size = Vector2i(3840, 2160)      # 1:1 pixels, no canvas upscaling
	var mu = load("res://ui/menu.gd").new(); root.add_child(mu)
	for i in 4: await process_frame
	mu.loaded()
	var g = mu.globe
	g._vp.msaa_3d = Viewport.MSAA_4X
	for m in [g._planet._planet_mat, g._planet._cloud_mat]: m.set_shader_parameter("storm_gain", 1.45)     # storms a touch bolder for a still
	for m in [g._planet._planet_mat, g._planet._cloud_mat]: m.set_shader_parameter("storm_size", 1.5); m.set_shader_parameter("storm_a", Vector3(-0.222, -0.156, 0.962)); m.set_shader_parameter("storm_b", Vector3(-0.533, 0.500, 0.682))      # place two hurricanes where the framing shows them
	g._planet._cloud_mat.set_shader_parameter("amount", 1.25); g._planet.set_territory_colors([Color(0,0,0,0), Color(0,0,0,0), Color(0,0,0,0), Color(0,0,0,0), Color(0,0,0,0)])      # key art: no zone paint
	g._lon = float(OS.get_environment("GZ_LON")) if OS.has_environment("GZ_LON") else 0.55
	g._lat = float(OS.get_environment("GZ_LAT")) if OS.has_environment("GZ_LAT") else -0.12
	g._sun_a = 0.35; g._idle = -100.0; g.set_clean(true); mu._left.visible = false; g._dirty = true; g.tick(0.001)
	g._planet._planet_mat.set_shader_parameter("smooth_amt", 0.97); g.set_process(false)       # after the tick (which resets it), and no more ticks
	for i in 4: await process_frame
	var img := root.get_texture().get_image()
	img.save_png("res://../docs/shots/store-globe-4k.png")
	print("STILL ", img.get_size()); quit(0)
