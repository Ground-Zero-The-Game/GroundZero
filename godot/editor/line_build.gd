extends RefCounted
# Drag-a-line structure generator (docs/design-procedural-barricades.md). Pure data in, pure data out; node() turns it into scene nodes.
# Shared by the map editor (editor/line_tool.gd) and the RTS in-game drag-to-build: both call the same functions.
#
#   var data := LB.build(raw_pts, "sandbag", seed, ground)   # raw_pts: [[x,z],...] straight from the mouse. Returns bags, collision boxes, nav quads.
#   var n := LB.node(data)                                   # one MultiMesh (one draw call) + one StaticBody3D with box segments
#   var d := LB.Draw.new(); d.start(p); d.move(p); var pts := d.finish()   # one continuous drag: smoothing, extend, cancel
#
# Add a structure type = add an entry to PROFILES (fence and trench come later); no new tool.
const BASE := "res://Assets/Synty/PolygonApocalypse/Prefabs/Props/"
const PROFILES := {
	"sandbag": {
		"piece": "SM_Prop_Sandbag_01",
		"bag": Vector3(0.64, 0.22, 0.43),        # measured from the piece's collision hull: length (x), height, depth
		"step": 0.2,                              # course pitch (bags overlap a little: they sag)
		"rows": [2, 1, 1],                        # bags across, per course (pyramid base); the length of this list is the height in courses
		"bond": 0.5,                              # each course shifted by half a bag (running bond)
		"yaw_jit": 0.09, "pos_jit": 0.035, "scale_jit": 0.06, "squash": 0.12,
		"tints": [Color(1, 1, 1), Color(0.9, 0.88, 0.82), Color(0.82, 0.8, 0.72)],
		"cover": "low", "cost_per_bag": {"sandbags": 1},
	},
	# Jersey concrete barrier: long along the piece's z. One course by default (stacking = more courses).
	"jersey": {
		"piece": "SM_Prop_Barrier_Concrete_01", "along": "z", "bag": Vector3(1.99, 0.9, 0.54), "step": 0.9, "rows": [1], "bond": 0.0,
		"yaw_jit": 0.01, "pos_jit": 0.01, "scale_jit": 0.0, "squash": 0.0, "tints": [Color(1, 1, 1)], "cover": "high", "cost_per_bag": {"concrete": 1},
	},
	# Road block: a thick sandbag barricade (3 bags at the base, about 1.2 m), for roads where it must read from a driving distance.
	"roadblock": {
		"piece": "SM_Prop_Sandbag_01", "bag": Vector3(0.64, 0.22, 0.43), "step": 0.2, "rows": [3, 2, 2, 1], "bond": 0.5,
		"yaw_jit": 0.08, "pos_jit": 0.03, "scale_jit": 0.06, "squash": 0.08, "tints": [Color(1, 1, 1), Color(0.9, 0.88, 0.82), Color(0.82, 0.8, 0.72)],
		"cover": "low", "cost_per_bag": {"sandbags": 1},
	},
	# Trench: a sandbag lining on both sides of the line, standing on the trench floor (the path centre's ground, which editor/trench.gd lowers).
	# Where the ground was not carved it is a raised parapet either side of a flat floor.
	"trench": {
		"piece": "SM_Prop_Sandbag_01", "bag": Vector3(0.64, 0.22, 0.43), "step": 0.2, "rows": [1, 1, 1, 1, 1, 1, 1, 1], "bond": 0.5, "sides": [-0.965, 0.965, 0.6], "side_courses": [8, 8, 2], "box_sides": 2, "end_caps": 2, "duckboard": 0.9, "lip": [1.18, 1.35, 1.5, 1.7, 1.85, 2.0, 2.15], "center_ground": true,
		"depth": 1.2, "floor_half": 0.75, "bank": 1.0,
		"yaw_jit": 0.07, "pos_jit": 0.025, "scale_jit": 0.05, "squash": 0.1, "tints": [Color(1, 1, 1), Color(0.9, 0.88, 0.82), Color(0.82, 0.8, 0.72)],
		"cover": "high", "cost_per_bag": {"sandbags": 1},
	},
	# Wooden fence: 2.5 m panels, 2.1 m high. The piece starts at its origin and runs +x (not centred), so "origin": "start".
	"fence": {
		"piece": "SM_Prop_Fence_Wood_Straight_01", "along": "x", "origin": "start", "bag": Vector3(2.5, 2.11, 0.35), "step": 2.11, "rows": [1], "bond": 0.0,
		"yaw_jit": 0.01, "pos_jit": 0.01, "scale_jit": 0.0, "squash": 0.0, "tints": [Color(1, 1, 1)], "cover": "low", "cost_per_bag": {"wood": 2},
	},
	# Razor / barbed wire coil: 3 m coils, 1 m high, 1 m deep (slows and cuts; no cover).
	"barbed": {
		"piece": "SM_Prop_Wire_01", "along": "x", "bag": Vector3(3.0, 1.02, 0.96), "step": 1.0, "rows": [1], "bond": 0.0,
		"yaw_jit": 0.03, "pos_jit": 0.02, "scale_jit": 0.0, "squash": 0.0, "tints": [Color(1, 1, 1)], "cover": "none", "cost_per_bag": {"wire": 1},
	},
	# Wired barricade (fence): 3.1 m sections, 1.3 m high.
	"wire": {
		"piece": "SM_Prop_Barricade_Wired_01", "along": "x", "bag": Vector3(3.1, 1.31, 0.7), "step": 1.31, "rows": [1], "bond": 0.0,
		"yaw_jit": 0.02, "pos_jit": 0.02, "scale_jit": 0.0, "squash": 0.0, "tints": [Color(1, 1, 1)], "cover": "low", "cost_per_bag": {"wire": 1},
	},
}
const MAX_BAGS := 900                             # hard cap per structure (performance rule); the result says truncated
const MIN_STEP := 0.3                             # resample distance of the smoothed path
const COLLIDE_STEP := 1.5                         # one box per this much of path

