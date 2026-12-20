extends RefCounted
# The order-preview ghost: the outline of the unit's real body shape (backlog R2/R6, Men of War look): a pale, flat-shaded,
# semi-transparent low-poly soldier, one shared mesh per pose and ONE shared unshaded material with a gentle pulse in the shader.
# No skeleton, IK or animation: a baked static pose (stand, crouch, peek left or right at a corner). Pooled by preview.gd.
# Facing is -Z, feet at the origin. Poses are data (PARTS): a part is [shape, size, position, rotation_deg].
const BODY_H := {&"stand": 1.8, &"crouch": 1.05, &"peek_l": 1.8, &"peek_r": 1.8}
const SHADER_CODE := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, blend_mix;
uniform vec4 tint : source_color = vec4(0.96, 0.96, 0.9, 1.0);
void fragment() {
	float p = 0.5 + 0.5 * sin(TIME * 3.2);
	ALBEDO = tint.rgb;
	ALPHA = mix(0.30, 0.55, p);
}
"""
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

# Which pose a plan entry shows: crouched behind low cover, leaning out at a corner, standing otherwise.
static func pose_of(cover: bool, kind: StringName, peek: float) -> StringName:
	if not cover: return &"stand"
	if kind == &"low": return &"crouch"
	if peek < -0.5: return &"peek_l"
	if peek > 0.5: return &"peek_r"
	return &"crouch" if kind == &"low" else &"stand"
