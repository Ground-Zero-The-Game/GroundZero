extends SceneTree
# Bakes Synty ANIMATION-pack clips (FBX, Polygon rig) onto the Apocalypse character skeleton.
# The two skeletons share bone names but not bone axes, so each key is converted through global
# rotations relative to a shared T-pose. Run: godot --headless --path godot -s res://animation/bake_anims.gd
const SRC := "res://animation/src_synty/"
const REF := "res://animation/src_ref/PolygonSyntyCharacter.fbx"
const CHAR := "res://Assets/Synty/PolygonApocalypse/Prefabs/Characters/SM_Chr_Soldier_Male_01.tscn"
const OUT := "res://animation/polygon_anims.res"
const SKIP: Array[String] = ["Thumb", "IndexFinger", "Finger", "Prop", "Eyes", "Eyebrows", "Jaw"]
const LOOPS: Array[String] = ["Idle", "Walk", "Run", "Sprint", "Crouch", "Shuffle", "InAir", "KnockDown_Loop", "Sway"]
const FPS := 30.0
# Rokoko gun takes (Mixamo skeleton): long mocap takes, cut into named clips below.
const ClipTable := preload("res://animation/clip_table.gd")
const Classify := preload("res://animation/classify.gd")
const META_OUT := "res://animation/clip_meta.json"
var _meta := {}      # clip -> {class, roles, dir, gait, tags, arc} for the Drive-pack clips (written to clip_meta.json)
const MX_SRC := "res://animation/src_mixamo/"      # Mixamo Pro Rifle Pack (raw FBX, never exported: see export_presets.cfg)
const MX_MAP := {"Hips": "mixamorig_Hips", "Spine_01": "mixamorig_Spine", "Spine_02": "mixamorig_Spine1", "Spine_03": "mixamorig_Spine2",
	"Neck": "mixamorig_Neck", "Head": "mixamorig_Head",
	"Clavicle_L": "mixamorig_LeftShoulder", "Shoulder_L": "mixamorig_LeftArm", "Elbow_L": "mixamorig_LeftForeArm", "Hand_L": "mixamorig_LeftHand",
	"Clavicle_R": "mixamorig_RightShoulder", "Shoulder_R": "mixamorig_RightArm", "Elbow_R": "mixamorig_RightForeArm", "Hand_R": "mixamorig_RightHand",
	"UpperLeg_L": "mixamorig_LeftUpLeg", "LowerLeg_L": "mixamorig_LeftLeg", "Ankle_L": "mixamorig_LeftFoot", "Ball_L": "mixamorig_LeftToeBase",
	"UpperLeg_R": "mixamorig_RightUpLeg", "LowerLeg_R": "mixamorig_RightLeg", "Ankle_R": "mixamorig_RightFoot", "Ball_R": "mixamorig_RightToeBase"}
# [file, clip name, start s, end s, loop]
const MX_LOOPS: Array[String] = ["Rifle_Idle", "Rifle_Idle_1", "Walk_With_Rifle", "Rifle_Run", "Rifle_Crouch_Walk"]
# Locomotion clips: remove the forward travel (keep hip sway) so the game moves the character; the speed each
# clip was captured at is printed by the bake (metres per second) for the animation speed scale.
const MX_LOCOMOTION: Array[String] = ["Walk_With_Rifle", "Rifle_Run", "Rifle_Crouch_Walk"]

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
	var paths: Array[String] = []
	for folder in [SRC, SRC + "curated/"]:      # curated/ = clips taken out of the Synty Idles and Emotes zips by curate_synty.py (not committed)
		var dir := DirAccess.open(folder)
		if dir == null: continue
		for fn in dir.get_files():
			if fn.ends_with(".fbx"): paths.append(folder + fn)
	for path in paths:
		var f := path.get_file()
		var scene: Node = (load(path) as PackedScene).instantiate()
		var sk := _skel(scene)
		var ap := scene.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var src: Animation = ap.get_animation(ap.get_animation_list()[0])
		var nm := f.get_basename().trim_prefix("A_").trim_prefix("POLY_BOW_").trim_prefix("POLY_IDL_").trim_suffix("_Masc").trim_suffix("_Sword")
		var out := Animation.new(); out.length = src.length
		for l in LOOPS:
			if nm.begins_with(l): out.loop_mode = Animation.LOOP_LINEAR
		if nm.ends_with("_Loop"): out.loop_mode = Animation.LOOP_LINEAR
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
				var ga := _fk(sk, sk.find_bone(b)).basis.orthonormalized()
				gc[b] = ga * (ga_ref[b] as Basis).inverse() * (gc_ref[b] as Basis)
				var pi := cs.get_bone_parent(cs.find_bone(b))
				var pb := Basis()
				if pi >= 0:
					var pn := cs.get_bone_name(pi)
					pb = gc[pn] if gc.has(pn) else cs.get_bone_global_rest(pi).basis.orthonormalized()
				out.rotation_track_insert_key(tr[b], t, (pb.inverse() * (gc[b] as Basis)).get_rotation_quaternion())
			var hpos := _fk(sk, sk.find_bone("Hips")).origin * hips_scale
			out.position_track_insert_key(hp, t, hpos)
		_simplify(out)
		lib.add_animation(nm, out)
		print("baked ", nm, " len=", snappedf(src.length, 0.01), " loop=", out.loop_mode)
		scene.free()
	_bake_mixamo(lib, cs)
	_stamp_foot_speeds(lib, cs)
	_fill_arcs(lib, cs)
	_stamp_contacts(lib, cs)
	var jf := FileAccess.open(META_OUT, FileAccess.WRITE); jf.store_string(JSON.stringify(_meta, "  ")); jf.close()
	print("wrote ", META_OUT, " for ", _meta.size(), " clips")
	for nm: String in lib.get_animation_list():      # bit-packed track data: a fraction of the memory and the file, same motion (Godot 4.3+ Animation.compress)
		if not nm.contains("Recoil"): lib.get_animation(nm).compress(8192, 120, 4.0)      # (a clip the arm IK reads key by key stays plain)
	var err := ResourceSaver.save(lib, OUT)
	print("saved ", OUT, " err=", err, " clips=", lib.get_animation_list().size())
	quit()

