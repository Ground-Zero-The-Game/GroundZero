extends RefCounted
# One editable terrain cell (M5): a square patch of heightmap, made from a map record
#   {kind "terrain", art "terrain.cell", pos [cx, 0, cz] = centre, extra {size: 128.0, res: 1.0, heights: 129*129 floats (row-major z then x, metres), water: -1000.0 = none}}.
# Node layout: Node3D "Terrain_<id>" at the cell centre -> MeshInstance3D "Mesh" (smooth shaded, grass colour placeholder), StaticBody3D "Body" (layer 1,
# HeightMapShape3D, so rays, the player and the navmesh bake treat it as ground) and, when water >= -999, MeshInstance3D "Water" (one translucent plane).
# map_world hides the baked land plates under a cell (they stay in the map, only their node is hidden) and asks the navmesh to rebake.
const SIZE := 128.0
const RES := 1.0
const N := 129                       # samples per side (size / res + 1)
const NO_WATER := -1000.0
const SPLAT := 64                    # splat map texels per side (2 m per texel on a 128 m cell), 4 layers RGBA8: grass, dirt, sand, rock (same data as editor/terrain_brush.gd)
const LAYERS := ["grass", "dirt", "sand", "rock"]
# Layer colours sampled from the Synty atlas at the UVs of the city's own ground pieces (the same look as the city): see editor/terrain_brush.gd LAYER_COLORS.
const COLORS := [Color("656f45"), Color("686050"), Color("ad9a84"), Color("5a5d5a")]
const SHADER_CODE := """
shader_type spatial;
render_mode cull_back;
uniform sampler2D splat : filter_linear, repeat_disable;
uniform vec3 c0 : source_color; uniform vec3 c1 : source_color; uniform vec3 c2 : source_color; uniform vec3 c3 : source_color;
varying vec2 suv;
void vertex() { suv = (VERTEX.xz + vec2(64.0)) / 128.0; }
void fragment() {
	vec4 w = texture(splat, suv);
	ALBEDO = c0 * w.r + c1 * w.g + c2 * w.b + c3 * w.a;
	ROUGHNESS = 1.0;
}
"""
static var _shader: Shader

static func flat_heights(h: float = 0.0) -> PackedFloat32Array:
	var a := PackedFloat32Array(); a.resize(N * N); a.fill(h); return a

# A record with no (valid) heights array is flat ground at 0 m: it takes the cheap path (a 2-triangle plane and one box collider) instead of a 16k-vertex mesh and a heightfield.
static func is_flat(o: Dictionary) -> bool:
	var src: Variant = (o.get("extra", {}) as Dictionary).get("heights", [])
	return not ((src is PackedFloat32Array and (src as PackedFloat32Array).size() == N * N) or (src is Array and (src as Array).size() == N * N))

static func heights_of(o: Dictionary) -> PackedFloat32Array:
	var ex := o.get("extra", {}) as Dictionary
	var src: Variant = ex.get("heights", [])
	var a := PackedFloat32Array(); a.resize(N * N)
	if src is PackedFloat32Array and (src as PackedFloat32Array).size() == N * N: return src as PackedFloat32Array
	if src is Array and (src as Array).size() == N * N:
		for i in N * N: a[i] = float((src as Array)[i])
	return a

# Ground height at a world point inside a cell record (bilinear on its heights); NAN outside.
static func height_at(o: Dictionary, x: float, z: float, h: PackedFloat32Array) -> float:
	var p := o["pos"] as Array; var lx := x - float(p[0]) + SIZE * 0.5; var lz := z - float(p[2]) + SIZE * 0.5
	if lx < 0.0 or lz < 0.0 or lx > SIZE or lz > SIZE: return NAN
	var ix := mini(int(lx / RES), N - 2); var iz := mini(int(lz / RES), N - 2); var fx := lx / RES - ix; var fz := lz / RES - iz
	return lerpf(lerpf(h[iz * N + ix], h[iz * N + ix + 1], fx), lerpf(h[(iz + 1) * N + ix], h[(iz + 1) * N + ix + 1], fx), fz)

static func footprint(o: Dictionary) -> Rect2:
	var p := o["pos"] as Array; var s := float((o.get("extra", {}) as Dictionary).get("size", SIZE))
	return Rect2(float(p[0]) - s * 0.5, float(p[2]) - s * 0.5, s, s)

