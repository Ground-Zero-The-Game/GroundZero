extends RefCounted
# Biome brush (Dec 22): paints round patches of a World recipe (world/recipes/<name>.json). A patch is a map object
# {kind:"biome", art:"biome.<recipe>", pos, extra:{recipe, r, density, seed}}. World scatters each patch with
# KitRegion.scatter(ctx, rect, recipe, seed, density) where density = BiomeBrush.density_fn(patches) (soft edge, overlaps take the max).
# The editor only draws discs; "Show trees" scatters a live preview.
const KitRegion := preload("res://world/kit_region.gd")
const EDGE := 0.3                      # outer 30% of the radius fades out

static func recipes(biome: String = "temperate") -> Array:          # one biome per map (docs/design-biome-brush.md): only the map biome's recipes
	var bj: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://world/biomes/%s.json" % biome))
	if bj is Dictionary and (bj as Dictionary).get("recipes") is Array and not ((bj as Dictionary)["recipes"] as Array).is_empty(): return ((bj as Dictionary)["recipes"] as Array).duplicate()
	var out: Array = []
	var d := DirAccess.open("res://world/recipes")
	if d == null: return ["woodland"]
	for f in d.get_files():
		if f.ends_with(".json"): out.append(f.trim_suffix(".json"))
	out.sort(); return out

static func color(recipe: String) -> Color:
	return Color.from_hsv(fposmod(float(recipe.hash() % 1000) / 1000.0, 1.0), 0.55, 0.75, 0.35)

static func disc(o: Dictionary) -> Node3D:
	var ex: Dictionary = o["extra"]; var r := float(ex.get("r", 12.0))
	var root := Node3D.new(); var m := MeshInstance3D.new(); var c := CylinderMesh.new()
	c.top_radius = r; c.bottom_radius = r; c.height = 0.15; c.radial_segments = 32; c.rings = 1
	var mat := StandardMaterial3D.new(); mat.albedo_color = color(str(ex.get("recipe", ""))); mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; c.material = mat; m.mesh = c; m.position.y = 0.3; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(m); return root

# patches: Array of {x, z, r, density}; returns Callable(x, z) -> 0..1+
static func density_fn(patches: Array) -> Callable:
	return func(x: float, z: float) -> float:
		var best := 0.0
		for p: Dictionary in patches:
			var d := Vector2(x - float(p["x"]), z - float(p["z"])).length(); var r := float(p["r"])
			if d >= r: continue
			best = maxf(best, clampf((r - d) / (r * EDGE), 0.0, 1.0) * float(p["density"]))
		return best

static func patches_of(map: RefCounted, recipe: String) -> Array:
	var out: Array = []
	for id: int in (map.get("objects") as Dictionary):
		var o: Dictionary = (map.get("objects") as Dictionary)[id]
		if o["kind"] != "biome": continue
		var ex: Dictionary = o["extra"]
		if str(ex.get("recipe", "")) != recipe: continue
		var p: Array = o["pos"]
		out.append({"x": float(p[0]), "z": float(p[2]), "r": float(ex.get("r", 12.0)), "density": float(ex.get("density", 1.0)), "seed": int(ex.get("seed", 1))})
	return out

# Scatters every recipe's patches under `parent` (replace the old preview first). Returns the number of patches drawn.
static func preview(parent: Node3D, map: RefCounted) -> int:
	var n := 0
	var by := {}
	for id: int in (map.get("objects") as Dictionary):
		var o: Dictionary = (map.get("objects") as Dictionary)[id]
		if o["kind"] == "biome": by[str((o["extra"] as Dictionary).get("recipe", ""))] = true
	for recipe: String in by:
		var ps := patches_of(map, recipe)
		if ps.is_empty(): continue
		var x0 := INF; var z0 := INF; var x1 := -INF; var z1 := -INF
		for p: Dictionary in ps:
			x0 = minf(x0, float(p["x"]) - float(p["r"])); z0 = minf(z0, float(p["z"]) - float(p["r"])); x1 = maxf(x1, float(p["x"]) + float(p["r"])); z1 = maxf(z1, float(p["z"]) + float(p["r"]))
		var ctx := {"kit": "alpine" if recipe.contains("alpine") else "woodland", "root": parent, "scenes": {}, "mats": {}, "aabbs": {}}
		KitRegion.scatter(ctx, Rect2(x0, z0, x1 - x0, z1 - z0), recipe, int(ps[0]["seed"]), density_fn(ps)); n += ps.size()
	return n