# Drops keys that a straight line between their neighbours already gives (and collapses still tracks to one key): the library stays small.
func _simplify(a: Animation) -> void:
	for t in a.get_track_count():
		var ty := a.track_get_type(t)
		var n := a.track_get_key_count(t)
		if n < 3: continue
		var keep: Array[int] = [0]
		for k in range(1, n - 1):
			var prev := keep[-1]
			var t0 := a.track_get_key_time(t, prev); var t1 := a.track_get_key_time(t, k + 1); var tk := a.track_get_key_time(t, k)
			var u := (tk - t0) / maxf(t1 - t0, 0.0001)
			var close := false
			if ty == Animation.TYPE_ROTATION_3D:
				var q0: Quaternion = a.track_get_key_value(t, prev); var q1: Quaternion = a.track_get_key_value(t, k + 1)
				close = q0.slerp(q1, u).angle_to(a.track_get_key_value(t, k) as Quaternion) < 0.004      # 0.23 degrees
			elif ty == Animation.TYPE_POSITION_3D:
				var p0: Vector3 = a.track_get_key_value(t, prev); var p1: Vector3 = a.track_get_key_value(t, k + 1)
				close = p0.lerp(p1, u).distance_to(a.track_get_key_value(t, k) as Vector3) < 0.002
			if not close: keep.append(k)
		keep.append(n - 1)
		for k in range(n - 1, -1, -1):
			if not keep.has(k): a.track_remove_key(t, k)

# Global pose by walking up the parents. Skeleton3D.get_bone_global_pose() returns a stale pose for
# a skeleton that is not in the scene tree, which bakes every key as the same frozen pose.
# A source file can animate the whole model NODE (a Sketchfab-style export puts the fall of a death clip there, not on the pelvis): the node's motion relative to
# its first frame, so frame 0 stays as it was and the later frames add the falling over and the drop to the ground. Identity when the clip has no node tracks.
func _node_motion(scene: Node, sk: Skeleton3D, src: Animation, t: float, t_first: float) -> Transform3D:
	var nodes: Array = []      # [node, position track, rotation track]
	for i in src.get_track_count():
		var p := src.track_get_path(i)
		if p.get_subname_count() > 0: continue
		var nd := scene.get_node_or_null(p) as Node3D
		if nd == null: continue
		var found := false
		for e: Array in nodes:
			if e[0] == nd:
				found = true
				if src.track_get_type(i) == Animation.TYPE_POSITION_3D: e[1] = i
				elif src.track_get_type(i) == Animation.TYPE_ROTATION_3D: e[2] = i
		if not found:
			var e2: Array = [nd, -1, -1]
			if src.track_get_type(i) == Animation.TYPE_POSITION_3D: e2[1] = i
			elif src.track_get_type(i) == Animation.TYPE_ROTATION_3D: e2[2] = i
			nodes.append(e2)
	if nodes.is_empty(): return Transform3D()
	var rest: Array = []
	for e: Array in nodes: rest.append((e[0] as Node3D).transform)
	var wt := _node_world(scene, sk, nodes, src, t)
	var w0 := _node_world(scene, sk, nodes, src, t_first)
	for i in nodes.size(): (nodes[i][0] as Node3D).transform = rest[i] as Transform3D
	return w0.affine_inverse() * wt      # expressed in the skeleton frame of frame 0 (the node rotation maps the rig into the world; frame 0 stays as it was)

