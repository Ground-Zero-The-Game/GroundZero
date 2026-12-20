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

static func flat_heights(h: float = 0.0) -> PackedFloat32Array:
	var a := PackedFloat32Array(); a.resize(N * N); a.fill(h); return a

static func heights_of(o: Dictionary) -> PackedFloat32Array:
	var ex := o.get("extra", {}) as Dictionary
	var src: Variant = ex.get("heights", [])
	var a := PackedFloat32Array(); a.resize(N * N)
	if src is PackedFloat32Array and (src as PackedFloat32Array).size() == N * N: return src as PackedFloat32Array
	if src is Array and (src as Array).size() == N * N:
		for i in N * N: a[i] = float((src as Array)[i])
	return a

static func footprint(o: Dictionary) -> Rect2:
	var p := o["pos"] as Array; var s := float((o.get("extra", {}) as Dictionary).get("size", SIZE))
	return Rect2(float(p[0]) - s * 0.5, float(p[2]) - s * 0.5, s, s)

# Builds the node for a record (not yet in the tree).
static func build(o: Dictionary) -> Node3D:
	var root := Node3D.new(); root.name = "Terrain_%d" % int(o["id"]); root.set_meta("terrain", true)
	var mi := MeshInstance3D.new(); mi.name = "Mesh"; root.add_child(mi)
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.36, 0.45, 0.27); mat.roughness = 1.0       # placeholder grass colour (rule 1)
	mi.material_override = mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var body := StaticBody3D.new(); body.name = "Body"; body.collision_layer = 1; body.collision_mask = 0; root.add_child(body)
	var cs := CollisionShape3D.new(); cs.name = "Shape"; cs.shape = HeightMapShape3D.new(); body.add_child(cs)
	apply(root, o)
	return root

# (Re)builds everything from the record.
static func apply(root: Node3D, o: Dictionary) -> void:
	var p := o["pos"] as Array
	root.position = Vector3(float(p[0]), 0.0, float(p[2]))
	var h := heights_of(o)
	var st := {"verts": PackedVector3Array(), "norms": PackedVector3Array()}
	_fill_arrays(h, st)
	_set_mesh(root, st)
	var hs := (root.get_node("Body/Shape") as CollisionShape3D).shape as HeightMapShape3D
	hs.map_width = N; hs.map_depth = N; hs.map_data = h
	root.set_meta("arrays", st)
	_water(root, float((o.get("extra", {}) as Dictionary).get("water", NO_WATER)))

# Brush fast path: only the rows in `dirty` (x, y = sample column/row, size = columns/rows) are recomputed. Does not touch the map record.
static func preview(root: Node3D, h: PackedFloat32Array, dirty: Rect2i) -> void:
	if h.size() != N * N: return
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