static func profile(name: String) -> Dictionary: return PROFILES.get(name, PROFILES["sandbag"])
static func heights(name: String) -> int: return (profile(name)["rows"] as Array).size()
# courses > 0 overrides the profile's height: the first rows keep the pyramid base, extra courses are one bag across
static func rows_for(pf: Dictionary, courses: int) -> Array:
	var rows: Array = (pf["rows"] as Array).duplicate()
	if courses <= 0: return rows
	while rows.size() < courses: rows.append(1)
	return rows.slice(0, courses)

# ---------- path ----------
# Chaikin corner cutting on the raw points, then resampled evenly. Mouse wobble disappears, long straight runs stay straight.
static func smooth(raw: Array, iters: int = 2, step: float = MIN_STEP) -> Array:
	var p: Array = []
	for r: Array in raw: p.append(Vector2(r[0], r[1]))
	if p.size() < 3 or iters <= 0: return _resample(p, step)
	for _i in iters:
		var q: Array = [p[0]]
		for i in p.size() - 1:
			var a: Vector2 = p[i]; var b: Vector2 = p[i + 1]
			q.append(a.lerp(b, 0.25)); q.append(a.lerp(b, 0.75))
		q.append(p[p.size() - 1]); p = q
	return _resample(p, step)

static func _resample(p: Array, step: float) -> Array:
	if p.size() < 2: return p
	var out: Array = [p[0]]; var carry := 0.0
	for i in p.size() - 1:
		var a: Vector2 = p[i]; var b: Vector2 = p[i + 1]; var l := a.distance_to(b)
		if l < 0.0001: continue
		var d := (b - a) / l; var s := step - carry
		while s <= l: out.append(a + d * s); s += step
		carry = l - (s - step)
	var last: Vector2 = p[p.size() - 1]
	if (out[out.size() - 1] as Vector2).distance_to(last) > 0.02: out.append(last)
	return out

static func length_of(p: Array) -> float:
	var l := 0.0
	for i in p.size() - 1: l += (p[i] as Vector2).distance_to(p[i + 1])
	return l

# position and tangent at arc length s along p (clamped)
static func _at(p: Array, cum: PackedFloat32Array, s: float) -> Array:
	var i := 0; var n := p.size() - 1
	while i < n - 1 and cum[i + 1] < s: i += 1
	var a: Vector2 = p[i]; var b: Vector2 = p[i + 1]; var l := maxf(cum[i + 1] - cum[i], 0.0001)
	return [a.lerp(b, clampf((s - cum[i]) / l, 0.0, 1.0)), (b - a) / maxf(a.distance_to(b), 0.0001)]