# Which way the head should point on the ground at the end of a death clip, as (x = the character's left, z = its front): a frontal hit falls BACKWARD (head behind), a hit from behind falls forward,
# a hit from the right falls to the left. The source files' fall headings do not match their names after the frame fix, so the fall is turned about the vertical axis to the wanted heading.
const FALL_HEAD := {"Rifle_Death_From_The_Front": Vector2(0, -1), "Rifle_Death_From_Front_Headshot": Vector2(0, -1), "Rifle_Death_Crouching_Headshot_Front": Vector2(0, -1),
	"Rifle_Death_From_The_Back": Vector2(0, 1), "Rifle_Death_From_Back_Headshot": Vector2(0, 1), "Rifle_Death_From_Right": Vector2(1, 0)}

func _turn_fall(out: Animation, cs: Skeleton3D, hp: int, tr: Dictionary, want: Vector2) -> void:
	cs.reset_bone_poses()
	for b: String in tr.keys(): cs.set_bone_pose_rotation(cs.find_bone(b), out.rotation_track_interpolate(tr[b] as int, out.length))
	cs.set_bone_pose_position(cs.find_bone("Hips"), out.position_track_interpolate(hp, out.length))
	var d := _fk(cs, cs.find_bone("Head")).origin - _fk(cs, cs.find_bone("Hips")).origin
	if Vector2(d.x, d.z).length() < 0.1: return
	var theta := atan2(want.x, want.y) - atan2(d.x, d.z)      # rotation about +Y moves the heading angle atan2(x, z) by theta
	var ht := tr["Hips"] as int
	var y0 := (out.track_get_key_value(hp, 0) as Vector3).y
	var y1 := (out.track_get_key_value(hp, out.track_get_key_count(hp) - 1) as Vector3).y
	for k in out.track_get_key_count(ht):
		var kt := out.track_get_key_time(ht, k)
		var yy := (out.position_track_interpolate(hp, kt)).y
		var w := clampf((y0 - yy) / maxf(y0 - y1, 0.05), 0.0, 1.0)
		w = w * w * (3.0 - 2.0 * w)
		out.track_set_key_value(ht, k, Quaternion(Vector3.UP, theta * w) * (out.track_get_key_value(ht, k) as Quaternion))
	print("turned fall by ", snappedf(rad_to_deg(theta), 1.0), " deg")

# A death clip ends with the body ON the ground: find the lowest joint of the last frame and lower the hips so it sits at a joint's resting height (0.06 m), easing in over the second half.
func _ground_death(out: Animation, cs: Skeleton3D, hp: int, tr: Dictionary, hips_target: float = 0.22) -> void:
	cs.reset_bone_poses()
	for b: String in tr.keys():
		var tri := tr[b] as int
		cs.set_bone_pose_rotation(cs.find_bone(b), out.rotation_track_interpolate(tri, out.length))
	var hi := cs.find_bone("Hips")
	cs.set_bone_pose_position(hi, out.position_track_interpolate(hp, out.length))
	var low := 1e9
	for i in cs.get_bone_count():
		var n := cs.get_bone_name(i)
		if n.begins_with("Thumb") or n.begins_with("Finger") or n.begins_with("Index") or n.begins_with("Eyes") or n.begins_with("Eyebrows") or n == "Jaw": continue
		low = minf(low, _fk(cs, i).origin.y)
	var hips_end := (out.track_get_key_value(hp, out.track_get_key_count(hp) - 1) as Vector3).y
	var drop := maxf(low - 0.06, hips_end - hips_target)      # lowest joint at a joint's resting height, and the hips no higher than a lying body's (about 0.22 m)
	if drop < 0.03: return
	var n_keys := out.track_get_key_count(hp)
	for k in n_keys:
		var kt := out.track_get_key_time(hp, k)
		var w := clampf((kt / maxf(out.length, 0.01) - 0.4) / 0.6, 0.0, 1.0)
		w = w * w * (3.0 - 2.0 * w)
		var v := out.track_get_key_value(hp, k) as Vector3
		v.y -= drop * w
		out.track_set_key_value(hp, k, v)
	print("grounded ", out.resource_name, " by ", snappedf(drop, 0.01))

