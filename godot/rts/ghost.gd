extends RefCounted
# The order-preview ghost: the outline of the unit's real body shape (backlog R2/R6, Men of War look): a pale, flat-shaded,
# semi-transparent low-poly soldier, one shared mesh per pose and ONE shared unshaded material with a gentle pulse in the shader.
# The poses are baked ONCE from the real unit model posed by the real animation clips (stand = rifle aim, crouch = crouched aim, peek = aim leaned out
# past the corner: an interim until a real lean clip exists), then shared by every ghost. If baking is not possible (no renderer, missing clip) the
# code-built boxes below are used. Pooled by preview.gd.
# Facing is -Z, feet at the origin. Poses are data (PARTS): a part is [shape, size, position, rotation_deg].
const BODY_H := {&"stand": 1.8, &"crouch": 1.05, &"peek_l": 1.8, &"peek_r": 1.8}
const SHADER_CODE := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, blend_mix;
uniform vec4 tint : source_color = vec4(0.96, 0.96, 0.9, 1.0);
void fragment() {
	// One flat colour, fully opaque: the layers of the baked body (vest over body, straps) all draw the same colour, so the ghost reads as ONE clean
	// silhouette instead of showing its inner layers through each other. The gentle pulse is in brightness, not in alpha.
	float p = 0.5 + 0.5 * sin(TIME * 3.2);
	ALBEDO = tint.rgb * mix(0.72, 0.98, p);
	ALPHA = 0.9;
}
"""
const Art := preload("res://core/art.gd")
const POSE_CLIPS := {&"stand": "Rifle_Idle_Aiming", &"crouch": "Rifle_Idle_Crouching_Aiming", &"peek_l": "Rifle_Idle_Aiming", &"peek_r": "Rifle_Idle_Aiming"}
const POSE_TIME := 0.4                                 # seconds into the clip to freeze on
const PEEK_SHIFT := 0.0                               # sideways shift of the whole leaning-out pose (feet stay behind the cover: only the lean moves the head) and its lean in degrees
const PEEK_LEAN := 20.0
static var host: Node                                  # a node in the tree to pose the temporary model under (the game's main)
static var baked_from_clips: int = 0                   # how many poses came from real clips (smoke check)
static var _meshes: Dictionary = {}
static var _mat: ShaderMaterial

static func material() -> ShaderMaterial:
	if _mat == null:
		var sh := Shader.new(); sh.code = SHADER_CODE
		_mat = ShaderMaterial.new(); _mat.shader = sh
	return _mat

static func _part(kind: StringName, size: Vector3, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> Array: return [kind, size, pos, rot_deg]

# The upper body (head, torso, arms, rifle) as parts, shifted and tilted for a peek.
static func _upper(y: float, lean_deg: float, shift: float) -> Array:
	var tilt := Vector3(0, 0, lean_deg)
	var o := Vector3(shift, 0, 0)
	return [
		_part(&"sphere", Vector3(0.24, 0.26, 0.24), o + Vector3(0, y + 0.48, 0), tilt),                 # head
		_part(&"box", Vector3(0.42, 0.58, 0.24), o + Vector3(0, y, 0), tilt),                           # torso
		_part(&"box", Vector3(0.10, 0.50, 0.12), o + Vector3(-0.27, y + 0.02, -0.12), Vector3(-50, 0, lean_deg)),   # arms held forward on the rifle
		_part(&"box", Vector3(0.10, 0.50, 0.12), o + Vector3(0.20, y + 0.02, -0.18), Vector3(-60, 0, lean_deg)),
		_part(&"box", Vector3(0.06, 0.09, 0.78), o + Vector3(0.10, y + 0.02, -0.42), Vector3(0, 0, lean_deg)),     # rifle
	]

static func _parts(pose: StringName) -> Array:
	match pose:
		&"crouch":
			var out := _upper(0.55, 0.0, 0.0)
			out.append(_part(&"box", Vector3(0.16, 0.42, 0.20), Vector3(-0.11, 0.52, -0.16), Vector3(-65, 0, 0)))    # thighs forward
			out.append(_part(&"box", Vector3(0.16, 0.42, 0.20), Vector3(0.11, 0.52, -0.16), Vector3(-65, 0, 0)))
			out.append(_part(&"box", Vector3(0.14, 0.42, 0.16), Vector3(-0.11, 0.22, -0.34), Vector3(10, 0, 0)))     # shins
			out.append(_part(&"box", Vector3(0.14, 0.42, 0.16), Vector3(0.11, 0.22, -0.34), Vector3(10, 0, 0)))
			return out
		&"peek_l", &"peek_r":
			var s := -1.0 if pose == &"peek_l" else 1.0
			var out2 := _upper(1.18, -18.0 * s, 0.28 * s)                                                          # leaning out past the edge
			out2.append(_part(&"box", Vector3(0.15, 0.86, 0.18), Vector3(-0.10, 0.43, 0), Vector3.ZERO))
			out2.append(_part(&"box", Vector3(0.15, 0.86, 0.18), Vector3(0.10, 0.43, 0), Vector3.ZERO))
			return out2
		_:
			var out3 := _upper(1.18, 0.0, 0.0)
			out3.append(_part(&"box", Vector3(0.15, 0.86, 0.18), Vector3(-0.10, 0.43, 0), Vector3.ZERO))
			out3.append(_part(&"box", Vector3(0.15, 0.86, 0.18), Vector3(0.10, 0.43, 0), Vector3.ZERO))
			return out3

# One merged low-poly mesh per pose, built once and shared by every ghost.
static func mesh_for(pose: StringName) -> ArrayMesh:
	if _meshes.has(pose): return _meshes[pose]
	var baked := _bake(pose)
	if baked != null: _meshes[pose] = baked; baked_from_clips += 1; return baked
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Array in _parts(pose):
		var m: Mesh
		if p[0] == &"sphere":
			var sm := SphereMesh.new(); sm.radius = 0.5; sm.height = 1.0; sm.radial_segments = 8; sm.rings = 4; m = sm
		else:
			var bm := BoxMesh.new(); bm.size = Vector3.ONE; m = bm
		var rd: Vector3 = p[3]
		var basis := Basis.from_euler(Vector3(deg_to_rad(rd.x), deg_to_rad(rd.y), deg_to_rad(rd.z))).scaled(p[1] as Vector3)
		st.append_from(m, 0, Transform3D(basis, p[2] as Vector3))
	st.generate_normals()
	var am := st.commit()
	_meshes[pose] = am
	return am

# Poses the real model with the real clip, frozen, and merges its skinned surfaces into one mesh (feet at the origin, facing -Z).
static func _bake(pose: StringName) -> ArrayMesh:
	if host == null or not is_instance_valid(host) or not host.is_inside_tree() or not POSE_CLIPS.has(pose): return null
	var lib := load(Art.ANIMS) as AnimationLibrary
	var clip: String = POSE_CLIPS[pose]
	if lib == null or not lib.has_animation(clip): return null
	var root := Node3D.new(); root.visible = false; host.add_child(root)
	var vis := Art.visual("chr.squad.1"); vis.rotation.y = PI; root.add_child(vis)
	var sk := vis.find_child("Skeleton3D", true, false) as Skeleton3D
	var ap := AnimationPlayer.new(); vis.add_child(ap); ap.add_animation_library("", lib)
	var out: ArrayMesh = null
	if sk != null:
		ap.play(clip); ap.seek(POSE_TIME, true); ap.advance(0.0); sk.force_update_all_bone_transforms()
		var tilt := Basis.IDENTITY; var shift := Vector3.ZERO
		if pose == &"peek_l" or pose == &"peek_r":
			var sgn := -1.0 if pose == &"peek_l" else 1.0
			tilt = Basis(Vector3(0, 0, 1), deg_to_rad(-PEEK_LEAN * sgn)); shift = Vector3(PEEK_SHIFT * sgn, 0, 0)
		var turn := Basis.from_euler(Vector3(0, PI, 0))                                  # the model is turned to face -Z, like the real unit
		var skel_to_vis := vis.global_transform.affine_inverse() * sk.global_transform
		var bone_xf: Array[Transform3D] = []
		for bi in sk.get_bone_count(): bone_xf.append(sk.get_bone_global_pose(bi))
		out = ArrayMesh.new()
		for mi: Node in vis.find_children("*", "MeshInstance3D", true, false):
			var m3 := mi as MeshInstance3D
			var msh := m3.mesh as ArrayMesh
			if msh == null or not m3.visible: continue                                   # the model carries every outfit mesh; only the shown one is the body
			var skin: Skin = m3.skin if m3.skin != null else sk.create_skin_from_rest_transforms()
			var m_to_skel := sk.global_transform.affine_inverse() * m3.global_transform
			var anc := m3.get_parent()                                                   # a helmet or pack rides a bone attachment: follow that bone's posed transform
			while anc != null and anc != vis and not (anc is BoneAttachment3D): anc = anc.get_parent()
			if anc is BoneAttachment3D and (anc as BoneAttachment3D).get_bone_idx() >= 0:
				var bi_a := (anc as BoneAttachment3D).get_bone_idx()
				m_to_skel = bone_xf[bi_a] * ((anc as BoneAttachment3D).global_transform.affine_inverse() * m3.global_transform)
			for si in msh.get_surface_count():
				var arrs := msh.surface_get_arrays(si)
				var verts: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX]
				var bones: PackedInt32Array = arrs[Mesh.ARRAY_BONES] if arrs[Mesh.ARRAY_BONES] != null else PackedInt32Array()
				var wts: PackedFloat32Array = arrs[Mesh.ARRAY_WEIGHTS] if arrs[Mesh.ARRAY_WEIGHTS] != null else PackedFloat32Array()
				var per := 4 if bones.size() == verts.size() * 4 else 8
				var posed := PackedVector3Array(); posed.resize(verts.size())
				for k in verts.size():
					var acc := Vector3.ZERO; var tot := 0.0
					if bones.size() >= (k + 1) * per:
						for j in per:
							var w := wts[k * per + j]
							if w <= 0.0: continue
							var bind := bones[k * per + j]
							var bone := skin.get_bind_bone(bind) if skin.get_bind_bone(bind) >= 0 else sk.find_bone(skin.get_bind_name(bind))
							if bone < 0 or bone >= bone_xf.size(): continue
							acc += w * ((bone_xf[bone] * skin.get_bind_pose(bind)) * verts[k]); tot += w
					posed[k] = (acc / tot) if tot > 0.0 else (m_to_skel * verts[k])
					posed[k] = (tilt * (turn * (skel_to_vis * posed[k]))) + shift
				var na: Array = []; na.resize(Mesh.ARRAY_MAX)
				na[Mesh.ARRAY_VERTEX] = posed; na[Mesh.ARRAY_INDEX] = arrs[Mesh.ARRAY_INDEX]
				out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, na)
		if out.get_surface_count() == 0 or out.get_aabb().size.y < 0.5: out = null          # nothing usable: use the boxes instead
	root.queue_free()
	return out

# Which pose a plan entry shows: crouched behind low cover, leaning out at a corner, standing otherwise.
static func pose_of(cover: bool, kind: StringName, peek: float) -> StringName:
	if not cover: return &"stand"
	if kind == &"low": return &"crouch"
	if peek < -0.5: return &"peek_l"
	if peek > 0.5: return &"peek_r"
	return &"crouch" if kind == &"low" else &"stand"