# ---------- build ----------
# ground: Callable(x: float, z: float) -> float. Default flat at 0. Returns pure data:
# {name, pts (smoothed Vector2s), bags [{pos Vector3, yaw, pitch, scale Vector3, tint, course}], boxes [{centre Vector3, yaw, size Vector3}],
#  nav [PackedVector2Array quad], count, length, truncated, cost}
static func build(raw: Array, name: String = "sandbag", seed: int = 1, ground: Callable = Callable(), courses: int = 0, gaps: Array = []) -> Dictionary:       # gaps: [[from_m, to_m],...] arc lengths left open (doors, walkways)
	var pf := profile(name); var rows: Array = rows_for(pf, courses); var bag: Vector3 = pf["bag"]
	var out := {"name": name, "pts": [], "bags": [], "boxes": [], "nav": [], "count": 0, "length": 0.0, "truncated": false, "cost": {}}
	var p := smooth(raw)
	if p.size() < 2: return out
	var cum := PackedFloat32Array([0.0])
	for i in p.size() - 1: cum.append(cum[i] + (p[i] as Vector2).distance_to(p[i + 1]))
	var total := cum[cum.size() - 1]; out["pts"] = p; out["length"] = total
	var gy := func(x: float, z: float) -> float: return (ground.call(x, z) as float) if ground.is_valid() else 0.0
	var pitch_len := bag.x * 0.97                       # bags just overlap
	var bags: Array = []; var rng := RandomNumberGenerator.new()
	var maxrows := 1; var sides: Array = pf.get("sides", [0.0]); var scs: Array = pf.get("side_courses", []); var cg: bool = pf.get("center_ground", false)
	for c in rows.size():
		var nr := int(rows[c]); maxrows = maxi(maxrows, nr)
		var shift := pitch_len * float(pf["bond"]) * (c % 2)
		var count := maxi(1, floori((total - shift) / pitch_len))
		var span := count * pitch_len                       # centre the run on the path so both ends are cut square
		var s0 := (total - span) * 0.5 + pitch_len * 0.5 + (shift if shift + span <= total else 0.0)
		for i in count:
			for si in sides.size():
				if si < scs.size() and c >= int(scs[si]): continue                          # the firing step is only as high as its courses
				for r in nr:
					if bags.size() >= MAX_BAGS: out["truncated"] = true; break
					var s := s0 + i * pitch_len
					if s > total or _in_gap(gaps, s, bag.x * 0.5): continue
					var at := _at(p, cum, s); var pos: Vector2 = at[0]; var t: Vector2 = at[1]; var side := Vector2(-t.y, t.x)
					rng.seed = hash([seed, c, i, r] if si == 0 else [seed, c, i, r, si])
					var lat := float(sides[si]) + ((r - (nr - 1) * 0.5) * bag.z * 0.92) + rng.randf_range(-1, 1) * float(pf["pos_jit"])
					var q := pos + side * lat + t * rng.randf_range(-1, 1) * float(pf["pos_jit"])
					if pf.get("origin", "center") == "start": q -= t * bag.x * 0.5                          # the piece runs from its origin: shift so it covers the slot
					var gq := pos if cg else q; var e0 := gq - t * bag.x * 0.4; var e1 := gq + t * bag.x * 0.4          # follow the slope: tilt along the path, sit on the lower end
					var y0: float = gy.call(e0.x, e0.y); var y1: float = gy.call(e1.x, e1.y)
					var yb := minf(y0, y1) + c * float(pf["step"]) - 0.02
					var pitch := atan2(y1 - y0, bag.x * 0.8)
					var yaw := atan2(-t.y, t.x) + (PI * 0.5 if pf.get("along", "x") == "z" else 0.0) + rng.randf_range(-1, 1) * float(pf["yaw_jit"])
					var sq := 1.0 - rng.randf() * float(pf["squash"]); var sj := float(pf["scale_jit"])
					bags.append({"pos": Vector3(q.x, yb, q.y), "yaw": yaw, "pitch": pitch if absf(pitch) < 0.6 else 0.0, "course": c, "zlong": pf.get("along", "x") == "z",
						"scale": Vector3(1.0 + rng.randf_range(-sj, sj), sq, 1.0 + rng.randf_range(-sj, sj)), "tint": rng.randi() % (pf["tints"] as Array).size()})
	var caps := int(pf.get("end_caps", 0))                       # low cross wall at both ends: bags turned across the path, evenly over the trench width
	if caps > 0 and sides.size() >= 2:
		var half := absf(float(sides[1])) + bag.z * 0.5
		for e in 2:
			var at2 := _at(p, cum, 0.0 if e == 0 else total); var cp: Vector2 = at2[0]; var ct: Vector2 = at2[1]; var cs := Vector2(-ct.y, ct.x)
			var nb := ceili(half * 2.0 / (bag.x * 0.95))
			for c in mini(caps, rows.size()):
				for k in nb:
					if bags.size() >= MAX_BAGS: out["truncated"] = true; break
					var lat := -half + (k + 0.5 + (0.5 if c % 2 == 1 else 0.0) * 0.0) * (half * 2.0 / nb)
					var q2 := cp + cs * lat - ct * (bag.z * 0.5 if e == 0 else -bag.z * 0.5)
					rng.seed = hash([seed, "cap", e, c, k])
					bags.append({"pos": Vector3(q2.x, float(gy.call(cp.x, cp.y)) + c * float(pf["step"]) - 0.02, q2.y), "yaw": atan2(-ct.y, ct.x) + PI * 0.5 + rng.randf_range(-1, 1) * 0.05, "pitch": 0.0, "course": c, "zlong": false,
						"scale": Vector3(1.0, 1.0 - rng.randf() * 0.1, 1.0), "tint": rng.randi() % (pf["tints"] as Array).size()})
	if float(pf.get("duckboard", 0.0)) > 0.0:                    # floor boards: a ribbon along the path centre, just above the floor
		var fl := PackedVector3Array()
		var hw2 := float(pf["duckboard"]) * 0.5
		for pt: Vector2 in p:                                    # highest ground across the board's width, so the terrain never pokes through
			var fy := float(gy.call(pt.x, pt.y))
			for o3: Vector2 in [Vector2(hw2, 0), Vector2(-hw2, 0), Vector2(0, hw2), Vector2(0, -hw2)]: fy = maxf(fy, float(gy.call(pt.x + o3.x, pt.y + o3.y)))
			fl.append(Vector3(pt.x, fy + 0.04, pt.y))
		out["floor"] = fl; out["floor_w"] = float(pf["duckboard"])
	if pf.has("lip"):                                            # bare spoil along the outer side of each wall, hugging the carved bank: the dark edge is what makes the cut read as dug
		var lip: Array = []
		for sgn: float in [-1.0, 1.0]:
			var rows_p: Array = []
			for i in p.size():
				var t2: Vector2 = ((p[mini(i + 1, p.size() - 1)] as Vector2) - (p[maxi(i - 1, 0)] as Vector2)).normalized(); var n2 := Vector2(-t2.y, t2.x) * sgn
				var row := PackedVector3Array()
				for d: float in pf["lip"]:
					var v: Vector2 = (p[i] as Vector2) + n2 * d; var hy := float(gy.call(v.x, v.y))                      # the mesh is triangles, the sample bilinear: take the highest nearby so it never pokes through
					for o2: Vector2 in [Vector2(0.3, 0), Vector2(-0.3, 0), Vector2(0, 0.3), Vector2(0, -0.3)]: hy = maxf(hy, float(gy.call(v.x + o2.x, v.y + o2.y)))
					row.append(Vector3(v.x, hy + 0.05, v.y))
				rows_p.append(row)
			lip.append(rows_p)
		out["lip"] = lip
	out["bags"] = bags; out["count"] = bags.size()
	var cost := {}
	for k: String in (pf["cost_per_bag"] as Dictionary): cost[k] = int(ceil(bags.size() * float((pf["cost_per_bag"] as Dictionary)[k])))
	out["cost"] = cost
	# merged collision: one box per COLLIDE_STEP of path, height = the courses, width = the widest course. Nav gets the same footprints.
	var h := (rows.size() - 1) * float(pf["step"]) + bag.y; var w := maxrows * bag.z * 0.92 + 0.08
	var spans: Array = _free_spans(total, gaps)
	var segs: Array = []
	for sp: Array in spans:
		var nn := maxi(1, ceili((sp[1] - sp[0]) / COLLIDE_STEP))
		for k in nn: segs.append([lerpf(sp[0], sp[1], float(k) / nn), lerpf(sp[0], sp[1], float(k + 1) / nn)])
	for sg: Array in segs:
		var sa: float = sg[0]; var sb: float = sg[1]
		var a: Vector2 = _at(p, cum, sa)[0]; var b: Vector2 = _at(p, cum, sb)[0]; var m := (a + b) * 0.5; var d := (b - a); var l := d.length()
		if l < 0.01: continue
		d /= l; var nrm := Vector2(-d.y, d.x); var ww := w if sides.size() == 1 else bag.z + 0.04; var sd := nrm * ww * 0.5
		var y := minf(gy.call(a.x, a.y), gy.call(b.x, b.y))
		var top := maxf(gy.call(a.x, a.y), gy.call(b.x, b.y)) + h
		for so: float in sides.slice(0, int(pf.get("box_sides", sides.size()))):
			var mm := m + nrm * so; var aa := a + nrm * so; var bb := b + nrm * so
			(out["boxes"] as Array).append({"centre": Vector3(mm.x, (y + top) * 0.5, mm.y), "yaw": atan2(-d.y, d.x), "size": Vector3(l + 0.04, top - y, ww)})
			(out["nav"] as Array).append(PackedVector2Array([aa - sd, bb - sd, bb + sd, aa + sd]))
	return out

