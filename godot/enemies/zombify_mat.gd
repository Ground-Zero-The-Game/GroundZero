extends RefCounted
# The zombify overlay (docs/design-zombie-looks.md): a tint mottled like dirt, plus patchy blood that gathers on the chest, mouth and hands.
# The patches are placed by the vertex's REST-pose position (stored once per mesh in CUSTOM0, shared by every zombie with that outfit), so they stay
# where they are while the body moves. Per zombie only an instance uniform (the noise seed) differs; materials are shared per look.
static var _meshes := {}          # source mesh -> copy with CUSTOM0 = rest position
static var _mats := {}
static var _shader: Shader

const CODE := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;
uniform vec4 tint : source_color;
uniform vec4 blood : source_color;
uniform float amount = 0.0;
instance uniform float seed = 0.0;
varying vec3 rest;
void vertex() { rest = CUSTOM0.xyz; }
float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float noise(vec3 x) { vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z); }
void fragment() {
	float dirt = noise(rest * 6.0 + seed);
	float a = tint.a * (0.65 + 0.7 * dirt);
	vec3 col = tint.rgb * (0.8 + 0.4 * noise(rest * 14.0 + seed * 2.0));
	float zone = max(max(1.0 - smoothstep(0.1, 0.32, length(rest - vec3(0.0, 1.32, 0.12))),
		1.0 - smoothstep(0.04, 0.16, length(rest - vec3(0.0, 1.6, 0.12)))), smoothstep(0.55, 0.72, abs(rest.x)) * (1.0 - smoothstep(0.76, 0.9, abs(rest.x))) * 0.6);      // hands: less of it, fading toward the fingers
	float spot = noise(rest * 11.0 + seed * 3.0) * 0.65 + noise(rest * 27.0 + seed) * 0.35;
	float b = smoothstep(0.02, 0.1, spot - (0.78 - 0.45 * amount * (0.25 + 0.75 * zone))) * step(0.001, amount);
	ALBEDO = mix(col, blood.rgb, b);
	ALPHA = mix(a, blood.a, b);
}
"""

static func material(tint: Color, blood: Color, amount: float) -> ShaderMaterial:
	var key := "%s_%s_%d" % [tint.to_html(), blood.to_html(), int(amount * 4.0)]
	if _mats.has(key): return _mats[key] as ShaderMaterial
	if _shader == null: _shader = Shader.new(); _shader.code = CODE
	var m := ShaderMaterial.new(); m.shader = _shader
	m.set_shader_parameter("tint", tint); m.set_shader_parameter("blood", blood); m.set_shader_parameter("amount", amount)
	_mats[key] = m
	return m

# Gives a mesh instance a copy of its mesh that also carries the rest-pose position (cached per source mesh). Leaves it alone if it cannot.
static func prepare(mi: MeshInstance3D) -> void:
	var src := mi.mesh as ArrayMesh
	if src == null or src.has_meta("has_rest") or src.get_blend_shape_count() > 0: return
	if not _meshes.has(src):
		var out := ArrayMesh.new()
		for s in src.get_surface_count():
			var arr := src.surface_get_arrays(s)
			var v := arr[Mesh.ARRAY_VERTEX] as PackedVector3Array
			if v.is_empty(): return
			var rest := PackedFloat32Array(); rest.resize(v.size() * 3)
			for i in v.size(): rest[i * 3] = v[i].x; rest[i * 3 + 1] = v[i].y; rest[i * 3 + 2] = v[i].z
			arr[Mesh.ARRAY_CUSTOM0] = rest
			var flags: int = Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
			if (arr[Mesh.ARRAY_BONES] as PackedInt32Array).size() == v.size() * 8: flags |= Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
			out.add_surface_from_arrays(src.surface_get_primitive_type(s), arr, [], {}, flags)
			out.surface_set_material(s, src.surface_get_material(s))
		out.set_meta("has_rest", true)
		_meshes[src] = out
	mi.mesh = _meshes[src] as ArrayMesh
