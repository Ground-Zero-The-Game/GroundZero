extends RefCounted
# "New random map" (docs/design-biome-brush.md): the same recipes the brush paints, driven by a seed instead of a hand.
# Replaces every biome patch, road and world region with a generated layout: region slots on the 128 m grid (no overlap),
# roads joining them, woodland patches over the rest. Deterministic from (seed, size, recipe). The whole change is ONE undo step.
const Palette := preload("res://editor/palette.gd")
const BBrush := preload("res://editor/biome_brush.gd")
const SLOTS := ["wr.town", "wr.prison", "wr.police", "wr.woodland"]   # one of each, in this order, as many as fit

# Returns {regions, roads, patches} counts. `cmds` is the editor's Commands, `map` the shared map.
static func generate(map: RefCounted, cmds: RefCounted, seed: int, size: float = 1024.0, recipe: String = "woodland", pl: RefCounted = null, origin: Vector2 = Vector2.ZERO, fixed: Array = [], avoid: Array = [], step: float = 40.0, poly: PackedVector2Array = PackedVector2Array(), margin: float = 48.0) -> Dictionary:
	var rng := RandomNumberGenerator.new(); rng.seed = seed
	var grp: Array = []
	for id: int in (map.get("objects") as Dictionary).keys():                      # clear the old layout (kept in the undo step)
		if (map.get("objects") as Dictionary)[id]["kind"] in ["biome", "road", "world_region"]:
			var old: Dictionary = map.call("remove", id)
			if not old.is_empty(): grp.append(["remove", old])
	var half := size * 0.5; var taken: Array = []; var centres: Array = []
	for a: Variant in avoid: taken.append(a as Rect2)                                    # rectangles nothing may be placed in (the city)
	for fx: Array in fixed:                                                              # hand-placed regions [art, x, z] (the launch map): kept as they are
		var fsz := Palette.region_size(fx[0] as String); var fc := Vector2(float(fx[1]), float(fx[2]))
		taken.append(Rect2(fc - fsz * 0.5, fsz).grow(margin)); centres.append(fc)
		grp.append(_add(map, {"kind": "world_region", "art": fx[0], "pos": [fc.x, 0.0, fc.y], "yaw": 0.0, "scale": 1.0, "pinned": true, "extra": {}}))
	for art: String in (SLOTS if fixed.is_empty() else []):
		var sz := Palette.region_size(art)
		for _try in 40:
			var x := roundf((origin.x + rng.randf_range(-half + sz.x * 0.5, half - sz.x * 0.5)) / 128.0) * 128.0
			var z := roundf((origin.y + rng.randf_range(-half + sz.y * 0.5, half - sz.y * 0.5)) / 128.0) * 128.0
			var r := Rect2(Vector2(x, z) - sz * 0.5, sz).grow(margin)
			var clash := false
			for t: Rect2 in taken: if t.intersects(r): clash = true; break
			if clash: continue
			taken.append(r); centres.append(Vector2(x, z))
			grp.append(_add(map, {"kind": "world_region", "art": art, "pos": [x, 0.0, z], "yaw": 0.0, "scale": 1.0, "pinned": true, "extra": {}}))
			break
	var roads := 0                                                                    # a chain through the slots, nearest next, with one elbow each
	var left := centres.duplicate(); var cur: Vector2 = left.pop_front() if not left.is_empty() else Vector2.ZERO
	while not left.is_empty():
		var bi := 0
		for i in left.size(): if (left[i] as Vector2).distance_to(cur) < (left[bi] as Vector2).distance_to(cur): bi = i
		var nx: Vector2 = left.pop_at(bi)
		var elbow := Vector2(nx.x, cur.y)
		grp.append(_add(map, {"kind": "road", "art": "road.road", "pos": [cur.x, 0.0, cur.y], "yaw": 0.0, "scale": 1.0, "pinned": true,
			"extra": {"pts": [[cur.x, cur.y], [elbow.x, elbow.y], [nx.x, nx.y]], "lanes": 2.0, "width": 20.0}}))
		roads += 1; cur = nx
	var noise := FastNoiseLite.new(); noise.seed = seed; noise.frequency = 1.0 / 160.0; noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	var patches := 0
	var gx := origin.x - half
	while gx < origin.x + half:
		var gz := origin.y - half
		while gz < origin.y + half:
			var p := Vector2(gx + rng.randf_range(-12.0, 12.0), gz + rng.randf_range(-12.0, 12.0))
			var blocked := false
			for t: Rect2 in taken: if t.has_point(p): blocked = true; break
			if not poly.is_empty() and not Geometry2D.is_point_in_polygon(p, poly): blocked = true          # only inside the usable area (the sea disc, inset)
			if not blocked and noise.get_noise_2d(p.x, p.y) > -0.1 and patches < 400:
				grp.append(_add(map, {"kind": "biome", "art": "biome." + recipe, "pos": [p.x, 0.0, p.y], "yaw": 0.0, "scale": 1.0, "pinned": true,
					"extra": {"recipe": recipe, "r": rng.randf_range(22.0, 38.0), "density": clampf(0.7 + noise.get_noise_2d(p.x, p.y), 0.3, 1.2), "seed": (seed & 0xffff) + 1}}))
				patches += 1
			gz += step
		gx += step
	var pois := _place_pois(map, pl, rng, grp, half, taken, size, origin, poly) if pl != null else 0
	if not grp.is_empty(): cmds.call("group", grp)
	return {"regions": centres.size(), "roads": roads, "patches": patches, "pois": pois}

