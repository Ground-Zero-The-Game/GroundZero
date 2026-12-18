extends SceneTree
# Bakes Synty ANIMATION-pack clips (FBX, Polygon rig) onto the Apocalypse character skeleton.
# The two skeletons share bone names but not bone axes, so each key is converted through global
# rotations relative to a shared T-pose. Run: godot --headless --path godot -s res://tools/bake_anims.gd
const SRC := "res://anim/synty/"
const REF := "res://anim/ref/PolygonSyntyCharacter.fbx"
const CHAR := "res://Assets/Synty/PolygonApocalypse/Prefabs/Characters/SM_Chr_Soldier_Male_01.tscn"
const OUT := "res://anim/polygon_anims.res"
const SKIP: Array[String] = ["Thumb", "IndexFinger", "Finger", "Prop", "Eyes", "Eyebrows", "Jaw"]
const LOOPS: Array[String] = ["Idle", "Walk", "Run", "Sprint", "Crouch", "Shuffle", "InAir"]
const FPS := 30.0

func _skel(n: Node) -> Skeleton3D:
	return n.find_child("Skeleton3D", true, false) as Skeleton3D

func _init() -> void:
	var rs := _skel((load(REF) as PackedScene).instantiate())
	var cs := _skel((load(CHAR) as PackedScene).instantiate())
	var bones: Array[String] = []
	for i in cs.get_bone_count():
		var b := cs.get_bone_name(i)
		var skip := rs.find_bone(b) < 0
		for s in SKIP:
			if b.begins_with(s): skip = true
		if not skip: bones.append(b)
	var ga_ref := {}; var gc_ref := {}
	for b in bones:
		ga_ref[b] = rs.get_bone_global_rest(rs.find_bone(b)).basis.orthonormalized()
		gc_ref[b] = cs.get_bone_global_rest(cs.find_bone(b)).basis.orthonormalized()
	for b in ["Hand_L", "Toes_L", "Head"]:
		print("ref check ", b, " anim=", rs.get_bone_global_rest(rs.find_bone(b)).origin, " char=", cs.get_bone_global_rest(cs.find_bone(b)).origin)
	var hips_scale: float = cs.get_bone_global_rest(cs.find_bone("Hips")).origin.y / rs.get_bone_global_rest(rs.find_bone("Hips")).origin.y
	var lib := AnimationLibrary.new()
	var dir := DirAccess.open(SRC)
	for f in dir.get_files():
		if not f.ends_with(".fbx"): continue
		var scene: Node = (load(SRC + f) as PackedScene).instantiate()
		var sk := _skel(scene)
		var ap := scene.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var src: Animation = ap.get_animation(ap.get_animation_list()[0])
		var nm := f.get_basename().trim_prefix("A_").trim_suffix("_Masc").trim_suffix("_Sword")
		var out := Animation.new(); out.length = src.length
		for l in LOOPS:
			if nm.begins_with(l): out.loop_mode = Animation.LOOP_LINEAR
		var tr := {}
		for b in bones:
			tr[b] = out.add_track(Animation.TYPE_ROTATION_3D); out.track_set_path(tr[b], NodePath("Skeleton3D:" + b))
		var hp := out.add_track(Animation.TYPE_POSITION_3D); out.track_set_path(hp, NodePath("Skeleton3D:Hips"))
		var frames := int(ceil(src.length * FPS))
		for k in frames + 1:
			var t: float = min(k / FPS, src.length)
			sk.reset_bone_poses()
			for i in src.get_track_count():
				var bi := sk.find_bone(src.track_get_path(i).get_subname(0))
				if bi < 0: continue
				if src.track_get_type(i) == Animation.TYPE_POSITION_3D: sk.set_bone_pose_position(bi, src.position_track_interpolate(i, t))
				elif src.track_get_type(i) == Animation.TYPE_ROTATION_3D: sk.set_bone_pose_rotation(bi, src.rotation_track_interpolate(i, t))
			var gc := {}
			for b in bones:
				var ga := sk.get_bone_global_pose(sk.find_bone(b)).basis.orthonormalized()
				gc[b] = ga * (ga_ref[b] as Basis).inverse() * (gc_ref[b] as Basis)
				var pi := cs.get_bone_parent(cs.find_bone(b))
				var pb := Basis()
				if pi >= 0:
					var pn := cs.get_bone_name(pi)
					pb = gc[pn] if gc.has(pn) else cs.get_bone_global_rest(pi).basis.orthonormalized()
				out.rotation_track_insert_key(tr[b], t, (pb.inverse() * (gc[b] as Basis)).get_rotation_quaternion())
			var hpos := sk.get_bone_global_pose(sk.find_bone("Hips")).origin * hips_scale
			out.position_track_insert_key(hp, t, hpos)
		lib.add_animation(nm, out)
		print("baked ", nm, " len=", snappedf(src.length, 0.01), " loop=", out.loop_mode)
		scene.free()
	var err := ResourceSaver.save(lib, OUT)
	print("saved ", OUT, " err=", err, " clips=", lib.get_animation_list().size())
	quit()
