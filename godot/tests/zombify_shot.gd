extends SceneTree
# One frame of the zombify layer for QA: the same outfit as a plain zombie, then zombified levels 0, 1, 2 (fresh, rotted, burnt).
#   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --rendering-method gl_compatibility --path godot -s res://tests/zombify_shot.gd -- out.png
func _init() -> void:
	var out := "/tmp/zombify.png"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out = args[0]
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(m)
	while m.get("player") == null: await create_timer(0.5).timeout
	await create_timer(6.0).timeout
	var mu: Node = m.get("menu_ui")
	if mu != null and mu.has_method("_start"): mu.call("_start", false); await create_timer(1.0).timeout
	var p := m.get("player") as Node3D
	for sq in (m.get("squad") as Array): sq.set("hold_fire", true)      # the squad would shoot the models
	var base := p.global_position + Vector3(0, 0, -6)
	var zs: Array = []
	for i in 4:
		var z := m.call("spawn_zombie_at", base + Vector3(-3.0 + i * 2.0, 0, 0), "chr.zombie.city.paramedic_female_01") as Node3D
		z.set("state", &"idle"); z.set("hp", 1.0e9); z.rotation.y = 0.0
		if i > 0: z.call("zombify", i - 1, 0.3 + 0.3 * i)
		zs.append(z)
	var cam := Camera3D.new(); root.add_child(cam); cam.current = true
	cam.global_position = base + Vector3(0, 1.6, -5.5); cam.look_at(base + Vector3(0, 1.0, 0), Vector3.UP); cam.global_position.y = 1.5
	for i in 30: await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img: img.save_png(out); print("SHOT saved ", out)
	quit(0)
