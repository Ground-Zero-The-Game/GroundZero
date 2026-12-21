extends RefCounted
# STAND-IN for the Map Editor/Sandbags thread's generator (editor/line_build.gd), same API (see docs/design-procedural-barricades.md and
# rts/line_gen.gd). It lays running-bond sandbag courses along a path: one small piece, a little random yaw/offset per bag. When the real
# generator lands, rts/line_gen.gd picks it up and this file is only the fallback.
const MESH_PATH := "res://Assets/Synty/PolygonApocalypse/Models/extracted/SM_Prop_Sandbag_01.res"     # art key prop.sandbag
const BAG := Vector3(0.62, 0.22, 0.34)            # length along the wall, height of one course, thickness (placeholder size data)
const MAX_BAGS := 240
const POINT_STEP := 0.25                          # path resample step before laying

static var _mesh: Mesh

static func bag_mesh(_variant: int = 0) -> Mesh:
	if _mesh == null:
		_mesh = load(MESH_PATH) as Mesh if ResourceLoader.exists(MESH_PATH) else null
		if _mesh == null:
			var bm := BoxMesh.new(); bm.size = BAG; _mesh = bm                                  # placeholder box until the Synty bag is present
	return _mesh

# Light smoothing of a hand-drawn path (moving average, ends kept).
static func smooth(path: PackedVector3Array, strength: float = 0.5) -> PackedVector3Array:
	if path.size() < 3: return path
	var out := PackedVector3Array(); out.append(path[0])
	for i in range(1, path.size() - 1): out.append(path[i].lerp((path[i - 1] + path[i + 1]) * 0.5, clampf(strength, 0.0, 1.0)))
	out.append(path[path.size() - 1])
	return out

static func _resample(path: PackedVector3Array, step: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	if path.size() < 2: return out
	out.append(path[0]); var carry := 0.0
	for i in range(1, path.size()):
		var a := path[i - 1]; var b := path[i]; var seg := a.distance_to(b)
		if seg < 0.0001: continue
		var d := step - carry
		while d <= seg: out.append(a.lerp(b, d / seg)); d += step
		carry = seg - (d - step)
	if out[out.size() - 1].distance_to(path[path.size() - 1]) > step * 0.3: out.append(path[path.size() - 1])
	return out

static func generate(path: PackedVector3Array, _profile: StringName = &"sandbag_wall", opts: Dictionary = {}) -> Dictionary:
	var courses: int = clampi(opts.get("courses", 2) as int, 1, 4)
	var rng := RandomNumberGenerator.new(); rng.seed = opts.get("seed", hash(path)) as int
	var ground: Callable = opts.get("ground", Callable())
	var pts := _resample(smooth(path, 0.5), POINT_STEP)
	var bags: Array[Transform3D] = []; var variant := PackedInt32Array(); var course := PackedInt32Array(); var seg_of := PackedInt32Array()
	var colliders: Array[Dictionary] = []
	var length := 0.0
	for i in range(1, pts.size()): length += pts[i - 1].distance_to(pts[i])
	var capped := false
	if length > 0.3:
		var per_course := maxi(int(length / BAG.x), 1)
		var seg_len := 4.0                                                   # a collider and a health pool per ~4 m of wall
		for c in courses:
			var off := 0.0 if c % 2 == 0 else BAG.x * 0.5                    # running bond: every other course shifted half a bag
			var n := per_course if off == 0.0 else maxi(per_course - 1, 1)
			for k in n:
				if bags.size() >= MAX_BAGS: capped = true; break
				var s := minf(off + (k + 0.5) * BAG.x, length)
				var at := _at(pts, s); var dir: Vector3 = at[1]
				var p: Vector3 = at[0]
				var gy: float = ground.call(p.x, p.z) if ground.is_valid() else p.y
				var yaw := atan2(-dir.z, dir.x) + rng.randf_range(-0.07, 0.07)
				var pos := Vector3(p.x, gy + BAG.y * (c + 0.5), p.z) + Vector3(-dir.z, 0, dir.x) * rng.randf_range(-0.03, 0.03)
				bags.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(1.0, rng.randf_range(0.92, 1.05), rng.randf_range(0.95, 1.08))), pos))
				variant.append(rng.randi() % 3); course.append(c); seg_of.append(int(s / seg_len))
	var nseg := 0
	for sidx in seg_of: nseg = maxi(nseg, sidx + 1)
	for sx in nseg:                                                         # merged box colliders along the path, one per segment
		var a := _at(pts, sx * 4.0); var b := _at(pts, minf((sx + 1) * 4.0, length))
		var pa: Vector3 = a[0]; var pb: Vector3 = b[0]
		var mid := (pa + pb) * 0.5; var d := pb - pa
		colliders.append({"center": mid + Vector3(0, BAG.y * courses * 0.5, 0), "size": Vector3(maxf(d.length(), 0.1), BAG.y * courses, BAG.z), "yaw": atan2(-d.z, d.x)})
	return {"bags": bags, "variant": variant, "course": course, "colliders": colliders, "segment_of_bag": seg_of, "length": length, "count": bags.size(),
		"height": BAG.y * courses, "cost": {"sandbag": bags.size()}, "bag_size": BAG, "capped": capped}

# Point and direction at distance s along a polyline.
static func _at(pts: PackedVector3Array, s: float) -> Array:
	var acc := 0.0
	for i in range(1, pts.size()):
		var seg := pts[i - 1].distance_to(pts[i])
		if acc + seg >= s or i == pts.size() - 1:
			var t := clampf((s - acc) / maxf(seg, 0.0001), 0.0, 1.0)
			var d := (pts[i] - pts[i - 1]); d.y = 0.0
			return [pts[i - 1].lerp(pts[i], t), d.normalized() if d.length() > 0.0001 else Vector3.RIGHT]
		acc += seg
	return [pts[0], Vector3.RIGHT]
