extends SceneTree
# Contact sheet frames of the zombify layer for QA: the same outfits as a plain zombie, then zombified levels 0, 1, 2 (fresh, rotted, burnt),
# seen from the front, side and back. Writes <out>_front.png, <out>_side.png, <out>_back.png.
#   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --rendering-method gl_compatibility --path godot -s res://tests/zombify_shot.gd -- /tmp/zombify
const LOOKS := ["chr.zombie.city.paramedic_female_01", "chr.zombie.city.businessman_male_01", "chr.zombie.city.police_male_01"]
func _init() -> void:
	var out := "/tmp/zombify"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out = args[0]
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(m)
	while m.get("player") == null: await create_timer(0.5).timeout
	await create_timer(6.0).timeout
	var mu: Node = m.get("menu_ui")
	if mu != null and mu.has_method("_start"): mu.call("_start", false); await create_timer(1.0).timeout
	for n in root.find_children("*", "CanvasLayer", true, false): (n as CanvasLayer).visible = false          # no HUD in the frames
	var p := m.get("player") as Node3D
	for sq in (m.get("squad") as Array): sq.set("hold_fire", true); (sq as Node3D).global_position += Vector3(0, -50, 0)
	var base := p.global_position + Vector3(0, 0, -12)
	for r in 3:                                                   # rows: three outfits; columns: plain, fresh, rotted, burnt (blood grows to the right)
		for c in 4:
			var z := m.call("spawn_zombie_at", base + Vector3(-3.0 + c * 2.0, 0, -r * 2.6), LOOKS[r] as String) as Node3D
			z.set("hp", 1.0e9); z.set_physics_process(false); z.rotation.y = PI
			if c > 0: z.call("zombify", c - 1, 0.2 + 0.25 * c)
	var cam := Camera3D.new(); root.add_child(cam); cam.current = true; cam.fov = 40.0
	var centre := base + Vector3(0, 0.9, -2.6)
	for a in [["front", 0.0], ["side", 90.0], ["back", 180.0]]:
		var dir := Vector3(0, 0, 1).rotated(Vector3.UP, deg_to_rad(a[1] as float))
		cam.global_position = centre + dir * 11.0 + Vector3(0, 5.0, 0); cam.look_at(centre, Vector3.UP)
		for i in 12: await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		if img: img.save_png("%s_%s.png" % [out, a[0]]); print("SHOT saved ", a[0])
	quit(0)
