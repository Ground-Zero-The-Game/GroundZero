extends SceneTree
# Contact sheet frames of the heavy hit reactions for QA: columns standing, gut, from left, from right, each at the clip's strongest moment.
# Writes <out>_front.png, _side.png, _back.png.
#   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --rendering-method gl_compatibility --path godot -s res://tests/hit_shot.gd -- /tmp/hits
func _peak(an: Animation) -> float:                   # time when Spine_02 is furthest from its first pose
	for i in an.get_track_count():
		if an.track_get_type(i) != Animation.TYPE_ROTATION_3D or not str(an.track_get_path(i)).ends_with("Spine_02"): continue
		var q0 := an.track_get_key_value(i, 0) as Quaternion; var mx := 0.0; var t := 0.0
		for k in an.track_get_key_count(i):
			var d := q0.angle_to(an.track_get_key_value(i, k) as Quaternion)
			if d > mx: mx = d; t = an.track_get_key_time(i, k)
		return t
	return 0.0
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
	for z in (m.get("zombies") as Array): if is_instance_valid(z): (z as Node3D).global_position += Vector3(0, -80, 0)
	var base := p.global_position + Vector3(0, 0, -30)
	var clips := ["", "Melee_Standing_React_Large_Gut", "Melee_Standing_React_Large_From_Left", "Melee_Standing_React_Large_From_Right"]
	for c in 4:
		var z := m.call("spawn_zombie_at", base + Vector3(-3.0 + c * 2.0, 0, 0), "chr.zombie.city.businessman_male_01") as Node3D
		z.set("hp", 1.0e9); z.set_physics_process(false); z.set_process(false); z.rotation.y = PI
		var a := z.get("anim") as AnimationPlayer
		var pose := z.get("pose") as SkeletonModifier3D
		pose.set("hunch", 0.45); pose.set("lean", 0.0); pose.set("head_roll", 0.0); pose.set("head_pitch", 0.0)     # the same posture for all four
		(z.get("arms") as SkeletonModifier3D).active = false
		if clips[c] == "": a.stop(); a.play("Sway_Drunk_Loop"); a.seek(0.2, true); a.advance(0.0)
		else:
			pose.influence = (z.get("stats") as Resource).get("hit_pose_share") as float
			a.stop(); a.play(clips[c] as String); a.seek(_peak(a.get_animation(clips[c] as String)), true); a.advance(0.0)
		var sk := z.get("skeleton") as Skeleton3D
		sk.advance(0.0)
	var cam := Camera3D.new(); root.add_child(cam); cam.current = true; cam.fov = 30.0
	for v in [["front", 0.0], ["side", 90.0], ["back", 180.0]]:
		var zs := (m.get("zombies") as Array).filter(func(z: Variant) -> bool: return is_instance_valid(z) and (z as Node3D).global_position.y > -10.0)
		if v[1] == 90.0:                                  # side view: line them up along z so none hides another
			for i in zs.size(): (zs[i] as Node3D).global_position = base + Vector3(0, 0, -3.0 + i * 2.0)
		elif v[1] == 180.0:
			for i in zs.size(): (zs[i] as Node3D).global_position = base + Vector3(-3.0 + i * 2.0, 0, 0)
		var dir := Vector3(0, 0, 1).rotated(Vector3.UP, deg_to_rad(v[1] as float))
		cam.global_position = base + dir * 14.0 + Vector3(0, 1.8, 0); cam.look_at(base + Vector3(0, 0.9, 0), Vector3.UP)
		for i in 12: await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		if img: img.save_png("%s_%s.png" % [out, v[0]]); print("SHOT saved ", v[0])
	quit(0)
