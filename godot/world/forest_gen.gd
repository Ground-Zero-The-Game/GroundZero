extends RefCounted
# Forest / biome scatter generator (M5). Data-driven and seeded: the same (rect, density, seed, profile) always gives the same trees, and the result for
# one spot does not depend on the rest of the rect (every cell hashes its own position), so the editor's "paint trees" brush can regenerate just a patch.
#   generate(rect, density, seed, profile) -> Array of {key, xf, kind, r, h}          (pure data, no nodes)
#   density: a Callable (x, z) -> 0..1, or a DensityMap (build_density), multiplied by the profile's base density and cut by clearings and paths
#   profile: PROFILES[...] below: species with weights, scale ranges and trunk/rock collision sizes; clearings and paths carve open ground
# Nothing here draws: kit_region.gd turns the result into MultiMeshes (one per mesh and 64 m chunk) and one trunk-collider body.
const CELL := 5.0                                    # scatter grid: at most one item per cell (jittered), so spacing is at least ~CELL / 2

# Species: [mesh (FBX path under the pack's FBX/ folder), weight, scale min, scale max, kind, collider radius, collider height]
# kind: tree (trunk cylinder), rock (box from the mesh), bush / ground (no collider)
const PROFILES := {
	"woodland": {
		"base": 0.55, "noise_scale": 38.0, "noise_amount": 0.45,
		"species": [
			["Environment/SM_Env_Pine_01", 4.0, 0.9, 1.4, "tree", 0.35, 9.0], ["Environment/SM_Env_Pine_02", 4.0, 0.9, 1.4, "tree", 0.35, 9.0],
			["Environment/SM_Env_Pine_03", 3.0, 0.9, 1.3, "tree", 0.35, 8.0], ["Environment/SM_Env_Pine_04", 2.0, 0.9, 1.3, "tree", 0.35, 8.0],
			["Environment/SM_Env_Pine_05", 2.0, 0.9, 1.3, "tree", 0.35, 8.0], ["Environment/SM_Env_Pine_Stump_01", 0.5, 0.9, 1.3, "tree", 0.4, 0.8],
			["Environment/SM_Env_Pine_NoLeaves_01", 0.5, 0.9, 1.3, "tree", 0.3, 7.0],
			["Environment/SM_Env_Bush_01", 2.0, 0.8, 1.4, "bush", 0.0, 0.0], ["Environment/SM_Env_Bush_02", 2.0, 0.8, 1.4, "bush", 0.0, 0.0],
			["Environment/SM_Env_Rock_01", 0.8, 0.8, 1.8, "rock", 0.0, 0.0], ["Environment/SM_Env_Rock_03", 0.8, 0.8, 1.8, "rock", 0.0, 0.0],
			["Environment/SM_Env_Rock_Small_01", 1.5, 0.8, 1.6, "rock", 0.0, 0.0], ["Environment/SM_Env_Branch_01", 1.0, 0.8, 1.3, "ground", 0.0, 0.0],
		],
		"clearings": [{"c": Vector2(0.0, 0.0), "r": 14.0}], "paths": [], "path_width": 4.0,
	},
	"alpine": {
		"base": 0.4, "noise_scale": 55.0, "noise_amount": 0.55,
		"species": [
			["Environment/SM_Env_Pine_01", 2.0, 0.8, 1.3, "tree", 0.35, 9.0], ["Environment/SM_Env_Pine_03", 2.0, 0.8, 1.2, "tree", 0.35, 8.0],
			["Environment/SM_Env_Rock_02", 3.0, 1.0, 2.4, "rock", 0.0, 0.0], ["Environment/SM_Env_Rock_04", 3.0, 1.0, 2.4, "rock", 0.0, 0.0],
			["Environment/SM_Env_Rock_06", 2.0, 1.0, 2.2, "rock", 0.0, 0.0], ["Environment/SM_Env_Rock_Cliff_01", 1.0, 1.0, 1.8, "rock", 0.0, 0.0],
			["Environment/SM_Env_Rock_Cliff_03", 1.0, 1.0, 1.8, "rock", 0.0, 0.0], ["Environment/SM_Env_Rock_Small_02", 2.0, 0.8, 1.6, "rock", 0.0, 0.0],
			["Environment/SM_Env_Snow_Mound_01", 2.0, 1.0, 2.0, "ground", 0.0, 0.0], ["Environment/SM_Env_Snow_Mound_03", 2.0, 1.0, 2.0, "ground", 0.0, 0.0],
			["Environment/SM_Env_Bush_01", 1.0, 0.8, 1.2, "bush", 0.0, 0.0],
		],
		"clearings": [{"c": Vector2(0.0, 0.0), "r": 16.0}], "paths": [], "path_width": 4.0,
	},
}

# A painted density grid: values 0..1 on a regular grid over `rect` (what the editor's tree brush writes). Sampling is bilinear-free (nearest cell), 0 outside.
static func build_density(rect: Rect2, cell: float, values: PackedFloat32Array) -> Callable:
	var nx := int(ceil(rect.size.x / cell))
	return func(x: float, z: float) -> float:
		var ix := int((x - rect.position.x) / cell); var iz := int((z - rect.position.y) / cell)
		if ix < 0 or iz < 0 or ix >= nx or iz * nx + ix >= values.size(): return 0.0
		return values[iz * nx + ix]

