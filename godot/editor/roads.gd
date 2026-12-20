extends RefCounted
# Road tool data and build. A road object is a polyline (extra.pts [[x,z],...], extra.width = lanes of 5 m tiles, default 2).
# tiles() turns it into tile records (pure data, testable); node() draws them with one MultiMesh per piece (3 draw calls for a whole road).
# Pieces are the Apocalypse pack's 5 m tiles (origin at a corner: they cover x 0..5, z -5..0): SM_Env_Road_01..04 for the lanes and
# SM_Env_Sidewalk_Straight_01 on both sides. Placeholders for junction and curve pieces: tiles simply overlap at bends.
const BASE := "res://Assets/Synty/PolygonApocalypse/Prefabs/Environment/"
const TILE := 5.0
const LANE_PIECES := ["SM_Env_Road_01", "SM_Env_Road_02", "SM_Env_Road_03", "SM_Env_Road_04"]
const SIDE_PIECE := "SM_Env_Sidewalk_Straight_01"
const Y := 0.02                       # a hair above the ground chunks (no z-fight)

# [{piece, centre: Vector3, yaw, zscale}]
static func tiles(pts: Array, lanes: int = 2, sidewalks: bool = true) -> Array:
	var out: Array = []
	for si in pts.size() - 1:
		var a := Vector3((pts[si] as Array)[0], Y, (pts[si] as Array)[1]); var b := Vector3((pts[si + 1] as Array)[0], Y, (pts[si + 1] as Array)[1])
		var len := a.distance_to(b)
		if len < 0.5: continue
		var d := (b - a) / len; var yaw := atan2(-d.x, -d.z)
		var basis := Basis(Vector3.UP, yaw); var right := basis.x
		var n := maxi(1, roundi(len / TILE)); var zs := len / (TILE * n)
		for i in n:
			var c := a + d * ((i + 0.5) * len / n)
			for l in lanes:
				var off := (l - (lanes - 1) * 0.5) * TILE
				out.append({"piece": LANE_PIECES[(si * 7 + i * 3 + l) % LANE_PIECES.size()], "centre": c + right * off, "yaw": yaw, "zscale": zs})
			if sidewalks:
				var so := (lanes * 0.5 + 0.5) * TILE
				out.append({"piece": SIDE_PIECE, "centre": c + right * so, "yaw": yaw, "zscale": zs})
				out.append({"piece": SIDE_PIECE, "centre": c - right * so, "yaw": yaw + PI, "zscale": zs})
	return out

# One MeshInstance per piece kind, each a MultiMesh of all its tiles. Returns an empty Node3D when the art is missing.
static func node(tile_list: Array) -> Node3D:
	var root := Node3D.new(); var by_piece := {}
	for t: Dictionary in tile_list:
		if not by_piece.has(t["piece"]): by_piece[t["piece"]] = []
		(by_piece[t["piece"]] as Array).append(t)
	for piece: String in by_piece:
		var path := BASE + piece + ".tscn"
		if not ResourceLoader.exists(path): continue
		var src := (load(path) as PackedScene).instantiate() as MeshInstance3D
		if src == null or src.mesh == null: continue
		var list: Array = by_piece[piece]
		var msh := src.mesh.duplicate() as Mesh                          # the prefab sets its materials as per-surface overrides on the node: copy them onto the mesh
		for si in msh.get_surface_count():
			var mat := src.get_surface_override_material(si)
			if mat != null: msh.surface_set_material(si, mat)
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = msh; mm.instance_count = list.size()
		for i in list.size(): mm.set_instance_transform(i, tile_xform(list[i] as Dictionary))
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm
		if src.material_override: mi.material_override = src.material_override
		root.add_child(mi); src.free()
	return root

# Where a tile's mesh goes: its origin is a corner (the piece covers x 0..5, z -5..0), so the middle lands on `centre`.
static func tile_xform(t: Dictionary) -> Transform3D:
	var yaw := t["yaw"] as float; var zs := t["zscale"] as float
	var bs := Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(1, 1, zs))
	return Transform3D(bs, (t["centre"] as Vector3) + Basis(Vector3.UP, yaw) * Vector3(-TILE * 0.5, 0, TILE * 0.5 * zs))

# Distance from point (x,z) to the polyline, for picking and junction snapping.
static func dist_to(pts: Array, x: float, z: float) -> float:
	var best := 1e18; var p := Vector2(x, z)
	for i in pts.size() - 1:
		var a := Vector2((pts[i] as Array)[0], (pts[i] as Array)[1]); var b := Vector2((pts[i + 1] as Array)[0], (pts[i + 1] as Array)[1])
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)))
	return best