# The skeleton's transform relative to the scene root with the animated model nodes set to their pose at time t.
func _node_world(scene: Node, sk: Skeleton3D, nodes: Array, src: Animation, t: float) -> Transform3D:
	for e: Array in nodes:
		var nd := e[0] as Node3D
		var tf := nd.transform
		if (e[2] as int) >= 0: tf.basis = Basis(src.rotation_track_interpolate(e[2] as int, t)) * Basis.from_scale(nd.transform.basis.get_scale())      # keep the node's own scale
		if (e[1] as int) >= 0: tf.origin = src.position_track_interpolate(e[1] as int, t)
		nd.transform = tf
	var w := Transform3D()
	var n: Node = sk
	while n != null and n != scene:
		w = (n as Node3D).transform * w
		n = n.get_parent()
	return w

func _fk(sk: Skeleton3D, bone: int) -> Transform3D:
	var t := sk.get_bone_pose(bone)
	var p := sk.get_bone_parent(bone)
	while p >= 0:
		t = sk.get_bone_pose(p) * t
		p = sk.get_bone_parent(p)
	return t

# Which of the character's bones each source bone drives. Two kinds of source rig come out of Mixamo-style downloads:
# the real Mixamo rig (mixamorig_*, 65 bones), and a 38-bone "bip" biped (bip Pelvis, bip Spine, bip Spine1, ...: the Drive packs) which has two spine bones, so the
# character's middle and upper spine both follow its second one.
const BIP_MAP := {"Hips": "bip Pelvis", "Spine_01": "bip Spine", "Spine_02": "bip Spine1", "Spine_03": "bip Spine1", "Neck": "bip Neck", "Head": "bip Head",
	"Clavicle_L": "bip L Clavicle", "Shoulder_L": "bip L UpperArm", "Elbow_L": "bip L Forearm", "Hand_L": "bip L Hand",
	"Clavicle_R": "bip R Clavicle", "Shoulder_R": "bip R UpperArm", "Elbow_R": "bip R Forearm", "Hand_R": "bip R Hand",
	"UpperLeg_L": "bip L Thigh", "LowerLeg_L": "bip L Calf", "Ankle_L": "bip L Foot", "Ball_L": "bip L Toe0",
	"UpperLeg_R": "bip R Thigh", "LowerLeg_R": "bip R Calf", "Ankle_R": "bip R Foot", "Ball_R": "bip R Toe0"}
# A rotation that turns the source rig's world frame into ours (left = +X, up = +Y, forward = +Z), found from the rest pose: up = hips to head, left = right thigh to
# left thigh. Identity for the Mixamo rig (already in our frame); the 38-bone biped from the Drive packs is rotated.
func _frame_of(sk: Skeleton3D, hips: int, head: int, ul: int, ur: int, origin_fix: Basis = Basis()) -> Basis:
	var up := (sk.get_bone_global_rest(head).origin - sk.get_bone_global_rest(hips).origin).normalized()
	var left := (sk.get_bone_global_rest(ul).origin - sk.get_bone_global_rest(ur).origin).normalized()
	var fwd := left.cross(up).normalized()
	left = up.cross(fwd).normalized()
	return Basis(left, up, fwd)
func _frame_fix(sk: Skeleton3D, mp: Dictionary, cs: Skeleton3D) -> Basis:
	var bs := _frame_of(sk, mp["Hips"] as int, mp["Head"] as int, mp["UpperLeg_L"] as int, mp["UpperLeg_R"] as int)
	var bt := _frame_of(cs, cs.find_bone("Hips"), cs.find_bone("Head"), cs.find_bone("UpperLeg_L"), cs.find_bone("UpperLeg_R"))
	return (bt * bs.inverse()).orthonormalized()

func _bone_map(sk: Skeleton3D) -> Dictionary:
	var mp := {}
	if sk.find_bone("mixamorig_Hips") >= 0:
		for k: String in MX_MAP.keys():
			var bi := sk.find_bone(MX_MAP[k] as String)
			if bi >= 0: mp[k] = bi
		return mp
	var by := {}      # bone name without the import's trailing "_NN" -> index
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i)
		var cut := n.rfind("_")
		if cut > 0 and n.substr(cut + 1).is_valid_int(): n = n.substr(0, cut)
		by[n] = i
	for k: String in BIP_MAP.keys():
		if by.has(BIP_MAP[k]): mp[k] = by[BIP_MAP[k]]
	return mp

