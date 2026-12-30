extends SceneTree
# Menu thread: renders the home menu from several framings into docs/shots/menu-sheet-*.png (design pass / QA sheet).
#   xvfb-run -a godot --rendering-driver opengl3 --path godot -s res://tests/menu_sheet.gd
func _initialize() -> void:
	var mu = load("res://ui/menu.gd").new(); root.add_child(mu)
	for i in 4: await process_frame
	mu.loaded()
	var g = mu.globe
	var shots := [["home-america", -1.3, 0.15, 0.0], ["home-africa", 0.35, -0.1, 0.0], ["home-asia", 1.9, 0.1, 0.0], ["home-night", 0.35, -0.1, 2.6], ["home-storm", 0.5, -0.25, 0.0], ["home-storm2", -1.1, 0.3, 0.0]]
	for sh in shots:
		g._lon = sh[1]; g._lat = sh[2]; g._sun_a = sh[3]; g._idle = -100.0; g._dirty = true; g.tick(0.001); mu._process(0.0); g._hover = 0
		await process_frame; await process_frame
		root.get_texture().get_image().save_png("res://../docs/shots/menu-sheet-%s.png" % sh[0])
	g._idle = 10.0
	g._lon = 0.15; g._lat = 0.35; g._sun_a = 0.0
	g.go_region("sahel")
	for i in 40: g.tick(0.05)
	mu._process(0.0)
	await process_frame; await process_frame
	root.get_texture().get_image().save_png("res://../docs/shots/menu-sheet-region-sahel.png")
	g.back(); for i in 40: g.tick(0.05)
	g._lon = -1.3; g._lat = 0.15; g._sun_a = 0.0; g._idle = -100.0; g._dirty = true; g.set_clean(true); mu._left.visible = false; g.tick(0.001)
	await process_frame; await process_frame
	root.get_texture().get_image().save_png("res://../docs/shots/menu-sheet-capture-clean.png")
	g.set_clean(false); mu._left.visible = true; mu._left.modulate.a = 1.0
	g._lon = -1.6; g._lat = 0.45; g._dirty = true; g.go_region("midwest")
	for i in 40: g.tick(0.05)
	mu._process(0.0); await process_frame; await process_frame
	root.get_texture().get_image().save_png("res://../docs/shots/menu-sheet-region-midwest.png")
	g.back()
	for i in 40: g.tick(0.05)
	mu._process(0.0); mu._show_page(mu._credits_box)
	await process_frame; await process_frame
	root.get_texture().get_image().save_png("res://../docs/shots/menu-sheet-credits.png")
	print("SHEET done"); quit(0)
