extends SceneTree
# Contact sheet frames of the zombie dog and wolf for QA, next to a person for scale: standing, galloping, biting, dead. Writes <out>_front.png, _side.png.
#   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --rendering-method gl_compatibility --path godot -s res://tests/dog_shot.gd -- /tmp/dogs
func _init() -> void:
	var out := "/tmp/dogs"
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
	for z in (m.get("zombies") as Array): if is_instance_valid(z): (z as Node3D).global_position += Vector3(0, -80, 0)
	var base := p.global_position + Vector3(0, 0, -30)
	var Dog := load("res://enemies/dogs/dog.gd") as GDScript
	var clips := ["Idle", "Gallop", "Attack", "Death"]
	var kinds := ["zombie_dog", "wolf"]
	for r in 2:
		for c in 4:
			var d := Dog.new() as CharacterBody3D
			m.add_child(d); d.global_position = base + Vector3(-3.0 + c * 2.2, 0.0, -r * 2.4); d.call("setup", m, kinds[r])
			d.set_physics_process(false); d.rotation.y = PI - 0.9                       # three quarters toward the front camera
			var a := d.get("anim") as AnimationPlayer
			a.stop(); a.play(clips[c]); a.seek(a.get_animation(clips[c]).length * (0.98 if clips[c] == "Death" else 0.4), true); a.pause()
	var z := m.call("spawn_zombie_at", base + Vector3(-5.2, 0, -1.2), "chr.zombie.city.businessman_male_01") as Node3D
	z.set("hp", 1.0e9); z.set_physics_process(false); z.rotation.y = PI
	var cam := Camera3D.new(); root.add_child(cam); cam.current = true; cam.fov = 36.0
	for v in [["front", 0.0], ["side", 60.0]]:
		var dir := Vector3(0, 0, 1).rotated(Vector3.UP, deg_to_rad(v[1] as float))
		var centre := base + Vector3(-0.6, 0.6, -1.2)
		cam.global_position = centre + dir * 12.0 + Vector3(0, 3.0, 0); cam.look_at(centre, Vector3.UP)
		for i in 12: await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		if img: img.save_png("%s_%s.png" % [out, v[0]]); print("SHOT saved ", v[0])
	quit(0)