func _bake_mixamo(lib: AnimationLibrary, cs: Skeleton3D) -> void:
	var all_jobs := _mx_jobs()
	for k: String in _meta.keys(): ClipTable.META[k] = _meta[k]      # the roles below (loop, locomotion) come from this
	for job: Array in all_jobs:
		var path: String = job[0]
		var cname: String = job[1]
		if lib.has_animation(cname): continue
		var scene: Node = (load(path) as PackedScene).instantiate()
		var sk := _skel(scene)
		var ap := scene.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var src: Animation = ap.get_animation(ap.get_animation_list()[0])
		var mp := _bone_map(sk)
		var fr := _frame_fix(sk, mp, cs)
		var bones: Array[String] = []
		for i in cs.get_bone_count():
			if mp.has(cs.get_bone_name(i)) and (mp.get(cs.get_bone_name(i), -1) as int) >= 0: bones.append(cs.get_bone_name(i))
		var ga_ref := {}; var gc_ref := {}
		for b in bones:
			ga_ref[b] = fr * sk.get_bone_global_rest((mp[b] as int)).basis.orthonormalized()
			gc_ref[b] = cs.get_bone_global_rest(cs.find_bone(b)).basis.orthonormalized()
		var child_of := {}      # bone -> its first child that is also baked, with the child's rest direction in the bone's own frame (for the swing fix below)
		for b in bones:
			for j in cs.get_bone_count():
				var cn := cs.get_bone_name(j)
				if cs.get_bone_parent(j) == cs.find_bone(b) and bones.has(cn):
					child_of[b] = [cn, ((gc_ref[b] as Basis).inverse() * (cs.get_bone_global_rest(j).origin - cs.get_bone_global_rest(cs.find_bone(b)).origin)).normalized()]
					break
		var hips_i := (mp["Hips"] as int)
		var hips_scale: float = cs.get_bone_global_rest(cs.find_bone("Hips")).origin.y / (fr * sk.get_bone_global_rest(hips_i).origin).y
		var t0: float = 0.0; var t1: float = src.length
		var out := Animation.new(); out.length = t1 - t0
		if cname in MX_LOOPS or ClipTable.is_loop(cname): out.loop_mode = Animation.LOOP_LINEAR      # new clips: by the roles their name fits (clip_table.gd)
		var locomotion := cname in MX_LOCOMOTION or ClipTable.is_locomotion(cname)
		var is_death := cname.contains("Death") or cname.contains("Dying")
		var travel := Vector3.ZERO
		var tr := {}
		for b in bones:
			tr[b] = out.add_track(Animation.TYPE_ROTATION_3D); out.track_set_path(tr[b], NodePath("Skeleton3D:" + b))
		var hp := out.add_track(Animation.TYPE_POSITION_3D); out.track_set_path(hp, NodePath("Skeleton3D:Hips"))
		var origin := Vector3.ZERO
		var hips_start := Vector3.ZERO; var hips_last := Vector3.ZERO
		var hips_end_guess := Vector3.ZERO
		sk.reset_bone_poses()
		if locomotion: hips_end_guess = _hips_end(sk, src, hips_i, hips_scale, fr)
		var frames := int(ceil(out.length * FPS))
		for k in frames + 1:
			var t: float = minf(t0 + k / FPS, t1)
			sk.reset_bone_poses()
			for i in src.get_track_count():
				var bi := sk.find_bone(src.track_get_path(i).get_subname(0))
				if bi < 0: continue
				if src.track_get_type(i) == Animation.TYPE_POSITION_3D: sk.set_bone_pose_position(bi, src.position_track_interpolate(i, t))
				elif src.track_get_type(i) == Animation.TYPE_ROTATION_3D: sk.set_bone_pose_rotation(bi, src.rotation_track_interpolate(i, t))
			var nm_xf := _node_motion(scene, sk, src, t, t0) if is_death else Transform3D()      # (death clips only: the fall lives on the model node)
			var gc := {}
			for b in bones:
				var ga := fr * (nm_xf * _fk(sk, (mp[b] as int))).basis.orthonormalized()
				gc[b] = ga * (ga_ref[b] as Basis).inverse() * (gc_ref[b] as Basis)
				if child_of.has(b):      # the Mixamo rest pose is not the character's (spine curve, arms, feet): point each bone the way the source's bone points, so no constant bend is left
					var cb: String = (child_of[b] as Array)[0]
					var src_dir := (fr * ((nm_xf * _fk(sk, (mp[cb] as int))).origin - (nm_xf * _fk(sk, (mp[b] as int))).origin)).normalized()
					var cur_dir: Vector3 = ((gc[b] as Basis) * ((child_of[b] as Array)[1] as Vector3)).normalized()
					if src_dir.length() > 0.5 and cur_dir.dot(src_dir) < 0.9999: gc[b] = Basis(Quaternion(cur_dir, src_dir)) * (gc[b] as Basis)
				var pi := cs.get_bone_parent(cs.find_bone(b))
				var pb := Basis()
				if pi >= 0:
					var pn := cs.get_bone_name(pi)
					pb = gc[pn] if gc.has(pn) else cs.get_bone_global_rest(pi).basis.orthonormalized()
				out.rotation_track_insert_key(tr[b], t - t0, (pb.inverse() * (gc[b] as Basis)).get_rotation_quaternion())
			var hpos := (fr * (nm_xf * _fk(sk, hips_i)).origin) * hips_scale
			if k == 0: origin = Vector3(hpos.x, 0.0, hpos.z); hips_start = origin
			hips_last = Vector3(hpos.x, 0.0, hpos.z)
			var fwd := Vector3(hpos.x, 0.0, hpos.z) - origin            # distance travelled since the first frame
			if locomotion and out.length > 0.0: fwd = fwd - (hips_end_guess - origin) * ((t - t0) / out.length)   # keep the sway, drop the drift
			elif not locomotion: fwd = Vector3(hpos.x - origin.x, 0.0, hpos.z - origin.z)      # one-shots (shoot, death, ...): fall/act in place
			out.position_track_insert_key(hp, t - t0, Vector3(fwd.x if locomotion else 0.0, hpos.y, fwd.z if locomotion else 0.0))
		if is_death and cname.contains("Crouching"):      # its node motion hops up before the fall: never above the standing hips height
			for k in out.track_get_key_count(hp):
				var hv := out.track_get_key_value(hp, k) as Vector3
				hv.y = minf(hv.y, 0.88); out.track_set_key_value(hp, k, hv)
		if is_death and FALL_HEAD.has(cname): _turn_fall(out, cs, hp, tr, FALL_HEAD[cname] as Vector2)
		if is_death: _ground_death(out, cs, hp, tr, 0.09 if cname.contains("Crouching") else 0.22)      # (the crouching fall lands flatter: 0.22 left a visible gap under the torso)
		if locomotion and hips_last.distance_to(hips_start) / maxf(out.length, 0.01) >= 0.25: out.set_meta("speed", snappedf(hips_last.distance_to(hips_start) / maxf(out.length, 0.01), 0.01))      # root motion speed; an in-place clip gets its planted-foot speed in _stamp_foot_speeds      # m/s it was captured at: the game scales the clip by speed / this
		lib.add_animation(cname, out)
		print("baked ", cname, " len=", snappedf(out.length, 0.01), " travel=", snappedf(hips_last.distance_to(hips_start), 0.01), " m  speed=", snappedf(hips_last.distance_to(hips_start) / maxf(out.length, 0.01), 0.01), " m/s")
		scene.free()