static func _in_gap(gaps: Array, s: float, half: float) -> bool:
	for g: Array in gaps:
		if s + half > float(g[0]) and s - half < float(g[1]): return true
	return false
static func _free_spans(total: float, gaps: Array) -> Array:
	var gs := gaps.duplicate(); gs.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var out: Array = []; var at := 0.0
	for g: Array in gs:
		if float(g[0]) > at + 0.05: out.append([at, minf(float(g[0]), total)])
		at = maxf(at, float(g[1]))
	if total > at + 0.05: out.append([at, total])
	return out
# arc length (m along the smoothed path) of the point on the line nearest to p
static func arc_of(raw: Array, p: Vector2) -> float:
	var sm := smooth(raw); var best := 1e18; var arc := 0.0; var run := 0.0
	for i in sm.size() - 1:
		var a: Vector2 = sm[i]; var b: Vector2 = sm[i + 1]; var c := Geometry2D.get_closest_point_to_segment(p, a, b); var d := p.distance_to(c)
		if d < best: best = d; arc = run + a.distance_to(c)
		run += a.distance_to(b)
	return arc

static func dist_to_line(raw: Array, p: Vector2) -> float:
	var sm := smooth(raw); var best := 1e18
	for i in sm.size() - 1: best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, sm[i], sm[i + 1])))
	return best

