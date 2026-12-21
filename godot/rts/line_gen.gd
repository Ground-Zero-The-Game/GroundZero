extends RefCounted
# The one place the RTS side reaches the line generator. The Sandbags/Map Editor generator is editor/line_build.gd (static build / bag_xform /
# bag_mesh / smooth); this file adapts it to the shape the order and the builder job use (docs/design-procedural-barricades.md):
#   generate(path: PackedVector3Array, profile, opts) -> {bags: Array[Transform3D] in build order, variant, course, colliders [{center,size,yaw}],
#   segment_of_bag, length, count, height, cost {"sandbag": n}, bag_size, capped}
# opts: courses (int), seed (int), ground (Callable(x, z) -> float). If the real generator is missing, rts/line_stub.gd stands in (same shape).
const REAL := "res://editor/line_build.gd"
const Stub := preload("res://rts/line_stub.gd")

static var _real: GDScript
static var _checked: bool = false

static func real() -> GDScript:
	if not _checked:
		_checked = true
		if ResourceLoader.exists(REAL):
			var r := load(REAL) as GDScript
			if r != null:
				var names := {}
				for m: Dictionary in r.get_script_method_list(): names[m.name] = true
				if names.has("build") and names.has("bag_xform") and names.has("bag_mesh"): _real = r
	return _real

static func generate(path: PackedVector3Array, profile: StringName = &"sandbag_wall", opts: Dictionary = {}) -> Dictionary:
	var r := real()
	if r == null: return Stub.generate(path, profile, opts)
	var raw: Array = []
	for p in path: raw.append([p.x, p.z])
	var ground: Callable = opts.get("ground", Callable())
	if not ground.is_valid():                                                   # follow the drawn points' own heights
		ground = func(x: float, z: float) -> float:
			var best := 1e18; var y := 0.0
			for p in path:
				var d := (p.x - x) * (p.x - x) + (p.z - z) * (p.z - z)
				if d < best: best = d; y = p.y
			return y
	var d: Dictionary = r.call("build", raw, "sandbag", opts.get("seed", hash(path)) as int, ground, opts.get("courses", 0) as int)
	var pf: Dictionary = r.call("profile", "sandbag")
	var bag: Vector3 = pf["bag"]
	var bags: Array[Transform3D] = []; var variant := PackedInt32Array(); var course := PackedInt32Array()
	var maxc := 0
	for b: Dictionary in (d["bags"] as Array):
		bags.append(r.call("bag_xform", b) as Transform3D); variant.append(b.get("tint", 0) as int); course.append(b.get("course", 0) as int)
		maxc = maxi(maxc, b.get("course", 0) as int)
	var colliders: Array[Dictionary] = []
	for bx: Dictionary in (d["boxes"] as Array): colliders.append({"center": bx["centre"], "size": bx["size"], "yaw": bx["yaw"]})
	var seg := PackedInt32Array()                                                # the generator has no segment index yet: nearest box on the ground plane
	for t in bags:
		var best := 1e18; var bi := 0
		for k in colliders.size():
			var c: Vector3 = colliders[k].center
			var dd := (c.x - t.origin.x) * (c.x - t.origin.x) + (c.z - t.origin.z) * (c.z - t.origin.z)
			if dd < best: best = dd; bi = k
		seg.append(bi)
	var n: int = d["count"]
	return {"bags": bags, "variant": variant, "course": course, "colliders": colliders, "segment_of_bag": seg, "length": d["length"], "count": n,
		"height": (maxc + 1) * (pf["step"] as float) + 0.02, "cost": {"sandbag": n}, "bag_size": bag, "capped": d["truncated"]}

static func smooth(path: PackedVector3Array, strength: float = 0.5) -> PackedVector3Array: return Stub.smooth(path, strength)

static func bag_mesh(variant: int = 0) -> Mesh:
	var r := real()
	if r != null:
		var bm: Dictionary = r.call("bag_mesh", "sandbag")
		if not bm.is_empty(): return bm["mesh"] as Mesh
	return Stub.bag_mesh(variant)
