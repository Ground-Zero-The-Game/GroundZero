extends RefCounted
# The game side of the editor's biome brush (docs/map-editor.md): every painted patch {kind:"biome", extra:{recipe, r, density, seed}} is scattered with the
# recipe's generator. One Node3D per recipe, holding the multimeshes and the trunk/rock collider body (KitRegion.scatter), so the nav bake carves around trunks.
# build(map, height_fn) -> Node3D "Biomes" (null when the map has no patches). height_fn(x, z) -> y puts the items on terrain cells; the recipe's slope limit uses it too.
const KitRegion := preload("res://world/kit_region.gd")
const BiomeBrush := preload("res://editor/biome_brush.gd")

static func build(map: RefCounted, height_fn: Callable = Callable()) -> Node3D:
	var by := {}
	for id: int in (map.get("objects") as Dictionary):
		var o: Dictionary = (map.get("objects") as Dictionary)[id]
		if o["kind"] == "biome": by[str((o["extra"] as Dictionary).get("recipe", ""))] = true
	if by.is_empty(): return null
	var root := Node3D.new(); root.name = "Biomes"
	for recipe: String in by:
		if not FileAccess.file_exists("res://world/recipes/%s.json" % recipe): continue
		var ps := BiomeBrush.patches_of(map, recipe)
		if ps.is_empty(): continue
		var x0 := INF; var z0 := INF; var x1 := -INF; var z1 := -INF
		for p: Dictionary in ps:
			x0 = minf(x0, float(p["x"]) - float(p["r"])); z0 = minf(z0, float(p["z"]) - float(p["r"])); x1 = maxf(x1, float(p["x"]) + float(p["r"])); z1 = maxf(z1, float(p["z"]) + float(p["r"]))
		var kit := "alpine" if recipe.contains("alpine") else "woodland"
		if DirAccess.open((KitRegion.PACK[kit] as String) + "FBX") == null: continue                 # the pack is not sliced on this machine: nothing to scatter
		var rn := Node3D.new(); rn.name = "Biome_" + recipe; root.add_child(rn)
		var ctx := {"kit": kit, "root": rn, "scenes": {}, "mats": {}, "aabbs": {}}
		KitRegion.scatter(ctx, Rect2(x0, z0, x1 - x0, z1 - z0), recipe, int(ps[0]["seed"]), BiomeBrush.density_fn(ps), height_fn)
	return root

# One recipe's trees inside one chunk rectangle (streaming): the same deterministic scatter as build(), cut to `rect`, so neighbouring chunks never double or gap.
static func build_chunk(map: RefCounted, recipe: String, rect: Rect2, height_fn: Callable = Callable()) -> Node3D:
	if not FileAccess.file_exists("res://world/recipes/%s.json" % recipe): return null
	var ps := BiomeBrush.patches_of(map, recipe)
	if ps.is_empty(): return null
	var kit := "alpine" if recipe.contains("alpine") else "woodland"
	if DirAccess.open((KitRegion.PACK[kit] as String) + "FBX") == null: return null
	var rn := Node3D.new(); rn.name = "Chunk_%s_%d_%d" % [recipe, floori(rect.position.x / rect.size.x), floori(rect.position.y / rect.size.y)]
	var ctx := {"kit": kit, "root": rn, "scenes": {}, "mats": {}, "aabbs": {}}
	KitRegion.scatter(ctx, rect, recipe, int(ps[0]["seed"]), BiomeBrush.density_fn(ps), height_fn)
	return rn