# ---------- nodes ----------
static func bag_mesh(name: String) -> Dictionary:
	var path := BASE + String(profile(name)["piece"]) + ".tscn"
	if not ResourceLoader.exists(path): return {}
	var src := (load(path) as PackedScene).instantiate() as MeshInstance3D
	if src == null or src.mesh == null: return {}
	var msh := src.mesh.duplicate() as Mesh
	for si in msh.get_surface_count():
		var mat := src.get_surface_override_material(si)
		if mat != null:
			if mat is BaseMaterial3D: mat = mat.duplicate(); (mat as BaseMaterial3D).vertex_color_use_as_albedo = true      # per-bag tint rides on instance colour
			msh.surface_set_material(si, mat)
	src.free(); return {"mesh": msh}

# One MultiMeshInstance3D (all bags) + one StaticBody3D (a box per stretch). with_art=false (tests) skips the mesh but keeps collision.
static func node(data: Dictionary, with_art: bool = true) -> Node3D:
	var root: Node3D = preload("res://editor/line_lod.gd").new(); root.name = "LineBuild"
	var pts: Array = data["pts"]
	if not pts.is_empty():
		var lo: Vector2 = pts[0]; var hi: Vector2 = pts[0]
		for q: Vector2 in pts: lo = lo.min(q); hi = hi.max(q)
		root.set("centre", Vector3((lo.x + hi.x) * 0.5, 0, (lo.y + hi.y) * 0.5)); root.set("radius", (hi - lo).length() * 0.5)
	var bags: Array = data["bags"]
	if with_art and not bags.is_empty():
		var bm := bag_mesh(String(data["name"]))
		if not bm.is_empty():
			var tints: Array = profile(String(data["name"]))["tints"]
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = bm["mesh"]; mm.instance_count = bags.size()
			for i in bags.size():
				var b: Dictionary = bags[i]
				mm.set_instance_transform(i, bag_xform(b)); mm.set_instance_color(i, tints[b["tint"]])
			var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.name = "Bags"; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; root.add_child(mi)
	if with_art and data.has("floor"):                              # duckboards: a flat plank-brown ribbon (placeholder, no plank prop in the packs: docs/missing-assets.md)
		var fl: PackedVector3Array = data["floor"]; var hw := float(data["floor_w"]) * 0.5; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in fl.size() - 1:
			var a := fl[i]; var b := fl[i + 1]; var d := (b - a); d.y = 0.0; if d.length() < 0.001: continue
			var sd := Vector3(-d.z, 0, d.x).normalized() * hw
			for v: Vector3 in [a - sd, b - sd, b + sd, a - sd, b + sd, a + sd]: st.add_vertex(v)
		st.generate_normals(); var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.45, 0.33, 0.2); fm.cull_mode = BaseMaterial3D.CULL_DISABLED
		var fmi := MeshInstance3D.new(); fmi.mesh = st.commit(); fmi.material_override = fm; fmi.name = "Duckboards"; root.add_child(fmi)
	if with_art and data.has("lip"):
		var st2 := SurfaceTool.new(); st2.begin(Mesh.PRIMITIVE_TRIANGLES)
		for side_rows: Array in data["lip"]:
			for i in side_rows.size() - 1:
				var r0: PackedVector3Array = side_rows[i]; var r1: PackedVector3Array = side_rows[i + 1]
				for j in r0.size() - 1:
					for v: Vector3 in [r0[j], r1[j], r1[j + 1], r0[j], r1[j + 1], r0[j + 1]]: st2.add_vertex(v)
		st2.generate_normals(); var lm := StandardMaterial3D.new(); lm.albedo_color = Color(0.2, 0.14, 0.08); lm.cull_mode = BaseMaterial3D.CULL_DISABLED
		var lmi := MeshInstance3D.new(); lmi.mesh = st2.commit(); lmi.material_override = lm; lmi.name = "Spoil"; root.add_child(lmi)
	var body := StaticBody3D.new(); body.name = "Collision"; body.collision_layer = 1; body.collision_mask = 0; root.add_child(body)
	for bx: Dictionary in data["boxes"]:
		var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = bx["size"]; cs.shape = sh
		cs.transform = Transform3D(Basis(Vector3.UP, float(bx["yaw"])), bx["centre"]); body.add_child(cs)
	root.set_meta("nav_quads", data["nav"]); root.set_meta("bag_count", data["count"])
	return root