# The 4-layer splat of a record as RGBA8 bytes: extra.splat_b64 when present, else the whole cell in extra.surface (default grass; snow/mud have no layer yet: rock).
static func splat_of(o: Dictionary) -> PackedByteArray:
	var ex := o.get("extra", {}) as Dictionary
	var b64 := str(ex.get("splat_b64", ""))
	if b64 != "":
		var a := Marshalls.base64_to_raw(b64)
		if a.size() == SPLAT * SPLAT * 4: return a
	var li := LAYERS.find(str(ex.get("surface", "grass")))
	if li < 0: li = 3 if str(ex.get("surface", "")) in ["snow", "mud", "stone"] else 0
	var f := PackedByteArray(); f.resize(SPLAT * SPLAT * 4)
	for t in SPLAT * SPLAT: f[t * 4 + li] = 255
	return f

static func _material(splat: PackedByteArray) -> ShaderMaterial:
	if _shader == null: _shader = Shader.new(); _shader.code = SHADER_CODE
	var m := ShaderMaterial.new(); m.shader = _shader
	m.set_shader_parameter("splat", ImageTexture.create_from_image(Image.create_from_data(SPLAT, SPLAT, false, Image.FORMAT_RGBA8, splat)))
	for i in 4: m.set_shader_parameter("c%d" % i, COLORS[i])
	return m

# Builds the node for a record (not yet in the tree).
static func build(o: Dictionary) -> Node3D:
	var root := Node3D.new(); root.name = "Terrain_%d" % int(o["id"]); root.set_meta("terrain", true)
	var mi := MeshInstance3D.new(); mi.name = "Mesh"; root.add_child(mi)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var body := StaticBody3D.new(); body.name = "Body"; body.collision_layer = 1; body.collision_mask = 0; root.add_child(body)
	var cs := CollisionShape3D.new(); cs.name = "Shape"; cs.shape = HeightMapShape3D.new(); body.add_child(cs)
	apply(root, o)
	return root

# (Re)builds everything from the record.
static func apply(root: Node3D, o: Dictionary) -> void:
	var p := o["pos"] as Array
	root.position = Vector3(float(p[0]), 0.0, float(p[2]))
	if is_flat(o):
		_set_flat(root); (root.get_node("Mesh") as MeshInstance3D).material_override = _material(splat_of(o))
		_water(root, float((o.get("extra", {}) as Dictionary).get("water", NO_WATER))); return
	root.set_meta("flat", false)
	var h := heights_of(o)
	var st := {"verts": PackedVector3Array(), "norms": PackedVector3Array()}
	_fill_arrays(h, st)
	_set_mesh(root, st)
	(root.get_node("Mesh") as MeshInstance3D).material_override = _material(splat_of(o))
	var cs := root.get_node("Body/Shape") as CollisionShape3D
	if not (cs.shape is HeightMapShape3D): cs.shape = HeightMapShape3D.new(); cs.position = Vector3.ZERO
	var hs := cs.shape as HeightMapShape3D
	hs.map_width = N; hs.map_depth = N; hs.map_data = h
	root.set_meta("arrays", st)
	_water(root, float((o.get("extra", {}) as Dictionary).get("water", NO_WATER)))

# Brush fast path: only the rows in `dirty` (x, y = sample column/row, size = columns/rows) are recomputed. Does not touch the map record.
static func preview(root: Node3D, h: PackedFloat32Array, dirty: Rect2i) -> void:
	if h.size() != N * N: return
	if root.get_meta("flat", false):                         # a flat cell is being sculpted: switch it to the full heightfield first
		root.set_meta("flat", false); root.remove_meta("arrays")
		var cs0 := root.get_node("Body/Shape") as CollisionShape3D
		cs0.shape = HeightMapShape3D.new(); cs0.position = Vector3.ZERO
		(cs0.shape as HeightMapShape3D).map_width = N; (cs0.shape as HeightMapShape3D).map_depth = N
		dirty = Rect2i(0, 0, N, N)
	var st: Dictionary = root.get_meta("arrays") if root.has_meta("arrays") else {"verts": PackedVector3Array(), "norms": PackedVector3Array()}
	if (st["verts"] as PackedVector3Array).size() != N * N: _fill_arrays(h, st)
	else:
		var r0 := clampi(dirty.position.y - 1, 0, N - 1); var r1 := clampi(dirty.end.y + 1, 0, N - 1)
		var c0 := clampi(dirty.position.x - 1, 0, N - 1); var c1 := clampi(dirty.end.x + 1, 0, N - 1)
		_fill_arrays(h, st, r0, r1, c0, c1)
	_set_mesh(root, st)
	var hs := (root.get_node("Body/Shape") as CollisionShape3D).shape as HeightMapShape3D
	hs.map_data = h
	root.set_meta("arrays", st)

