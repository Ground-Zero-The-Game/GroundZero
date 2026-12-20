extends SceneTree
# Menu thread: renders the full home menu (words + globe) to docs/shots. Run under xvfb with a software renderer:
#   xvfb-run -a godot --rendering-driver opengl3 --path godot -s res://tests/menu_shot.gd
func _initialize() -> void:
	var mu = load("res://ui/menu.gd").new(); root.add_child(mu)
	for i in 4: await process_frame
	mu.loaded()
	var g = mu.globe
	for i in 20: g.tick(0.1)
	g._sun_a = 0.0; g.tick(0.001); mu._process(0.0)
	await process_frame; await process_frame
	root.get_texture().get_image().save_png("res://../docs/shots/menu-home.png")
	g.go_region("midwest")
	for i in 40: g.tick(0.05)
	mu._process(0.0)
	await process_frame; await process_frame
	root.get_texture().get_image().save_png("res://../docs/shots/menu-region.png")
	print("MENU SHOTS done"); quit(0)
