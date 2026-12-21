extends SceneTree
# Run against an EXPORTED pack (not the project folder): godot --headless --main-pack game.pck -s res://tests/packed_check.gd
# Spawns 30 zombies and checks every one has a visible mesh with a real size. Prints "PACKED OK" or "PACKED FAIL: ...".
func _init() -> void:
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	var t := 0.0
	while m.get("player") == null and t < 120.0:
		await create_timer(0.5).timeout; t += 0.5
	await create_timer(1.0).timeout
	var fails: Array[String] = []
	var p := m.get("player") as Node3D
	m.set_meta("fog_end", 1000.0)                    # the street fog puts zombies beyond fog_end out of view to sleep (hidden): this check wants them all awake
	m.call("spawn_zombies", 30, p.global_position, 4.0, 30.0)
	var horde := (load("res://enemies/horde.gd") as GDScript).call("of", m) as Node
	var spawn_wait := 0.0
	while (horde.call("spawning") as int) > 0 and spawn_wait < 20.0:          # a big batch is built a few per frame
		await create_timer(0.25).timeout; spawn_wait += 0.25
	await create_timer(2.5).timeout                  # let animation and posture run
	var zs := m.get("zombies") as Array
	var Art = load("res://core/art.gd")
	for b: String in ["brute", "blobber", "slobber", "wretch"]:                # every boss must have a real mesh in the pack
		var v := Art.visual("chr.zombie.boss." + b) as Node3D
		var bm := v.find_child("Boss_" + b, true, false) as MeshInstance3D
		if bm == null or bm.mesh == null or bm.mesh.get_aabb().size.length() < 0.5: fails.append("boss %s has no mesh in the pack" % b)
		v.free()
	print("PACKED zombies ", zs.size(), "  files in City dir: ", DirAccess.get_files_at("res://CityZombies/FBX/Characters/").size())
	var kinds := {}
	for z: Node3D in zs:
		if z.get("_asleep") as bool: continue            # a zombie beyond the fog sleeps on purpose (hidden, no brain; the atmosphere rewrites fog_end every frame): only awake ones must show a mesh
		var sk := z.get("skeleton") as Skeleton3D
		var ok := false
		var size := 0.0
		for mi in sk.find_children("*", "MeshInstance3D", true, false):
			var mesh := (mi as MeshInstance3D).mesh
			if (mi as MeshInstance3D).is_visible_in_tree() and mesh != null and mesh.get_aabb().size.length() > 0.5: ok = true; size = mesh.get_aabb().size.length()
		if not ok: fails.append("zombie %s has no visible mesh" % z.name)
		var meshes := sk.find_children("*", "MeshInstance3D", true, false)
		kinds[(meshes[0] as Node).name if not meshes.is_empty() else "NONE"] = size
		# the bones must be finite too: a NaN pose makes the zombie vanish
		for i in sk.get_bone_count():
			var o := sk.get_bone_global_pose(i).origin
			if not is_finite(o.x) or not is_finite(o.y) or not is_finite(o.z): fails.append("zombie %s has a NaN bone %s" % [z.name, sk.get_bone_name(i)]); break
	# placed regions must really load from the exported pack (sliced pack folders in the .pck, imported FBX/scenes, remapped textures): a silent failure leaves only the editor's footprint plate
	var lv := m.get("level") as Node
	for rg: String in ["wr.town", "wr.prison", "wr.police"]:
		var rh: int = lv.call("spawn_region", rg, Transform3D(Basis.IDENTITY, Vector3(4000, 0, 0)))
		var rt := 0.0
		while (lv.call("region_state", rh) as String) == "loading" and rt < 90.0: await create_timer(0.5).timeout; rt += 0.5
		var rs := lv.call("region_state", rh) as String
		var rn := (lv.call("region_node", rh) as Node3D)
		var meshes_n := rn.find_children("*", "MeshInstance3D", true, false).size() + rn.find_children("*", "MultiMeshInstance3D", true, false).size() if rn != null else 0
		print("PACKED region ", rg, " state ", rs, " meshes ", meshes_n, " in ", rt, " s")
		if rs != "ready" or meshes_n < 20: fails.append("region %s from the pack: state %s, %d meshes (the pack lacks its folder or imports?)" % [rg, rs, meshes_n])
		lv.call("free_region", rh)
	print("PACKED meshes ", kinds.keys())
	if fails.is_empty(): print("PACKED OK")
	else: print("PACKED FAIL: ", "; ".join(fails))
	quit(0 if fails.is_empty() else 1)
