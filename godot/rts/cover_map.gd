extends RefCounted
# Baked cover points (user, Dec 21: "all the obstacles on the road and everything, as many as we can get"). Built ONCE from the colliders of
# the level (cars, walls, barriers, crates, bins, rubble, fences, building corners ... anything solid on layer 1), not hand-placed and not by
# probing every time. Each solid shape gives a ring of points around its footprint, a little off its face, with the outward normal, a height
# class (crouch cover from 0.9 m, full cover from 1.6 m) and a flag at its corners (the unit leans out around the corner there).
# Query: the spots near a place that have an obstacle between them and the threat (outward normal pointing away from the threat).
# Dynamic bodies (a sandbag wall just built) are added with add_body(); freed ones drop out on query.
const CELL := 8.0                     # spatial hash cell (metres)
const HUG := 0.55                     # stand this far off the face
const HUG_LOW := 0.7                  # behind a low obstacle the unit kneels with one leg forward: stand a little further back (still within the 0.5-0.8 m hugging range)
const EDGE_STEP := 1.6                # a point every so many metres along a face
const MIN_LOW := 0.9                  # crouch cover
const MIN_HIGH := 1.6                 # full cover
const MAX_FOOTPRINT := 70.0           # bigger shapes (terrain, the ground) are not obstacles
const MAX_PER_CELL := 80              # budget: cap per cell
const DEDUP := 0.7                    # near-duplicate points merge
const MAX_FACES := 30000              # concave shapes with more triangles than this are skipped

static var cells: Dictionary = {}     # Vector2i -> Array[Dictionary]
static var _seen: Dictionary = {}     # Vector4i (DEDUP grid + facing quadrant) -> instance id of the body that put the point there
static var count: int = 0
static var shapes_used: int = 0
static var baked: bool = false
static var bake_ms: float = 0.0

static func clear() -> void:
	cells.clear(); _seen.clear(); count = 0; shapes_used = 0; baked = false

# Bake every static collider under `root` (the level). Returns the number of points.
static func bake(root: Node) -> int:
	var t0 := Time.get_ticks_usec()
	clear()
	for n: Node in root.find_children("*", "CollisionShape3D", true, false): add_shape(n as CollisionShape3D)
	baked = true; bake_ms = (Time.get_ticks_usec() - t0) / 1000.0
	return count

# A body added later (a built wall, a spawned vehicle): its shapes join the map.
static func add_body(body: Node) -> void:
	for n: Node in body.find_children("*", "CollisionShape3D", true, false): add_shape(n as CollisionShape3D, true)

static func _local_aabb(sh: Shape3D) -> AABB:
	if sh is BoxShape3D: var s := (sh as BoxShape3D).size; return AABB(-s * 0.5, s)
	if sh is CylinderShape3D:
		var c := sh as CylinderShape3D; return AABB(Vector3(-c.radius, -c.height * 0.5, -c.radius), Vector3(c.radius * 2.0, c.height, c.radius * 2.0))
	if sh is CapsuleShape3D:
		var k := sh as CapsuleShape3D; return AABB(Vector3(-k.radius, -k.height * 0.5, -k.radius), Vector3(k.radius * 2.0, k.height, k.radius * 2.0))
	if sh is ConvexPolygonShape3D:
		var pts := (sh as ConvexPolygonShape3D).points
		if pts.is_empty(): return AABB()
		var lo := pts[0]; var hi := pts[0]
		for p in pts: lo = lo.min(p); hi = hi.max(p)
		return AABB(lo, hi - lo)
	if sh is ConcavePolygonShape3D:
		var f := (sh as ConcavePolygonShape3D).get_faces()
		if f.is_empty() or f.size() > MAX_FACES * 3: return AABB()
		var lo2 := f[0]; var hi2 := f[0]
		for p in f: lo2 = lo2.min(p); hi2 = hi2.max(p)
		return AABB(lo2, hi2 - lo2)
	return AABB()

