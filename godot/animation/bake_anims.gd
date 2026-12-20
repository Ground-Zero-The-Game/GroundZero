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
				close = q0.slerp(q1, u).angle_to(a.track_get_key_value(t, k) as Quaternion) < 0.0015
			elif ty == Animation.TYPE_POSITION_3D:
				var p0: Vector3 = a.track_get_key_value(t, prev); var p1: Vector3 = a.track_get_key_value(t, k + 1)
				close = p0.lerp(p1, u).distance_to(a.track_get_key_value(t, k) as Vector3) < 0.0006
			if not close: keep.append(k)
		keep.append(n - 1)
		for k in range(n - 1, -1, -1):
			if not keep.has(k): a.track_remove_key(t, k)

# Global pose by walking up the parents. Skeleton3D.get_bone_global_pose() returns a stale pose for
# a skeleton that is not in the scene tree, which bakes every key as the same frozen pose.
func _fk(sk: Skeleton3D, bone: int) -> Transform3D:
	var t := sk.get_bone_pose(bone)
	var p := sk.get_bone_parent(bone)
	while p >= 0:
		t = sk.get_bone_pose(p) * t
		p = sk.get_bone_parent(p)
	return t

func _bake_mixamo(lib: AnimationLibrary, cs: Skeleton3D) -> void:
	var dir := DirAccess.open(MX_SRC)
	if dir == null: return
	for file in dir.get_files():
		if not file.ends_with(".fbx"): continue
		var path: String = MX_SRC + file
		var cname: String = file.get_basename()
		var scene: Node = (load(path) as PackedScene).instantiate()
		var sk := _skel(scene)
		var ap := scene.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var src: Animation = ap.get_animation(ap.get_animation_list()[0])
		var bones: Array[String] = []
		for i in cs.get_bone_count():
			if MX_MAP.has(cs.get_bone_name(i)) and sk.find_bone(MX_MAP[cs.get_bone_name(i)]) >= 0: bones.append(cs.get_bone_name(i))
		var ga_ref := {}; var gc_ref := {}
		for b in bones:
			ga_ref[b] = sk.get_bone_global_rest(sk.find_bone(MX_MAP[b])).basis.orthonormalized()
			gc_ref[b] = cs.get_bone_global_rest(cs.find_bone(b)).basis.orthonormalized()
		var child_of := {}      # bone -> its first child that is also baked, with the child's rest direction in the bone's own frame (for the swing fix below)
		for b in bones:
			for j in cs.get_bone_count():
				var cn := cs.get_bone_name(j)
				if cs.get_bone_parent(j) == cs.find_bone(b) and bones.has(cn):
					child_of[b] = [cn, ((gc_ref[b] as Basis).inverse() * (cs.get_bone_global_rest(j).origin - cs.get_bone_global_rest(cs.find_bone(b)).origin)).normalized()]
					break
		var hips_i := sk.find_bone(MX_MAP["Hips"])
		var hips_scale: float = cs.get_bone_global_rest(cs.find_bone("Hips")).origin.y / sk.get_bone_global_rest(hips_i).origin.y
		var t0: float = 0.0; var t1: float = src.length
		var out := Animation.new(); out.length = t1 - t0
		if cname in MX_LOOPS or ClipTable.is_loop(cname): out.loop_mode = Animation.LOOP_LINEAR      # new clips: by the roles their name fits (clip_table.gd)
		var locomotion := cname in MX_LOCOMOTION or ClipTable.is_locomotion(cname)
		var travel := Vector3.ZERO
		var tr := {}
		for b in bones:
			tr[b] = out.add_track(Animation.TYPE_ROTATION_3D); out.track_set_path(tr[b], NodePath("Skeleton3D:" + b))
		var hp := out.add_track(Animation.TYPE_POSITION_3D); out.track_set_path(hp, NodePath("Skeleton3D:Hips"))
		var origin := Vector3.ZERO
		var hips_start := Vector3.ZERO; var hips_last := Vector3.ZERO
		var hips_end_guess := Vector3.ZERO
		sk.reset_bone_poses()
		if locomotion: hips_end_guess = _hips_end(sk, src, hips_i, hips_scale)
		var frames := int(ceil(out.length * FPS))
		for k in frames + 1:
			var t: float = minf(t0 + k / FPS, t1)
			sk.reset_bone_poses()
			for i in src.get_track_count():
				var bi := sk.find_bone(src.track_get_path(i).get_subname(0))
				if bi < 0: continue
				if src.track_get_type(i) == Animation.TYPE_POSITION_3D: sk.set_bone_pose_position(bi, src.position_track_interpolate(i, t))
				elif src.track_get_type(i) == Animation.TYPE_ROTATION_3D: sk.set_bone_pose_rotation(bi, src.rotation_track_interpolate(i, t))
			var gc := {}
			for b in bones:
				var ga := _fk(sk, sk.find_bone(MX_MAP[b])).basis.orthonormalized()
				gc[b] = ga * (ga_ref[b] as Basis).inverse() * (gc_ref[b] as Basis)
				if child_of.has(b):      # the Mixamo rest pose is not the character's (spine curve, arms, feet): point each bone the way the source's bone points, so no constant bend is left
					var cb: String = (child_of[b] as Array)[0]
					var src_dir := (_fk(sk, sk.find_bone(MX_MAP[cb])).origin - _fk(sk, sk.find_bone(MX_MAP[b])).origin).normalized()
					var cur_dir: Vector3 = ((gc[b] as Basis) * ((child_of[b] as Array)[1] as Vector3)).normalized()
					if src_dir.length() > 0.5 and cur_dir.dot(src_dir) < 0.9999: gc[b] = Basis(Quaternion(cur_dir, src_dir)) * (gc[b] as Basis)
				var pi := cs.get_bone_parent(cs.find_bone(b))
				var pb := Basis()
				if pi >= 0:
					var pn := cs.get_bone_name(pi)
					pb = gc[pn] if gc.has(pn) else cs.get_bone_global_rest(pi).basis.orthonormalized()
				out.rotation_track_insert_key(tr[b], t - t0, (pb.inverse() * (gc[b] as Basis)).get_rotation_quaternion())
			var hpos := _fk(sk, hips_i).origin * hips_scale
			if k == 0: origin = Vector3(hpos.x, 0.0, hpos.z); hips_start = origin
			hips_last = Vector3(hpos.x, 0.0, hpos.z)
			var fwd := Vector3(hpos.x, 0.0, hpos.z) - origin            # distance travelled since the first frame
			if locomotion and out.length > 0.0: fwd = fwd - (hips_end_guess - origin) * ((t - t0) / out.length)   # keep the sway, drop the drift
			elif not locomotion: fwd = Vector3(hpos.x - origin.x, 0.0, hpos.z - origin.z)      # one-shots (shoot, death, ...): fall/act in place
			out.position_track_insert_key(hp, t - t0, Vector3(fwd.x if locomotion else 0.0, hpos.y, fwd.z if locomotion else 0.0))
		if locomotion: out.set_meta("speed", snappedf(hips_last.distance_to(hips_start) / maxf(out.length, 0.01), 0.01))      # m/s it was captured at: the game scales the clip by speed / this
		lib.add_animation(cname, out)
		print("baked ", cname, " len=", snappedf(out.length, 0.01), " travel=", snappedf(hips_last.distance_to(hips_start), 0.01), " m  speed=", snappedf(hips_last.distance_to(hips_start) / maxf(out.length, 0.01), 0.01), " m/s")
		scene.free()

