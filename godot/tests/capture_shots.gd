extends SceneTree
# Capture run: renders every camera bookmark of a map file to a numbered PNG (software renderer is fine, slow is ok).
#   xvfb-run -a -s "-screen 0 3840x2160x24" godot --rendering-driver opengl3 --rendering-method gl_compatibility --fixed-fps 30 --resolution 3840x2160 \
#     --path godot -s res://tests/capture_shots.gd -- <out_dir> [map_file=res://editor/maps/steam_shots.json] [only=3]
# Needs a display driver (not --headless). The game is paused (edit mode); hordes are spawned frozen mid-street. No UI, no cursor.
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "/tmp/steam_shots"
	var file: String = args[1] if args.size() > 1 and not args[1].begins_with("only=") else "res://editor/maps/steam_shots.json"
	var only := 0
	for a: String in args: if a.begins_with("only="): only = int(a.trim_prefix("only="))
	DirAccess.make_dir_recursive_absolute(out)
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(m)
	while m.get("player") == null: await create_timer(0.5).timeout
	await create_timer(6.0).timeout
	var mu: Node = m.get("menu_ui")
	if mu != null and mu.has_method("_start"): mu.call("_start", false); await create_timer(1.0).timeout
	var ed: Node = m.get("map_editor"); ed.main = m
	var src: RefCounted = (load("res://world/map_data.gd") as GDScript).new()
	if not src.call("load_file", file): print("CAPTURE no bookmarks file ", file); quit(1); return
	var ids: Array = []
	for oid: int in (src.get("objects") as Dictionary):
		var o: Dictionary = (src.get("objects") as Dictionary)[oid]
		ids.append(ed.map.call("add", o.duplicate(true)))                       # the bookmarks and the set dressing the file carries (sandbag lines...)
	ed.set_active(true); await process_frame
	# stills want the game's look: undo the editor's lite mode for particles (else no rain) and lamp lights; the environment stays lite
	for r: Array in (ed.get("_lite_saved") as Array):
		if is_instance_valid(r[0]) and not (r[0] is Environment): (r[0] as Object).set(r[1] as String, r[2])       # particles and lights; env stays lite (glow blows the sky out here)
	# stills can afford sharper shadows than the game: a bigger sun atlas and a soft filter
	if not OS.has_environment("GZ_FASTCAP"): RenderingServer.directional_shadow_atlas_set_size(8192, false)
	if not OS.has_environment("GZ_FASTCAP"): RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	if not OS.has_environment("GZ_FASTCAP"): RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	if not OS.has_environment("GZ_FASTCAP"): get_root().positional_shadow_atlas_size = 8192
	for sl: Node in m.find_children("*", "DirectionalLight3D", true, false):
		var dl := sl as DirectionalLight3D
		dl.shadow_bias = 0.2; dl.shadow_normal_bias = 4.0       # stills: low sun still ribbed the road at the game bias (4K); the game keeps its own
		if OS.has_environment("GZ_BIAS"): var kv := OS.get_environment("GZ_BIAS").split(","); dl.shadow_bias = float(kv[0]); dl.shadow_normal_bias = float(kv[1])
		print("CAPTURE sun ", dl.name, " shadows ", dl.shadow_enabled, " bias ", dl.shadow_bias, " normal ", dl.shadow_normal_bias, " dist ", dl.directional_shadow_max_distance, " mode ", dl.directional_shadow_mode)
	for rid: int in ed.map.objects: if ed.map.objects[rid]["kind"] == "world_region": print("CAPTURE region ", ed.map.objects[rid]["art"], " ", ed.map.pos_of(rid), " state ", ed.regions.state.get(rid, "?") if ed.regions != null else "-")
	var l: Array = ed.bookmarks(); var n := 0
	for id: int in l:
		n += 1
		if only > 0 and n != only: continue
		var zs: Array = (m.get("zombies") as Array).duplicate()
		ed.bm_jump(id, true); ed.set_ui_hidden(true)
		var env: Environment = ed.get_viewport().world_3d.environment if ed.get_viewport().world_3d != null else null
		if env == null: for we in m.find_children("*", "WorldEnvironment", true, false): env = (we as WorldEnvironment).environment; break
		var ev := float((ed.map.objects[id]["extra"] as Dictionary).get("ev", 0.0)); var adj0: bool = env.adjustment_enabled if env != null else false; var br0: float = env.adjustment_brightness if env != null else 1.0
		if env != null and ev != 0.0: env.adjustment_enabled = true; env.adjustment_brightness = br0 * pow(2.0, ev)          # bookmark "ev": exposure compensation in stops, applied to this capture only
		var hidden: Array = []                                                   # bookmark "hide": [name words]: street set dressing that should not be in the shot (shop mannequins standing outdoors)
		for hw: Variant in ((ed.map.objects[id]["extra"] as Dictionary).get("hide", []) as Array):
			for hn in m.find_children("*" + str(hw) + "*", "Node3D", true, false):
				if "Interiors" in str(hn.get_path()) or not (hn as Node3D).visible: continue
				if (hn as Node3D).global_position.distance_to(ed.cam.global_position) < 100.0: (hn as Node3D).visible = false; hidden.append(hn)
		await create_timer(float((ed.map.objects[id]["extra"] as Dictionary).get("wait", 10.0 if str((ed.map.objects[id]["extra"] as Dictionary).get("weather", "")) in ["light_rain", "fog", "storm"] else 4.0))).timeout       # bookmark "wait": seconds to let regions and weather settle; for i in 6: await process_frame
		for rid2: int in ed.map.objects:
			if ed.map.objects[rid2]["kind"] != "world_region": continue
			var hn3: Variant = ed.regions.holders.get(rid2)
			if hn3 is Node3D and is_instance_valid(hn3):
				var bb := AABB(); var first := true
				for mi3 in (hn3 as Node3D).find_children("*", "MeshInstance3D", true, false):
					var ab: AABB = (mi3 as MeshInstance3D).global_transform * (mi3 as MeshInstance3D).get_aabb()
					bb = ab if first else bb.merge(ab); first = false
				for mi4 in (hn3 as Node3D).find_children("*", "MeshInstance3D", true, false):
					if "mountain" in str(mi4.name).to_lower() or "mountain" in str(mi4.get_parent().name).to_lower():
						var ab4: AABB = (mi4 as MeshInstance3D).global_transform * (mi4 as MeshInstance3D).get_aabb()
						print("CAPTURE   mountain piece ", mi4.get_parent().name, "/", mi4.name, " centre (", int(ab4.get_center().x), ",", int(ab4.get_center().z), ") size ", ab4.size.round(), " visible ", (mi4 as MeshInstance3D).is_visible_in_tree())
				print("CAPTURE holder ", ed.map.objects[rid2]["art"], " at ", (hn3 as Node3D).global_position, " meshes bbox centre ", bb.get_center(), " size ", bb.size)
			else: print("CAPTURE holder ", ed.map.objects[rid2]["art"], " none (state ", ed.regions.state.get(rid2, "?"), ")")
		var lb := 0
		for lid: int in ed.map.objects: if ed.map.objects[lid]["kind"] == "line_build" and ed.nodes.has(lid): lb += 1
		for lid2: int in ed.map.objects:
			if ed.map.objects[lid2]["kind"] == "line_build" and ed.nodes.has(lid2):
				var ln: Node3D = ed.nodes[lid2]; var kids := ln.find_children("*", "MultiMeshInstance3D", true, false)
				print("CAPTURE line ", lid2, " pos ", ln.global_position, " visible ", ln.is_visible_in_tree(), " multimeshes ", kids.size(), " instances ", (kids[0] as MultiMeshInstance3D).multimesh.instance_count if kids.size() > 0 else 0, " first ", (kids[0] as MultiMeshInstance3D).multimesh.get_instance_transform(0).origin if kids.size() > 0 and (kids[0] as MultiMeshInstance3D).multimesh.instance_count > 0 else "-")
		print("CAPTURE line_build nodes ", lb, " of ", ed.map.objects.values().filter(func(o: Dictionary) -> bool: return o["kind"] == "line_build").size())
		var nm: String = str((ed.map.objects[id]["extra"] as Dictionary).get("name", "shot")).to_lower().replace(" ", "_").replace("/", "_")
		var path := "%s/%02d_%s.png" % [out, n, nm]
		var ok: bool = await ed.capture_to(path)
		print("CAPTURE ", n, " ", nm, " ", "ok" if ok else "FAILED", " ", get_root().size)
		for z: Node in (m.get("zombies") as Array).duplicate(): if not zs.has(z) and is_instance_valid(z): (m.get("zombies") as Array).erase(z); z.queue_free()
		if env != null and ev != 0.0: env.adjustment_enabled = adj0; env.adjustment_brightness = br0
		for hn2: Node3D in hidden: if is_instance_valid(hn2): hn2.visible = true
		ed.set_ui_hidden(false)
	print("CAPTURE DONE ", n)
	quit(0)