static func add_shape(cs: CollisionShape3D, runtime: bool = false) -> void:
	if cs == null or cs.disabled or cs.shape == null or not cs.is_inside_tree(): return
	var body := cs.get_parent()
	if not (body is StaticBody3D): return                       # units, bullets, zombies move: only fixed things are cover
	if ((body as StaticBody3D).collision_layer & 1) == 0: return
	var la := _local_aabb(cs.shape)
	if la.size.x < 0.25 or la.size.z < 0.25: return
	var gt := cs.global_transform
	# world height of the shape: transform the 8 corners
	var lo_y := 1e9; var hi_y := -1e9
	for i in 8:
		var wy := (gt * la.get_endpoint(i)).y
		lo_y = minf(lo_y, wy); hi_y = maxf(hi_y, wy)
	if hi_y - lo_y < MIN_LOW: return
	var c0 := gt * la.get_center()
	# world footprint size on the ground plane (an upper bound for "is this the ground / a whole landscape")
	var wx := 0.0; var wz := 0.0
	for i in 8:
		var p := gt * la.get_endpoint(i)
		wx = maxf(wx, absf(p.x - c0.x) * 2.0); wz = maxf(wz, absf(p.z - c0.z) * 2.0)
	if wx > MAX_FOOTPRINT or wz > MAX_FOOTPRINT: return
	var kind: StringName = &"high" if hi_y - lo_y >= MIN_HIGH else &"low"
	var id := body.get_instance_id()
	shapes_used += 1
	# the four faces of the local footprint rectangle, in the shape's own frame (so a turned car or wall keeps its true faces)
	var x0 := la.position.x; var x1 := la.end.x; var z0 := la.position.z; var z1 := la.end.z
	var faces := [[Vector3(x0, 0, z0), Vector3(x1, 0, z0), Vector3(0, 0, -1)], [Vector3(x1, 0, z0), Vector3(x1, 0, z1), Vector3(1, 0, 0)],
		[Vector3(x1, 0, z1), Vector3(x0, 0, z1), Vector3(0, 0, 1)], [Vector3(x0, 0, z1), Vector3(x0, 0, z0), Vector3(-1, 0, 0)]]
	for f: Array in faces:
		var a: Vector3 = f[0]; var b: Vector3 = f[1]; var nl: Vector3 = f[2]
		var len := a.distance_to(b)
		var wn := (gt.basis * nl); wn.y = 0.0
		if wn.length() < 0.01: continue
		wn = wn.normalized()
		var edge_w := (gt.basis * (b - a)); edge_w.y = 0.0; edge_w = edge_w.normalized()
		var n := maxi(int(ceilf(len / EDGE_STEP)), 1)
		for k in n + 1:
			var t := k / float(n)
			var pw := gt * a.lerp(b, t)
			var end := -1 if k == 0 else (1 if k == n else 0)               # which end of the face (a corner), for the lean-out
			_put(Vector3(pw.x, lo_y, pw.z) + wn * (HUG_LOW if kind == &"low" else HUG), wn, kind, id, edge_w, end, runtime)

# A point is a duplicate only of one that faces the same way and whose body still exists (a freed wall must not block its replacement).
# Bodies added while playing are never refused by the per-cell budget (crowded streets fill it, and a wall you just built must give cover).
static func _put(pos: Vector3, n: Vector3, kind: StringName, id: int, edge: Vector3, end: int, runtime: bool = false) -> void:
	var quad := posmod(int(roundf(atan2(n.z, n.x) / (PI * 0.5))), 4)
	var dk := Vector4i(int(floorf(pos.x / DEDUP)), int(roundf(pos.y)), int(floorf(pos.z / DEDUP)), quad)
	if _seen.has(dk) and is_instance_id_valid(_seen[dk] as int): return
	var ck := Vector2i(int(floorf(pos.x / CELL)), int(floorf(pos.z / CELL)))
	var arr: Array = cells.get(ck, [])
	if not runtime and arr.size() >= MAX_PER_CELL: return
	_seen[dk] = id
	arr.append({"pos": pos, "n": n, "kind": kind, "id": id, "edge": edge, "end": end})
	cells[ck] = arr; count += 1

# Spots within `radius` of `centre` that have an obstacle between them and the threat (threat_dir = toward the threat, unit length, flat).
static func query(centre: Vector3, threat_dir: Vector3, radius: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var d := Vector3(threat_dir.x, 0.0, threat_dir.z)
	if d.length() < 0.01 or not baked: return out
	d = d.normalized()
	var lat := Vector3(-d.z, 0.0, d.x)
	var cx0 := int(floorf((centre.x - radius) / CELL)); var cx1 := int(floorf((centre.x + radius) / CELL))
	var cz0 := int(floorf((centre.z - radius) / CELL)); var cz1 := int(floorf((centre.z + radius) / CELL))
	var r2 := radius * radius
	for cx in range(cx0, cx1 + 1):
		for cz in range(cz0, cz1 + 1):
			for r: Dictionary in (cells.get(Vector2i(cx, cz), []) as Array):
				var p: Vector3 = r.pos
				var dx := p.x - centre.x; var dz := p.z - centre.z
				if dx * dx + dz * dz > r2: continue
				if (r.n as Vector3).dot(d) > -0.45: continue                       # the obstacle must stand between this spot and the threat
				if not is_instance_id_valid(r.id as int): continue                 # its body was freed (a destroyed wall)
				var peek := 0.0
				if (r.end as int) != 0:                                            # at a corner: lean out toward the open side
					peek = signf(((r.edge as Vector3) * float(r.end)).dot(lat))
				out.append({"pos": p, "kind": r.kind, "dir": d, "peek": peek, "valid": -1})
	return out