# Points of interest: every saved template with rules {count:[min,max], regions, min_road_dist, min_poi_dist, biomes} is placed that many times
# (seeded). `regions` non-empty = only inside a region of that art key. slope_max_deg is a rule for the game's own placement (no terrain here).
static func _place_pois(map: RefCounted, pl: RefCounted, rng: RandomNumberGenerator, grp: Array, half: float, regions: Array, _size: float, origin: Vector2 = Vector2.ZERO, poly: PackedVector2Array = PackedVector2Array()) -> int:
	var roads: Array = []                                                            # polylines of the roads just made
	for id: int in (map.get("objects") as Dictionary):
		var o: Dictionary = (map.get("objects") as Dictionary)[id]
		if o["kind"] == "road": roads.append((o["extra"] as Dictionary)["pts"])
	var reg_arts: Array = []                                                         # [Rect2 footprint (without the margin), art]
	for id: int in (map.get("objects") as Dictionary):
		var o: Dictionary = (map.get("objects") as Dictionary)[id]
		if o["kind"] == "world_region": reg_arts.append([pl.call("region_rect", id), str(o["art"])])
	var placed: Array = []; var n := 0
	for tn: String in (pl.call("template_names") as Array):
		var t: Dictionary = pl.call("load_template", tn); var rules: Dictionary = t.get("rules", {})
		var cnt: Array = rules.get("count", [0, 0]); if cnt.size() < 2: continue
		var want := rng.randi_range(int(cnt[0]), int(cnt[1]))
		var mrd := float(rules.get("min_road_dist", 0.0)); var mpd := float(rules.get("min_poi_dist", 60.0)); var allowed: Array = rules.get("regions", [])
		var fp: Array = t.get("footprint", [8.0, 8.0]); var rad := maxf(float(fp[0]), float(fp[1])) * 0.5
		for _i in want:
			for _try in (600 if float(rules.get("max_road_dist", 0.0)) > 0.0 else 60):          # "on the road" is a narrow target: more tries
				var p := origin + Vector2(rng.randf_range(-half + rad, half - rad), rng.randf_range(-half + rad, half - rad))
				if not poly.is_empty() and not Geometry2D.is_point_in_polygon(p, poly): continue
				if not allowed.is_empty():                                           # must sit inside an allowed region
					var inside := false
					for ra: Array in reg_arts: if (ra[1] as String) in allowed and (ra[0] as Rect2).grow(-rad).has_point(p): inside = true; break
					if not inside: continue
				else:
					var in_reg := false
					for ra: Array in reg_arts: if (ra[0] as Rect2).grow(rad + 8.0).has_point(p): in_reg = true; break
					for tr: Rect2 in regions: if tr.has_point(p): in_reg = true; break          # also the rectangles to avoid (the city)
					if in_reg: continue
				if mrd > 0.0 and _road_dist(roads, p) < mrd + rad: continue
				var xrd := float(rules.get("max_road_dist", 0.0))                       # "on the road": within this distance of a road (0 = anywhere)
				if xrd > 0.0 and _road_dist(roads, p) > xrd + rad: continue
				var close := false
				for q: Vector2 in placed: if q.distance_to(p) < mpd + rad: close = true; break
				if close: continue
				placed.append(p); n += 1
				var ids: Array[int] = []
				grp.append_array(pl.call("template_cmds", t, Vector3(p.x, 0, p.y), float(rng.randi_range(0, 3)) * PI * 0.5, ids, rng))
				break
	return n

static func _road_dist(roads: Array, p: Vector2) -> float:
	var best := INF
	for pts: Array in roads:
		for i in pts.size() - 1:
			var a := Vector2(pts[i][0], pts[i][1]); var b := Vector2(pts[i + 1][0], pts[i + 1][1]); var ab := b - a
			var tt := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
			best = minf(best, p.distance_to(a + ab * tt))
	return best

static func _add(map: RefCounted, o: Dictionary) -> Array:
	var id: int = map.call("add", o)
	return ["add", (map.call("get_obj", id) as Dictionary).duplicate(true)]
