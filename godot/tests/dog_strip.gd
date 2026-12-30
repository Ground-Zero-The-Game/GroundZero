extends SceneTree
# Close side-view strips for QA, one per animal: idle, gallop mid-stride, bite apex, dead. Writes <out>_zombie_dog.png and _wolf.png.
#   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --rendering-method gl_compatibility --path godot -s res://tests/dog_strip.gd -- /tmp/dstrip
func _init() -> void:
	var out := "/tmp/dstrip"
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
	var cam := Camera3D.new(); root.add_child(cam); cam.current = true; cam.fov = 30.0
	for kk: String in ["zombie_dog", "wolf"]:
		var all: Array = []
		var shots := [["Idle", 0.4], ["Gallop", -1.0], ["Attack", -1.0], ["Death", 0.98]]
		for c in 4:
			var d := Dog.new() as CharacterBody3D
			m.add_child(d); d.global_position = base + Vector3(-3.0 + c * 2.0, 0.0, 0.0); d.call("setup", m, kk)
			d.set_physics_process(false); d.rotation.y = PI / 2.0                  # side on to the camera
			var a := d.get("anim") as AnimationPlayer; var clip := shots[c][0] as String
			var an := a.get_animation(clip); var at := (shots[c][1] as float) * an.length
			if (shots[c][1] as float) < 0.0: at = _apex(d, a, clip)
			a.stop(); a.play(clip); a.seek(at, true); a.pause(); all.append(d)
		cam.global_position = base + Vector3(0.0, 0.8, 11.0); cam.look_at(base + Vector3(0.0, 0.55, 0.0), Vector3.UP)
		for i in 12: await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		if img: img.save_png("%s_%s.png" % [out, kk]); print("SHOT saved ", kk)
		for d in all: (d as Node).free()
	quit(0)

# The most telling moment of a clip: gallop = the feet furthest apart front to back, attack = the head furthest forward.
func _apex(d: Node3D, a: AnimationPlayer, clip: String) -> float:
	var sk := d.find_child("Skeleton3D", true, false) as Skeleton3D
	var best := 0.0; var bv := -1e9; var an := a.get_animation(clip)
	for i in 25:
		var t := an.length * i / 25.0
		a.stop(); a.play(clip); a.seek(t, true); sk.force_update_all_bone_transforms()
		var lo := 1e9; var hi := -1e9; var head := -1e9
		for b in sk.get_bone_count():
			var z := -d.to_local(sk.global_transform * sk.get_bone_global_pose(b).origin).z          # forward is -Z
			lo = minf(lo, z); hi = maxf(hi, z)
			if sk.get_bone_name(b) == "Head": head = z
		var v := hi - lo if clip == "Gallop" else head
		if v > bv: bv = v; best = t
	print("SHOT apex ", clip, " t ", best, " of ", an.length, " score ", bv)
	return best