# Where the hips end up on the clip's last frame, in the same units as the baked keys (horizontal only).
func _hips_end(sk: Skeleton3D, src: Animation, hips_i: int, scale: float, fr: Basis = Basis()) -> Vector3:
	sk.reset_bone_poses()
	for i in src.get_track_count():
		var bi := sk.find_bone(src.track_get_path(i).get_subname(0))
		if bi < 0: continue
		if src.track_get_type(i) == Animation.TYPE_POSITION_3D: sk.set_bone_pose_position(bi, src.position_track_interpolate(i, src.length))
		elif src.track_get_type(i) == Animation.TYPE_ROTATION_3D: sk.set_bone_pose_rotation(bi, src.rotation_track_interpolate(i, src.length))
	var h := (fr * _fk(sk, hips_i).origin) * scale
	return Vector3(h.x, 0.0, h.z)

# The moment a melee blow lands, per attack clip: when the fastest of the hands and feet (relative to the hips) is moving fastest. Stored as "contact" (seconds).
func _stamp_contacts(lib: AnimationLibrary, cs: Skeleton3D) -> void:
	var hips := cs.find_bone("Hips")
	var tips: Array = [cs.find_bone("Hand_R"), cs.find_bone("Hand_L"), cs.find_bone("Ankle_R"), cs.find_bone("Ankle_L")]
	for nm: String in _meta.keys():
		var m: Dictionary = _meta[nm]
		if not (m.get("roles", []) as Array).has("attack") or not lib.has_animation(nm): continue
		var a := lib.get_animation(nm)
		var dt := 1.0 / 30.0
		var prev: Array = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
		var best_t := 0.0; var best_v := 0.0
		var t := 0.0; var k := 0
		while t <= a.length:
			cs.reset_bone_poses()
			for i in a.get_track_count():
				var bi := cs.find_bone(a.track_get_path(i).get_subname(0))
				if bi < 0: continue
				if a.track_get_type(i) == Animation.TYPE_POSITION_3D: cs.set_bone_pose_position(bi, a.position_track_interpolate(i, t))
				elif a.track_get_type(i) == Animation.TYPE_ROTATION_3D: cs.set_bone_pose_rotation(bi, a.rotation_track_interpolate(i, t))
			var ho := _fk(cs, hips).origin
			for f in 4:
				var o := _fk(cs, tips[f] as int).origin - ho
				if k > 0 and t > a.length * 0.1:
					var v := o.distance_to(prev[f] as Vector3) / dt
					if v > best_v: best_v = v; best_t = t
				prev[f] = o
			k += 1; t += dt
		m["contact"] = snappedf(best_t, 0.01)
		_meta[nm] = m; ClipTable.META[nm] = m