static func _hash(seed: int, ix: int, iz: int, salt: int) -> float:       # 0..1, deterministic per cell
	var h := (seed * 73856093) ^ (ix * 19349663) ^ (iz * 83492791) ^ (salt * 2654435761)
	h = (h ^ (h >> 13)) * 1274126177; h = h ^ (h >> 16)
	return float(h & 0xFFFFFF) / float(0x1000000)

static func _dist_to_path(p: Vector2, pts: PackedVector2Array) -> float:
	var best := 1.0e9
	for i in pts.size() - 1:
		var a := pts[i]; var b := pts[i + 1]; var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		best = minf(best, p.distance_to(a + ab * t))
	return best

# Recipes are data: world/recipes/<name>.json (optionally "extends" another recipe). Returns the profile dictionary generate() uses.
static func recipe(name: String) -> Dictionary:
	var path := "res://world/recipes/%s.json" % name
	var txt := FileAccess.get_file_as_string(path)
	var d: Variant = JSON.parse_string(txt)
	if not (d is Dictionary): return PROFILES.get(name, {})
	var r: Dictionary = d
	if r.has("extends"):
		var base := recipe(str(r["extends"])).duplicate(true)
		for k in r: if k != "extends": base[k] = r[k]
		r = base
	var species: Array = []
	for sp: Variant in r.get("species", []):
		if sp is Dictionary: species.append([sp["mesh"], float(sp.get("weight", 1.0)), float((sp["scale"] as Array)[0]), float((sp["scale"] as Array)[1]), sp.get("kind", "bush"), float(sp.get("r", 0.0)), float(sp.get("h", 0.0))])
		else: species.append(sp)
	r["species"] = species
	var cl: Array = []
	for c: Variant in r.get("clearings", []):
		if c is Dictionary and (c["c"] is Array): cl.append({"c": Vector2(float((c["c"] as Array)[0]), float((c["c"] as Array)[1])), "r": float(c["r"])})
		else: cl.append(c)
	r["clearings"] = cl
	return r

static func generate(rect: Rect2, density: Callable, seed: int, profile: Dictionary, height_fn: Callable = Callable()) -> Array:
	var out: Array = []
	var species: Array = profile["species"]
	if species.is_empty(): return out
	var total := 0.0
	for sp: Array in species: total += float(sp[1])
	var noise := FastNoiseLite.new(); noise.seed = seed; noise.noise_type = FastNoiseLite.TYPE_SIMPLEX; noise.frequency = 1.0 / float(profile.get("noise_scale", 40.0))
	var base := float(profile.get("base", 0.5)); var namt := float(profile.get("noise_amount", 0.4))
	var clearings: Array = profile.get("clearings", []); var paths: Array = profile.get("paths", []); var pw := float(profile.get("path_width", 4.0)) * 0.5
	var ix0 := floori(rect.position.x / CELL); var ix1 := ceili(rect.end.x / CELL)
	var iz0 := floori(rect.position.y / CELL); var iz1 := ceili(rect.end.y / CELL)
	for iz in range(iz0, iz1):
		for ix in range(ix0, ix1):
			var x := (ix + 0.15 + 0.7 * _hash(seed, ix, iz, 1)) * CELL; var z := (iz + 0.15 + 0.7 * _hash(seed, ix, iz, 2)) * CELL
			if not rect.has_point(Vector2(x, z)): continue
			var d: float = base * clampf(1.0 + noise.get_noise_2d(x, z) * namt * 2.0, 0.0, 2.0) * float(density.call(x, z))
			if _hash(seed, ix, iz, 3) > d: continue
			var p2 := Vector2(x, z); var blocked := false
			if height_fn.is_valid() and is_nan(float(height_fn.call(x, z))): continue          # NAN = not placeable here (under water)
			if height_fn.is_valid() and profile.has("slope_max_deg"):          # too steep for this recipe: no trees on cliffs
				var dh := absf(float(height_fn.call(x + 1.0, z)) - float(height_fn.call(x - 1.0, z))) + absf(float(height_fn.call(x, z + 1.0)) - float(height_fn.call(x, z - 1.0)))
				if rad_to_deg(atan(dh * 0.5)) > float(profile["slope_max_deg"]): continue
			for cl: Dictionary in clearings: if p2.distance_to(cl["c"] as Vector2) < float(cl["r"]): blocked = true; break
			if blocked: continue
			for pl in paths: if _dist_to_path(p2, pl as PackedVector2Array) < pw: blocked = true; break
			if blocked: continue
			var pick := _hash(seed, ix, iz, 4) * total; var sp: Array = species[0]
			for s: Array in species:
				pick -= float(s[1]); sp = s
				if pick <= 0.0: break
			var sc := lerpf(float(sp[2]), float(sp[3]), _hash(seed, ix, iz, 5)); var yaw := _hash(seed, ix, iz, 6) * TAU
			out.append({"key": sp[0], "xf": Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), Vector3(x, 0.0, z)), "kind": sp[4], "r": float(sp[5]) * sc, "h": float(sp[6]) * sc})
	return out