# Paint brush fast path: swap the splat texture's pixels (dirty rect in texels is accepted for symmetry; the texture is 16 KB, so it is just re-uploaded).
static func paint_preview(root: Node3D, splat: PackedByteArray, _dirty: Rect2i) -> void:
	if splat.size() != SPLAT * SPLAT * 4: return
	var m := (root.get_node("Mesh") as MeshInstance3D).material_override as ShaderMaterial
	if m == null: return
	root.set_meta("splat", splat)                         # kept for callers and tests (the headless renderer cannot read textures back)
	var tex := m.get_shader_parameter("splat") as ImageTexture
	tex.update(Image.create_from_data(SPLAT, SPLAT, false, Image.FORMAT_RGBA8, splat))

# Flat fast path: one 128 m plane (2 triangles) and one box collider with its top at y = 0.
static func _set_flat(root: Node3D) -> void:
	root.set_meta("flat", true)
	var mi := root.get_node("Mesh") as MeshInstance3D
	var pm := PlaneMesh.new(); pm.size = Vector2(SIZE, SIZE); mi.mesh = pm
	var cs := root.get_node("Body/Shape") as CollisionShape3D
	var bx := BoxShape3D.new(); bx.size = Vector3(SIZE, 1.0, SIZE); cs.shape = bx; cs.position = Vector3(0, -0.5, 0)

static func _fill_arrays(h: PackedFloat32Array, st: Dictionary, r0: int = 0, r1: int = N - 1, c0: int = 0, c1: int = N - 1) -> void:
	var v: PackedVector3Array = st["verts"]; var nm: PackedVector3Array = st["norms"]
	if v.size() != N * N: v.resize(N * N); nm.resize(N * N); r0 = 0; r1 = N - 1; c0 = 0; c1 = N - 1
	var half := SIZE * 0.5
	for z in range(r0, r1 + 1):
		for x in range(c0, c1 + 1):
			var i := z * N + x
			v[i] = Vector3(x * RES - half, h[i], z * RES - half)
			var hl := h[z * N + maxi(x - 1, 0)]; var hr := h[z * N + mini(x + 1, N - 1)]
			var hu := h[maxi(z - 1, 0) * N + x]; var hd := h[mini(z + 1, N - 1) * N + x]
			nm[i] = Vector3(hl - hr, 2.0 * RES, hu - hd).normalized()
	st["verts"] = v; st["norms"] = nm

static func _set_mesh(root: Node3D, st: Dictionary) -> void:
	var mi := root.get_node("Mesh") as MeshInstance3D
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = st["verts"]; arr[Mesh.ARRAY_NORMAL] = st["norms"]
	if not root.has_meta("index"):
		var idx := PackedInt32Array(); idx.resize((N - 1) * (N - 1) * 6); var k := 0
		for z in N - 1:
			for x in N - 1:
				var a := z * N + x; var b := a + 1; var c := a + N; var d := c + 1
				idx[k] = a; idx[k + 1] = b; idx[k + 2] = c; idx[k + 3] = b; idx[k + 4] = d; idx[k + 5] = c; k += 6
		root.set_meta("index", idx)
	arr[Mesh.ARRAY_INDEX] = root.get_meta("index")
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mi.mesh = m

static func _water(root: Node3D, level: float) -> void:
	var w := root.get_node_or_null("Water") as MeshInstance3D
	if level <= NO_WATER + 1.0:
		if w: w.queue_free()
		return
	if w == null:
		w = MeshInstance3D.new(); w.name = "Water"; root.add_child(w)
		var pm := PlaneMesh.new(); pm.size = Vector2(SIZE, SIZE); w.mesh = pm
		var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.2, 0.4, 0.55, 0.6); mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; w.material_override = mat
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.position = Vector3(0, level, 0)