# Where the hips end up on the clip's last frame, in the same units as the baked keys (horizontal only).
func _hips_end(sk: Skeleton3D, src: Animation, hips_i: int, scale: float) -> Vector3:
	sk.reset_bone_poses()
	for i in src.get_track_count():
		var bi := sk.find_bone(src.track_get_path(i).get_subname(0))
		if bi < 0: continue
		if src.track_get_type(i) == Animation.TYPE_POSITION_3D: sk.set_bone_pose_position(bi, src.position_track_interpolate(i, src.length))
		elif src.track_get_type(i) == Animation.TYPE_ROTATION_3D: sk.set_bone_pose_rotation(bi, src.rotation_track_interpolate(i, src.length))
	var h := _fk(sk, hips_i).origin * scale
	return Vector3(h.x, 0.0, h.z)

# The ground speed a locomotion clip's feet really move at: the planted foot's horizontal speed (low ankle frames, 90th percentile). Stored on the clip as
# meta "speed" (when the clip has none from root motion) so the game's speed scale (move speed / this) keeps the planted foot still on the ground: no sliding.
func _stamp_foot_speeds(lib: AnimationLibrary, cs: Skeleton3D) -> void:
	var ankles := [cs.find_bone("Ankle_L"), cs.find_bone("Ankle_R")]
	for nm: String in lib.get_animation_list():
		var a := lib.get_animation(nm)
		if not ClipTable.is_locomotion(nm) or a.has_meta("speed"): continue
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
					(per[f] as Array).append([o.y, Vector2(v.x, v.z).length() / dt, absf(v.y) / dt])
				prev[f] = o
			k += 1; t += dt
		var speeds: Array = []      # strict stance: within 4 cm of the lowest ankle and not lifting (walks); a run touches down only briefly, so it falls back to the fast low frames
		var loose: Array = []
		for f in 2:
			var hs: Array = []
			for e in (per[f] as Array): hs.append(e[0])
			hs.sort()
			if hs.is_empty(): continue
			for e in (per[f] as Array):
				if (e[0] as float) <= (hs[0] as float) + 0.04 and (e[2] as float) < 0.3: speeds.append(e[1])
				if (e[0] as float) <= (hs[0] as float) + 0.08 and (e[2] as float) < 0.8: loose.append(e[1])
		var v := 0.0
		if speeds.size() >= 8: speeds.sort(); v = speeds[speeds.size() / 2] as float
		elif loose.size() >= 4: loose.sort(); v = loose[int(loose.size() * 0.9)] as float
		if v < 0.25: continue      # not a travelling clip (an idle variation that matched a movement word)
		a.set_meta("speed", snappedf(v, 0.01))
		print("foot speed ", nm, " = ", a.get_meta("speed"), " m/s")
