extends RefCounted
# "New random map" (docs/design-biome-brush.md): the same recipes the brush paints, driven by a seed instead of a hand.
# Replaces every biome patch, road and world region with a generated layout: region slots on the 128 m grid (no overlap),
# roads joining them, woodland patches over the rest. Deterministic from (seed, size, recipe). The whole change is ONE undo step.
const Palette := preload("res://editor/palette.gd")
const BBrush := preload("res://editor/biome_brush.gd")
const SLOTS := ["wr.town", "wr.prison", "wr.police", "wr.woodland"]   # one of each, in this order, as many as fit

# Returns {regions, roads, patches} counts. `cmds` is the editor's Commands, `map` the shared map.
static func generate(map: RefCounted, cmds: RefCounted, seed: int, size: float = 1024.0, recipe: String = "woodland") -> Dictionary:
	var rng := RandomNumberGenerator.new(); rng.seed = seed
	var grp: Array = []
	for id: int in (map.get("objects") as Dictionary).keys():                      # clear the old layout (kept in the undo step)
		if (map.get("objects") as Dictionary)[id]["kind"] in ["biome", "road", "world_region"]:
			var old: Dictionary = map.call("remove", id)
			if not old.is_empty(): grp.append(["remove", old])
	var half := size * 0.5; var taken: Array = []; var centres: Array = []
	for art: String in SLOTS:
		var sz := Palette.region_size(art)
		for _try in 40:
			var x := roundf(rng.randf_range(-half + sz.x * 0.5, half - sz.x * 0.5) / 128.0) * 128.0
			var z := roundf(rng.randf_range(-half + sz.y * 0.5, half - sz.y * 0.5) / 128.0) * 128.0
			var r := Rect2(Vector2(x, z) - sz * 0.5, sz).grow(48.0)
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
	var patches := 0; var step := 40.0
	var gx := -half
	while gx < half:
		var gz := -half
		while gz < half:
			var p := Vector2(gx + rng.randf_range(-12.0, 12.0), gz + rng.randf_range(-12.0, 12.0))
			var blocked := false
			for t: Rect2 in taken: if t.grow(12.0).has_point(p): blocked = true; break
			if not blocked and noise.get_noise_2d(p.x, p.y) > -0.1 and patches < 400:
				grp.append(_add(map, {"kind": "biome", "art": "biome." + recipe, "pos": [p.x, 0.0, p.y], "yaw": 0.0, "scale": 1.0, "pinned": true,
					"extra": {"recipe": recipe, "r": rng.randf_range(22.0, 38.0), "density": clampf(0.7 + noise.get_noise_2d(p.x, p.y), 0.3, 1.2), "seed": (seed & 0xffff) + 1}}))
				patches += 1
			gz += step
		gx += step
	if not grp.is_empty(): cmds.call("group", grp)
	return {"regions": centres.size(), "roads": roads, "patches": patches}

static func _add(map: RefCounted, o: Dictionary) -> Array:
	var id: int = map.call("add", o)
	return ["add", (map.call("get_obj", id) as Dictionary).duplicate(true)]
