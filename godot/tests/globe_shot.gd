extends SceneTree
# Menu thread: renders the globe home menu (home + region view) to docs/shots. Run under xvfb with a software renderer:
#   xvfb-run -a godot --rendering-driver opengl3 -s res://tests/globe_shot.gd
func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	var g = load("res://ui/globe.gd").new()
	var Th = load("res://ui/theme.gd")
	var c := Control.new(); c.set_anchors_preset(Control.PRESET_FULL_RECT); c.theme = Th.get_theme(); root.add_child(c); c.add_child(g)
	for i in 3: await process_frame
	print('SIZES ', root.size, c.size, g.size)
	c.size = Vector2(root.size); g.size = Vector2(root.size)
	await process_frame
	for i in 30: g.tick(0.1)
	g._sun_a = 0.3; g.tick(0.001)
	await process_frame; await process_frame
	root.get_texture().get_image().save_png("res://../docs/shots/globe-menu-home.png")
	g._sun_a = 2.9; g.tick(0.01); await process_frame; await process_frame
	root.get_texture().get_image().save_png("res://../docs/shots/globe-menu-night.png")
	g._sun_a = 0.0; g._lon = 1.0; g._lat = 0.5; g.tick(0.001); await process_frame; await process_frame
	root.get_texture().get_image().save_png("res://../docs/shots/globe-menu-eurasia.png")
	g._lon = -1.6; g._sun_a = 0.0
	g.go_region("midwest")
	for i in 40: g.tick(0.05)
	await process_frame; await process_frame
	root.get_texture().get_image().save_png("res://../docs/shots/globe-menu-region.png")
	print("SHOTS done"); quit(0)
