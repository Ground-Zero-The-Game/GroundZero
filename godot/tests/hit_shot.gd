extends SceneTree
# Contact sheet frames of the heavy hit reactions for QA: columns gut, from left, from right; rows are moments in the clip. Front and side views.
#   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --rendering-method gl_compatibility --path godot -s res://tests/hit_shot.gd -- /tmp/hits
func _init() -> void:
	var out := "/tmp/hits"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out = args[0]
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(m)
	while m.get("player") == null: await create_timer(0.5).timeout
	await create_timer(6.0).timeout
	var mu: Node = m.get("menu_ui")
	if mu != null and mu.has_method("_start"): mu.call("_start", false); await create_timer(1.0).timeout
	for n in root.find_children("*", "CanvasLayer", true, false): (n as CanvasLayer).visible = false
	var p := m.get("player") as Node3D
	for sq in (m.get("squad") as Array): sq.set("hold_fire", true); (sq as Node3D).global_position += Vector3(0, -50, 0)
	var base := p.global_position + Vector3(0, 0, -12)
	var clips := ["Melee_Standing_React_Large_Gut", "Melee_Standing_React_Large_From_Left", "Melee_Standing_React_Large_From_Right"]
	var times := [0.15, 0.45, 0.8]
	for r in 3:
		for c in 3:
			var z := m.call("spawn_zombie_at", base + Vector3(-2.4 + c * 2.4, 0, -r * 2.8), "chr.zombie.city.businessman_male_01") as Node3D
			z.set("hp", 1.0e9); z.set_physics_process(false); z.set_process(false); z.rotation.y = PI
			(z.get("arms") as SkeletonModifier3D).active = false      # as in a real hit (_react drops the arm reach)
			var a := z.get("anim") as AnimationPlayer
			a.play(clips[c] as String); a.seek(a.get_animation(clips[c] as String).length * (times[r] as float), true)
			(z.get("skeleton") as Skeleton3D).advance(0.0)
	var cam := Camera3D.new(); root.add_child(cam); cam.current = true; cam.fov = 40.0
	var centre := base + Vector3(0, 0.9, -2.8)
	for v in [["front", 0.0], ["side", 90.0]]:
		var dir := Vector3(0, 0, 1).rotated(Vector3.UP, deg_to_rad(v[1] as float))
		cam.global_position = centre + dir * 11.0 + Vector3(0, 4.0, 0); cam.look_at(centre, Vector3.UP)
		for i in 12: await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		if img: img.save_png("%s_%s.png" % [out, v[0]]); print("SHOT saved ", v[0])
	quit(0)