# For arc clips whose name does not say the side: a body leans into the curve, so the head's average sideways offset from the hips says it (positive = the character's left).
func _fill_arcs(lib: AnimationLibrary, cs: Skeleton3D) -> void:
	var hb := cs.find_bone("Hips"); var hd := cs.find_bone("Head")
	for nm: String in _meta.keys():
		var m: Dictionary = _meta[nm]
		if not (m.get("tags", []) as Array).has("arc") or (m.get("arc", "") as String) != "" or not lib.has_animation(nm): continue
		var a := lib.get_animation(nm)
		var sum := 0.0; var n := 0
		var t := 0.0
		while t <= a.length:
			cs.reset_bone_poses()
			for i in a.get_track_count():
				var bi := cs.find_bone(a.track_get_path(i).get_subname(0))
				if bi < 0: continue
				if a.track_get_type(i) == Animation.TYPE_POSITION_3D: cs.set_bone_pose_position(bi, a.position_track_interpolate(i, t))
				elif a.track_get_type(i) == Animation.TYPE_ROTATION_3D: cs.set_bone_pose_rotation(bi, a.rotation_track_interpolate(i, t))
			sum += _fk(cs, hd).origin.x - _fk(cs, hb).origin.x; n += 1; t += 1.0 / 30.0
		var lean := sum / maxf(n, 1)
		m["arc"] = "l" if lean > 0.0 else "r"
		_meta[nm] = m; ClipTable.META[nm] = m
		print("measured arc ", nm, " = ", m["arc"], " (head offset ", snappedf(lean * 100.0, 0.1), " cm)")

# The ground speed a locomotion clip's feet really move at: the planted foot's horizontal speed (low ankle frames, 90th percentile). Stored on the clip as
# meta "speed" (when the clip has none from root motion) so the game's speed scale (move speed / this) keeps the planted foot still on the ground: no sliding.
func _stamp_foot_speeds(lib: AnimationLibrary, cs: Skeleton3D) -> void:
	var ankles := [cs.find_bone("Ankle_L"), cs.find_bone("Ankle_R")]
	for nm: String in lib.get_animation_list():
		var a := lib.get_animation(nm)
		if not ClipTable.is_locomotion(nm) or (a.has_meta("speed") and (a.get_meta("speed") as float) >= 0.25): continue
		var dt := 1.0 / 30.0
		var per := [[], []]      # per foot: [height, horizontal speed, vertical speed]
		var prev := [Vector3.ZERO, Vector3.ZERO]
		var t := 0.0; var k := 0
		while t <= a.length + 0.0001:
			cs.reset_bone_poses()
			for i in a.get_track_count():
				var bi := cs.find_bone(a.track_get_path(i).get_subname(0))
				if bi < 0: continue
				var tt := minf(t, a.length)
				if a.track_get_type(i) == Animation.TYPE_POSITION_3D: cs.set_bone_pose_position(bi, a.position_track_interpolate(i, tt))
				elif a.track_get_type(i) == Animation.TYPE_ROTATION_3D: cs.set_bone_pose_rotation(bi, a.rotation_track_interpolate(i, tt))
			for f in 2:
				var o := _fk(cs, ankles[f] as int).origin
				if k > 0:
					var v := o - (prev[f] as Vector3)
					(per[f] as Array).append([o.y, Vector2(v.x, v.z).length() / dt, absf(v.y) / dt, v.x / dt, v.z / dt])
				prev[f] = o
			k += 1; t += dt
		var speeds: Array = []      # strict stance: within 4 cm of the lowest ankle and not lifting (walks); a run touches down only briefly, so it falls back to the fast low frames
		var loose: Array = []
		var stance_v := Vector2.ZERO; var loose_v := Vector2.ZERO      # summed stance-foot velocity (x = the character's left, y = forward)
		for f in 2:
			var hs: Array = []
			for e in (per[f] as Array): hs.append(e[0])
			hs.sort()
			if hs.is_empty(): continue
			for e in (per[f] as Array):
				if (e[0] as float) <= (hs[0] as float) + 0.04 and (e[2] as float) < 0.3: speeds.append(e[1]); stance_v += Vector2(e[3] as float, e[4] as float)
				if (e[0] as float) <= (hs[0] as float) + 0.08 and (e[2] as float) < 0.8: loose.append(e[1]); loose_v += Vector2(e[3] as float, e[4] as float)
		var v := 0.0
		if speeds.size() >= 8: speeds.sort(); v = speeds[speeds.size() / 2] as float
		elif loose.size() >= 4: loose.sort(); v = loose[int(loose.size() * 0.9)] as float
		if v < 0.25: continue      # not a travelling clip (an idle variation that matched a movement word)
		a.set_meta("speed", snappedf(v, 0.01))
		var sv := stance_v if speeds.size() >= 8 else loose_v      # the body travels opposite to the planted foot
		if _meta.has(nm) and sv.length() > 0.01:
			var m: Dictionary = _meta[nm]
			if m.get("dir", "") == "strafe":      # a sidestep the name did not name: left or right, from the measured travel (back/forward if that wins)
				var tr := -sv
				var d := "l" if tr.x > 0.0 else "r"
				if absf(tr.y) > absf(tr.x): d = "f" if tr.y > 0.0 else "b"
				m["dir"] = d
				var roles: Array = []
				for r in (m.get("roles", []) as Array): if r != "strafe_pending": roles.append(r)
				roles.append("move")
				if d == "l": roles.append("strafe_l")
				elif d == "r": roles.append("strafe_r")      # (forward/back: the clip is no sidestep, it stays a plain "move" clip)
				if d == "f" or d == "b": m["gait"] = ""      # no sidestep after all: out of the gait lists
				m["roles"] = roles; _meta[nm] = m; ClipTable.META[nm] = m
				print("measured dir ", nm, " = ", d)
		print("foot speed ", nm, " = ", a.get_meta("speed"), " m/s")