static func bag_xform(b: Dictionary) -> Transform3D:
	var tilt := Basis(Vector3(1, 0, 0), -float(b["pitch"])) if b.get("zlong", false) else Basis(Vector3(0, 0, 1), float(b["pitch"]))      # lift the +path end
	var bs := Basis(Vector3.UP, float(b["yaw"])) * tilt * Basis.from_scale(b["scale"])
	return Transform3D(bs, b["pos"])

# ---------- one continuous drag ----------
# start() on press, move() on every mouse motion, finish() on release (returns the points to store), cancel() on right-click / Esc.
# The path is low-pass filtered while you draw, so the structure follows the cursor smoothly; extend_from continues an old line.
class Draw extends RefCounted:
	var raw: Array = []                 # [[x,z],...] filtered points
	var active := false
	var min_gap := 0.25                 # metres between stored points
	var follow := 0.55                  # 1 = raw mouse, lower = smoother and lags a little
	var _lead := Vector2.ZERO
	var extended := false
	func start(p: Vector2, extend_from: Array = []) -> void:
		raw = []; active = true; extended = false
		if not extend_from.is_empty():                       # begin at whichever end of the old line is closer, and keep going from there
			var a := Vector2(extend_from[0][0], extend_from[0][1]); var b := Vector2(extend_from[-1][0], extend_from[-1][1])
			var ex := extend_from.duplicate(true)
			if p.distance_to(a) < p.distance_to(b): ex.reverse()
			raw = ex; extended = true; _lead = Vector2(ex[-1][0], ex[-1][1])
		else: raw = [[p.x, p.y]]; _lead = p
	func move(p: Vector2) -> bool:                           # true when a point was added (the caller rebuilds the live preview then)
		if not active: return false
		_lead = _lead.lerp(p, follow)
		var l := Vector2(raw[-1][0], raw[-1][1])
		if l.distance_to(_lead) < min_gap: return false
		raw.append([_lead.x, _lead.y]); return true
	func finish(p: Vector2 = Vector2.INF) -> Array:          # last point goes exactly to the release spot
		if active and p != Vector2.INF and Vector2(raw[-1][0], raw[-1][1]).distance_to(p) > 0.05: raw.append([p.x, p.y])
		active = false; return raw
	func cancel() -> void: raw = []; active = false
