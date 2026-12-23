extends SceneTree
# Frames for QA's look review of zombie behaviour: hop over a 0.9 m barrier (side), queued attackers circling (top), deaths lying on the ground (side).
#   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --rendering-method gl_compatibility --path godot -s res://tests/behaviour_shot.gd -- /tmp/beh
var m: Node
var cam: Camera3D
var out := "/tmp/beh"
func _shot(name: String) -> void:
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img: img.save_png("%s_%s.png" % [out, name]); print("SHOT saved ", name)
func _zombie(at: Vector3) -> Node3D:
	var z := m.call("spawn_zombie_at", at, "chr.zombie.city.businessman_male_01") as Node3D
	z.set("hp", 1.0e9); z.rotation.y = 0.0
	return z
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out = args[0]
	m = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(m)
	while m.get("player") == null: await create_timer(0.5).timeout
	await create_timer(6.0).timeout
	var mu: Node = m.get("menu_ui")
	if mu != null and mu.has_method("_start"): mu.call("_start", false); await create_timer(1.0).timeout
	for n in root.find_children("*", "CanvasLayer", true, false): (n as CanvasLayer).visible = false
	var p := m.get("player") as Node3D
	for sq in (m.get("squad") as Array): sq.set("hold_fire", true); (sq as Node3D).global_position += Vector3(0, -50, 0)
	p.set("hp", 1.0e9); (m.get("zombies") as Array).map(func(z: Variant) -> void: if is_instance_valid(z): (z as Node3D).global_position += Vector3(0, -80, 0))
	cam = Camera3D.new(); root.add_child(cam); cam.current = true; cam.fov = 40.0
	# 1) hop: three zombies at 20/50/80 % of the hop over their own 0.9 m barrier, seen from the side
	var b := p.global_position + Vector3(0, 0, -30)
	var hop: Array = []
	for i in 3:
		var at := b + Vector3(i * 4.0, 0, 0)
		var wall := StaticBody3D.new(); wall.collision_layer = 1
		var cs := CollisionShape3D.new(); var box := BoxShape3D.new(); box.size = Vector3(0.4, 0.9, 1.6); cs.shape = box; wall.add_child(cs)
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = box.size; mi.mesh = bm; wall.add_child(mi); m.add_child(wall); wall.global_position = at + Vector3(0, 0.45, 0)
		var z := _zombie(at + Vector3(-1.0, 0.0, 0)); z.set_physics_process(false); z.call("_try_climb", Vector3(1, 0, 0))
		var k := [0.2, 0.5, 0.8][i] as float
		if (z.get("_climb_t") as float) > 0.0:
			var from := z.get("_climb_from") as Vector3; var to := z.get("_climb_to") as Vector3
			z.global_position = from.lerp(to, k) + Vector3(0, z.call("hop_height", k, z.get("_climb_arc") as float) as float, 0)
		else: print("SHOT hop did not start")
		hop.append(z)
	await create_timer(0.4).timeout
	cam.global_position = b + Vector3(0, 1.3, 14.0); cam.look_at(b + Vector3(0, 1.0, 3.0), Vector3.UP)
	cam.global_position = b + Vector3(4.0, 1.6, 12.0); cam.look_at(b + Vector3(4.0, 0.9, 0.0), Vector3.UP)
	await _shot("hop")
	for z: Node3D in hop: z.global_position += Vector3(0, -80, 0)
	# 2) queue: six zombies after the player, after a few seconds, from above
	for i in 6: _zombie(p.global_position + Vector3(cos(i) * 4.0, 0.0, sin(i) * 4.0))
	await create_timer(5.0).timeout
	cam.global_position = p.global_position + Vector3(0, 9.0, 0.1); cam.look_at(p.global_position, Vector3.FORWARD)
	await _shot("queue")
	for z in (m.get("zombies") as Array):
		if not is_instance_valid(z) or (z as Node3D).global_position.y < -10.0: continue
		var zz := z as Node3D; var sk := zz.get("skeleton") as Skeleton3D
		var flat := func(v: Vector3) -> float: return Vector2(v.x - p.global_position.x, v.z - p.global_position.z).length()
		var feet: Array = []
		for bn: String in ["Ankle_L", "Ankle_R", "Hips"]:
			var bp := sk.global_transform * sk.get_bone_global_pose(sk.find_bone(bn)).origin
			feet.append(snappedf(flat.call(bp) as float, 0.01))
			var mi := MeshInstance3D.new(); var bm := CylinderMesh.new(); bm.top_radius = 0.07; bm.bottom_radius = 0.07; bm.height = 0.02; mi.mesh = bm
			var mt := StandardMaterial3D.new(); mt.albedo_color = Color.RED if bn != "Hips" else Color.BLUE; mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mi.material_override = mt
			m.add_child(mi); mi.global_position = Vector3(bp.x, p.global_position.y + 0.03, bp.z)
		print("SHOT dist root ", snappedf(flat.call(zz.global_position) as float, 0.01), " feet/hips ", feet, " state ", zz.get("state"))
	paused = true
	cam.global_position = p.global_position + Vector3(0, 1.0, 6.0); cam.look_at(p.global_position + Vector3(0, 0.8, 0), Vector3.UP)
	await _shot("queue_side")
	cam.global_position = p.global_position + Vector3(6.0, 1.0, 0.0); cam.look_at(p.global_position + Vector3(0, 0.8, 0), Vector3.UP)
	await _shot("queue_side2")
	paused = false
	for z in (m.get("zombies") as Array): if is_instance_valid(z): (z as Node3D).global_position += Vector3(0, -80, 0)
	# 3) deaths: shot from front, back, right, left, plus both headshots; lying, low side view
	var d := p.global_position + Vector3(20, 0, -10)
	var rows := [[Vector3(0, 0, 1), "torso"], [Vector3(0, 0, -1), "torso"], [Vector3(-1, 0, 0), "torso"], [Vector3(1, 0, 0), "torso"], [Vector3(0, 0, 1), "head"], [Vector3(0, 0, -1), "head"]]
	for i in rows.size():
		var z := _zombie(d + Vector3((i % 3) * 3.0, 0.0, (i / 3) * 3.5))
		await create_timer(0.1).timeout
		var sd := rows[i][0] as Vector3                               # red post = the shooter, red bar = the bullet's path toward the body
		for mk: Array in [[Vector3(0.15, 1.2, 0.15), z.global_position - sd * 1.6 + Vector3(0, 0.6, 0)], [Vector3(0.06, 0.06, 0.06) + sd.abs() * 0.7, z.global_position - sd * 1.1 + Vector3(0, 0.05, 0)]]:
			var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = mk[0]; mi.mesh = bm
			var mt := StandardMaterial3D.new(); mt.albedo_color = Color.RED; mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mi.material_override = mt
			m.add_child(mi); mi.global_position = mk[1]
		z.set("_shot_dir", rows[i][0]); z.set("last_zone", StringName(rows[i][1])); z.call("die")
		print("SHOT death ", i, " ", (z.get("anim") as AnimationPlayer).current_animation)
	await create_timer(6.0).timeout
	cam.global_position = d + Vector3(3.0, 1.6, 11.0); cam.look_at(d + Vector3(3.0, 0.2, 1.5), Vector3.UP)
	await _shot("deaths_side")
	cam.global_position = d + Vector3(3.0, 9.0, 1.75); cam.look_at(d + Vector3(3.0, 0.0, 1.7), Vector3.FORWARD)
	await _shot("deaths_top")
	quit(0)