# Every Mixamo clip to bake: the first rifle pack in src_mixamo (file name = clip name), then the packs from the Drive in src_mixamo_drive (name = pack prefix + the file's title).
# A clip that two packs share (Pro Rifle and Rifle 8-Way hold the same files) is baked once. Character files (casual_*.fbx) are skipped: they carry skin, not clips.
const DRIVE := "res://animation/src_mixamo_drive/"
const DRIVE_PACKS := [      # [folder, prefix, only names starting with (or "")]
	["Basic_Locomotion", "Unarmed_", ""], ["Female_Basic_Locomotion", "Unarmed_", ""], ["Female_Locomotion", "Unarmed_", ""],
	["Pro_Rifle", "Rifle_", ""], ["Rifle_8Way_Locomotion", "Rifle_", ""], ["Shooter", "Rifle_", ""],
	["Pistol_Handgun_Locomotion", "", ""], ["Pro_Melee_Axe", "Melee_", "standing"], ["Pro_Melee_Axe", "", "unarmed"],
	["Male_Injured", "", ""], ["Scary_Zombie", "Zombie_", ""], ["Farming", "Farm_", ""],
]
func _mx_jobs() -> Array:
	var jobs: Array = []
	var names := {}
	var dir := DirAccess.open(MX_SRC)
	if dir != null:
		for file in dir.get_files():
			if file.ends_with(".fbx"): jobs.append([MX_SRC + file, file.get_basename()]); names[file.get_basename()] = true
	for pk: Array in DRIVE_PACKS:
		var d := DirAccess.open(DRIVE + (pk[0] as String))
		if d == null: continue
		var files := Array(d.get_files()); files.sort()
		for file: String in files:
			if not file.ends_with(".fbx") or file.to_lower().begins_with("casual_"): continue
			var title := file.get_basename().to_lower()
			if (pk[2] as String) != "" and not title.begins_with(pk[2] as String): continue
			var words := title.replace("(", " ").replace(")", " ").replace(".", " ").replace("_", " ").split(" ", false)
			var parts: Array[String] = []
			for w in words:
				if w == "ver": continue
				parts.append(w.capitalize())
			var pre: String = pk[1] as String
			if not parts.is_empty() and pre != "" and pre.to_lower().begins_with(parts[0].to_lower()): pre = ""      # "Zombie_" + "zombie walk" is just Zombie_Walk
			if not parts.is_empty() and pre != "" and parts[0].to_lower() == pre.to_lower().trim_suffix("_"): parts.remove_at(0)
			var cname: String = pre + "_".join(parts)
			if names.has(cname): continue
			names[cname] = true
			_meta[cname] = Classify.classify(pk[0] as String, title)
			jobs.append([DRIVE + (pk[0] as String) + "/" + file, cname])
	return jobs
