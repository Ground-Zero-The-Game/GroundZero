extends RefCounted
# Kit regions (M5): the Synty "SourceFiles" packs (Prison, Police Station, Woodland, Alpine) are modular kits, not assembled maps, so a region
# is GENERATED from their pieces by a layout function. Everything is data: LAYOUTS says where each piece goes, MATS gives each role a tileable
# texture (placeholder look, rule 1). `build(kit)` returns a Node3D (call it on a worker thread; nothing is in the tree yet).
# Pieces are placed by the centre of their footprint with their base on y = 0, so the exact pivot of a piece does not matter.
const ForestGen := preload("res://world/forest_gen.gd")
const PACK := {"prison": "res://Assets/PolygonPrison/", "police": "res://Assets/PolygonPolice/", "woodland": "res://Assets/PolygonNature/", "forest": "res://Assets/PolygonNature/", "alpine": "res://Assets/PolygonAlpine/"}
# kit -> role -> [texture file, alpha-cut, uv tiling for ground-like roles]
const MATS := {
	"prison": {"fence": ["Prison_Wire_01.png", true], "wall": ["Brick_Large_01.png", false], "roof": ["Prison_Corrugated_01.png", false],
		"tower": ["Stucco_01.png", false], "prop": ["Stucco_01.png", false], "ground": ["Grass_Dry_01.png", false, 40.0], "floor": ["Tile_Ground_01.png", false]},
	"police": {"fence": ["", false], "wall": ["PolygonPoliceStation_Wall_Brick_01.png", false], "roof": ["PolygonPoliceStation_Roof_01.png", false],
		"prop": ["PolygonPoliceStation_Texture_01_A.png", false], "ground": ["PolygonPoliceStation_Concrete_01.png", false, 30.0], "road": ["PolygonPoliceStation_Road_01.png", false, 1.0],
		"side": ["PolygonPoliceStation_Concrete_01.png", false, 1.0], "floor": ["PolygonPoliceStation_Concrete_01.png", false, 1.0]},
	"woodland": {"nature": ["PolygonNature_01.png", false], "ground": ["Grass.png", false, 24.0]},
	"alpine": {"atlas": ["PolygonNatureBiomesS2_Alpine_Texture_01.png", false], "ground": ["Snow_01.png", false, 25.0]},
	"forest": {"nature": ["PolygonNature_01.png", false], "ground": ["Grass.png", false, 24.0]},
}
const SEEDS := {"woodland": 1207, "alpine": 4412, "forest": 9031}
const GRASS := Color(0.45, 0.47, 0.32)

# A bare context (no ground plate) for building prefabs: kit_buildings.gd places pieces into ctx["root"].
static func new_ctx(kit: String) -> Dictionary:
	var root := Node3D.new(); root.name = "KitBuilding_" + kit
	return {"kit": kit, "root": root, "scenes": {}, "mats": {}, "aabbs": {}}

static func build(kit: String, size: float = 256.0, seed: int = 0) -> Node3D:
	var root := Node3D.new(); root.name = "Kit_" + kit
	var ctx := {"kit": kit, "root": root, "scenes": {}, "mats": {}, "aabbs": {}}
	_ground(ctx, size)
	match kit:
		"prison": _prison(ctx)
		"police": _police(ctx)
		"woodland", "alpine", "forest": scatter(ctx, Rect2(-size * 0.5, -size * 0.5, size, size), kit, seed if seed != 0 else int(SEEDS[kit]))
	return root

# --- placing -------------------------------------------------------------------
const NATURE := "res://Assets/PolygonNature/"
static func _scene(ctx: Dictionary, fbx: String) -> PackedScene:
	var sc: Dictionary = ctx["scenes"]
	if not sc.has(fbx):
		sc[fbx] = load(NATURE + "FBX/" + fbx.trim_prefix("nature:") + ".fbx") if fbx.begins_with("nature:") else load((PACK[ctx["kit"]] as String) + "FBX/" + fbx + ".fbx")
	return sc[fbx]

static func _mat(ctx: Dictionary, role: String) -> Material:
	var ms: Dictionary = ctx["mats"]
	if ms.has(role): return ms[role]
	var def: Array = (MATS[ctx["kit"]] as Dictionary)[role]
	var m := StandardMaterial3D.new(); m.roughness = 1.0
	var path := (PACK[ctx["kit"]] as String) + "Textures/" + (def[0] as String)
	if (def[0] as String) != "" and ResourceLoader.exists(path): m.albedo_texture = load(path)
	else: m.albedo_color = Color(0.5, 0.52, 0.55)      # no texture for this role: flat grey (placeholder)
	if def.size() > 2: m.uv1_scale = Vector3(def[2], def[2], 1)
	if def[1] as bool: m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; m.alpha_scissor_threshold = 0.5; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	ms[role] = m; return m

# One piece: `pos` = centre of its footprint at ground level (y = base), `yaw` in radians, role picks the material. Returns the wrapper.
static func piece(ctx: Dictionary, fbx: String, pos: Vector3, yaw: float, role: String, solid: bool = true) -> Node3D:
	var scn := _scene(ctx, fbx)
	if scn == null: return null                                     # a piece this pack does not have: skip it instead of crashing the layout
	var inst := scn.instantiate() as Node3D
	var ab := _aabb(ctx, fbx, inst)
	var wrap := Node3D.new(); wrap.position = pos; wrap.rotation.y = yaw
	inst.position = Vector3(-(ab.position.x + ab.size.x * 0.5), -ab.position.y, -(ab.position.z + ab.size.z * 0.5))
	wrap.add_child(inst)
	var m := _mat(ctx, role)
	for mi in inst.find_children("*", "MeshInstance3D", true, false): (mi as MeshInstance3D).material_override = m
	if solid:
		var body := StaticBody3D.new(); body.collision_layer = 1; body.collision_mask = 0
		var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = ab.size; cs.shape = bx; cs.position = Vector3(0, ab.size.y * 0.5, 0)
		body.add_child(cs); wrap.add_child(body)
	(ctx["root"] as Node3D).add_child(wrap)
	return wrap

static func _aabb(ctx: Dictionary, fbx: String, inst: Node3D) -> AABB:
	var cache: Dictionary = ctx["aabbs"]
	if cache.has(fbx): return cache[fbx]
	var first := true; var ab := AABB()
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var a := m.transform * m.get_aabb()
		ab = a if first else ab.merge(a); first = false
	cache[fbx] = ab; return ab

static func _ground(ctx: Dictionary, size: float) -> void:
	var body := StaticBody3D.new(); body.name = "Ground"; body.collision_layer = 1; body.collision_mask = 0
	var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(size, 1.0, size); cs.shape = bx; cs.position = Vector3(0, -0.5, 0); body.add_child(cs)
	var mi := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(size, size); mi.mesh = pm; mi.material_override = _mat(ctx, "ground"); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mi); (ctx["root"] as Node3D).add_child(body)

# A flat slab (box) with a role material: roofs, roads, sidewalks where the kit has no single piece for the area. `pos` = centre of its top face.
static func slab(ctx: Dictionary, pos: Vector3, size: Vector3, role: String, solid: bool = true) -> Node3D:
	var wrap := Node3D.new(); wrap.position = pos - Vector3(0, size.y * 0.5, 0)
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = size; mi.mesh = bm; mi.material_override = _mat(ctx, role); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; wrap.add_child(mi)
	if solid:
		var body := StaticBody3D.new(); body.collision_layer = 1; body.collision_mask = 0
		var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = size; cs.shape = sh; body.add_child(cs); wrap.add_child(body)
	(ctx["root"] as Node3D).add_child(wrap); return wrap

# A straight run of equal pieces along +x from `a` to `b` (both on y = 0), `w` metres each. Returns the count.
static func run(ctx: Dictionary, fbx: String, a: Vector3, b: Vector3, w: float, role: String, skip: Array = []) -> int:
	var d := b - a; var len := d.length(); var n := int(round(len / w)); var yaw := atan2(-d.z, d.x)
	for i in n:
		if skip.has(i): continue
		piece(ctx, fbx, a + d.normalized() * (w * (i + 0.5)), yaw, role)
	return n

# --- the Prison compound ------------------------------------------------------------
# 150 x 100 m fenced compound (12.5 m fence sections, a gate on the south side made of 2.5 m sections with a doorway), four corner towers,
# a long cell block (cell-wall pieces, corrugated roof, bunk beds) and a guard house, a yard with tables.
static func _prison(ctx: Dictionary) -> void:
	var hx := 75.0; var hz := 50.0
	var c := [Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz), Vector3(hx, 0, hz), Vector3(-hx, 0, hz)]
	var gate := 6                                                  # south side (z = +hz), the 7th 12.5 m section becomes the gate
	run(ctx, "SM_Bld_Prison_Fence_02", c[0], c[1], 12.5, "fence")
	run(ctx, "SM_Bld_Prison_Fence_02", c[1], c[2], 12.5, "fence")
	run(ctx, "SM_Bld_Prison_Fence_02", c[3], c[2], 12.5, "fence", [gate])
	run(ctx, "SM_Bld_Prison_Fence_02", c[0], c[3], 12.5, "fence")
	var gx := -hx + 12.5 * (gate + 0.5) - 6.25                     # gate section: five 2.5 m pieces, the middle one a doorway
	for i in 5:
		piece(ctx, "SM_Bld_Prison_Fence_Doorway_01" if i == 2 else "SM_Bld_Prison_Fence_01", Vector3(gx + 1.25 + i * 2.5, 0, hz), 0.0, "fence")
	for p in c:                                                    # corner towers: bottom + middle + top platform
		piece(ctx, "SM_Bld_Prison_Tower_Bottom_01", p, 0.0, "tower")
		piece(ctx, "SM_Bld_Prison_Tower_Middle_01", p + Vector3(0, 3.0, 0), 0.0, "tower", false)
		piece(ctx, "SM_Bld_Prison_Tower_Top_01", p + Vector3(0, 6.0, 0), 0.0, "tower", false)
	hall(ctx, Vector3(-30, 0, -12), 40.0, 12.0, true)             # cell block
	hall(ctx, Vector3(40, 0, -25), 20.0, 10.0, false)             # guard house
	for i in 4: piece(ctx, "SM_Prop_Prison_Table_01", Vector3(-10 + i * 6.0, 0, 28), 0.0, "prop")

# A rectangular hall of cell-wall pieces (1.25 m) with a 2.5 m doorway in the middle of its south wall, a corrugated roof on top, optional bunk beds.
static func hall(ctx: Dictionary, centre: Vector3, w: float, d: float, beds: bool, wall_piece: String = "SM_Bld_Wall_Cell_Half_01", roof_piece: String = "SM_Bld_Roof_Corrugated_01") -> void:
	var x0 := centre.x - w * 0.5; var z0 := centre.z - d * 0.5
	var nx := int(round(w / 1.25)); var nz := int(round(d / 1.25))
	for i in nx:
		var x := x0 + 1.25 * (i + 0.5)
		piece(ctx, wall_piece, Vector3(x, 0, z0), 0.0, "wall")
		if absf(x - centre.x) < 1.3: continue                      # doorway gap in the south wall (two half pieces)
		piece(ctx, wall_piece, Vector3(x, 0, z0 + d), 0.0, "wall")
	for j in nz:
		var z := z0 + 1.25 * (j + 0.5)
		piece(ctx, wall_piece, Vector3(x0, 0, z), PI / 2.0, "wall")
		piece(ctx, wall_piece, Vector3(x0 + w, 0, z), PI / 2.0, "wall")
	for i in int(round(w / 2.5)):                                  # roof, 2.5 m tiles at wall height
		for j in int(round(d / 2.5)):
			piece(ctx, roof_piece, Vector3(x0 + 2.5 * (i + 0.5), 3.0, z0 + 2.5 * (j + 0.5)), 0.0, "roof", false)
	if beds:
		for i in int(w / 5.0) - 1: piece(ctx, "SM_Prop_Prison_Bunkbed_01", Vector3(x0 + 4.0 + i * 5.0, 0, z0 + 2.0), 0.0, "prop")

# --- the Police Station ----------------------------------------------------------------
# 128 m region: a 40 x 20 m station (2.5 m wall pieces: windows and doors, an entrance bay, parapet, flat roof with a heli pad), a sidewalk and a road strip on the
# south edge, and a fenced car park to the east with a gate, parking lines and parked cars. A few trees.
static func _police(ctx: Dictionary) -> void:
	var cx := -22.0; var cz := -18.0; var w := 40.0; var d := 20.0; var h := 3.0
	var x0 := cx - w * 0.5; var z0 := cz - d * 0.5
	for i in int(w / 2.5):                                         # north and south walls; the south wall has the entrance bay in the middle
		var x := x0 + 2.5 * (i + 0.5)
		piece(ctx, "SM_Bld_Wall_Window_Large_01" if i % 2 == 0 else "SM_Bld_Wall_Cell_01", Vector3(x, 0, z0), PI, "wall")
		piece(ctx, "SM_Bld_Wall_Door_01" if absf(x - cx) < 3.0 else ("SM_Bld_Wall_Window_Large_01" if i % 2 == 0 else "SM_Bld_Wall_Cell_01"), Vector3(x, 0, z0 + d), 0.0, "wall")
	for j in int(d / 2.5):                                         # west and east walls
		var z := z0 + 2.5 * (j + 0.5)
		piece(ctx, "SM_Bld_Wall_Window_Large_01" if j % 2 == 0 else "SM_Bld_Wall_Cell_01", Vector3(x0, 0, z), -PI / 2.0, "wall")
		piece(ctx, "SM_Bld_Wall_Window_Large_01" if j % 2 == 0 else "SM_Bld_Wall_Cell_01", Vector3(x0 + w, 0, z), PI / 2.0, "wall")
	slab(ctx, Vector3(cx, h + 0.15, cz), Vector3(w, 0.3, d), "roof")                    # flat roof (the kit has edge pieces only)
	for i in int(w / 2.5):                                         # parapet
		piece(ctx, "SM_Bld_Roof_Edge_01", Vector3(x0 + 2.5 * (i + 0.5), h + 0.3, z0 - 0.1), 0.0, "wall", false)
		piece(ctx, "SM_Bld_Roof_Edge_01", Vector3(x0 + 2.5 * (i + 0.5), h + 0.3, z0 + d + 0.1), PI, "wall", false)
	piece(ctx, "SM_Bld_HeliPad_01", Vector3(cx + 8.0, h + 0.3, cz), 0.0, "prop")
	slab(ctx, Vector3(0, 0.0, 29.0), Vector3(128.0, 0.1, 2.5), "side", false)          # sidewalk and road strips (flat, no collision: the ground plate is under them)
	for i in 13: slab(ctx, Vector3(-60.0 + i * 10.0, 0.02, 36.25), Vector3(10.0, 0.04, 10.0), "road", false)
	var lx := 36.0; var lz := -14.0; var lw := 40.0; var ld := 30.0                  # car park, fenced; the gate in the middle of the south side
	for i in int(lw / 2.5):
		var x := lx - lw * 0.5 + 2.5 * (i + 0.5)
		piece(ctx, "SM_Bld_Fence_01", Vector3(x, 0, lz - ld * 0.5), 0.0, "fence")
		if absf(x - lx) > 2.6: piece(ctx, "SM_Bld_Fence_01", Vector3(x, 0, lz + ld * 0.5), 0.0, "fence")
	piece(ctx, "SM_Bld_Fence_Gate_01", Vector3(lx, 0, lz + ld * 0.5), 0.0, "fence", false)
	for j in int(ld / 2.5):
		piece(ctx, "SM_Bld_Fence_01", Vector3(lx - lw * 0.5, 0, lz - ld * 0.5 + 2.5 * (j + 0.5)), PI / 2.0, "fence")
		piece(ctx, "SM_Bld_Fence_01", Vector3(lx + lw * 0.5, 0, lz - ld * 0.5 + 2.5 * (j + 0.5)), PI / 2.0, "fence")
	for i in 3: slab(ctx, Vector3(lx - 10.0 + i * 10.0, 0.03, lz - 5.0), Vector3(10.0, 0.04, 10.0), "road", false)
	for i in 3: piece(ctx, "SM_Veh_Car_01", Vector3(lx - 10.0 + i * 10.0, 0, lz - 5.0), PI / 2.0, "prop")
	for t in [Vector3(-55, 0, 10), Vector3(-45, 0, 22), Vector3(10, 0, 22), Vector3(55, 0, 20), Vector3(60, 0, -50)]: piece(ctx, "SM_Env_Tree_01", t, 0.0, "prop")

# --- forests and biomes ----------------------------------------------------------------
# Scatter a profile (forest_gen.gd) over `rect`: items are grouped per mesh and 64 m chunk into MultiMeshes (one draw call each, hidden beyond 130 m),
# trees and rocks get collision (trunk cylinders / rock boxes, one static body) so the navmesh bake carves around them. The same call serves the
# editor's tree brush later: pass a painted density Callable instead of the flat one.
static func scatter(ctx: Dictionary, rect: Rect2, profile_name: String, seed: int, density: Callable = Callable(), height_fn: Callable = Callable()) -> void:
	if not density.is_valid(): density = func(_x: float, _z: float) -> float: return 1.0
	var prof: Dictionary = ForestGen.recipe(profile_name) if FileAccess.file_exists("res://world/recipes/%s.json" % profile_name) else ForestGen.PROFILES[profile_name]
	var items: Array = ForestGen.generate(rect, density, seed, prof, height_fn)
	if height_fn.is_valid():                                         # stand every item on the ground (terrain cells), not on y = 0
		for it: Dictionary in items:
			var xf0 := it["xf"] as Transform3D; xf0.origin.y = float(height_fn.call(xf0.origin.x, xf0.origin.z)); it["xf"] = xf0
	var groups := {}; var meshes := {}
	for it: Dictionary in items:
		var key := it["key"] as String
		if not meshes.has(key): meshes[key] = _mesh_of(ctx, key)
		var mi: Dictionary = meshes[key]
		if mi.is_empty(): continue
		var p := (it["xf"] as Transform3D).origin
		var gk := "%s|%d,%d" % [key, floori(p.x / 64.0), floori(p.z / 64.0)]
		if not groups.has(gk): groups[gk] = {"key": key, "xf": []}
		((groups[gk] as Dictionary)["xf"] as Array).append((it["xf"] as Transform3D) * (mi["local"] as Transform3D))
	var root := ctx["root"] as Node3D
	for gk: String in groups:
		var g: Dictionary = groups[gk]; var m: Dictionary = meshes[g["key"]]; var xfs: Array = g["xf"]
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = m["mesh"] as Mesh; mm.instance_count = xfs.size()
		for i in xfs.size(): mm.set_instance_transform(i, xfs[i] as Transform3D)
		var inst := MultiMeshInstance3D.new(); inst.multimesh = mm; inst.material_override = _rock_mat(ctx) if (g["key"] as String).contains("Rock") else _mat(ctx, "nature" if (g["key"] as String).begins_with("nature:") else "atlas"); inst.visibility_range_end = 130.0; inst.visibility_range_end_margin = 10.0
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if (g["key"] as String).contains("Bush") or (g["key"] as String).contains("Branch") or (g["key"] as String).contains("Snow_Mound") else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(inst)
	var body := StaticBody3D.new(); body.name = "Trunks"; body.collision_layer = 1; body.collision_mask = 0
	for it: Dictionary in items:
		var kind := it["kind"] as String; var mi: Dictionary = meshes.get(it["key"], {})
		if mi.is_empty() or (kind != "tree" and kind != "rock"): continue
		var cs := CollisionShape3D.new(); var xf := it["xf"] as Transform3D
		if kind == "tree":
			var cyl := CylinderShape3D.new(); cyl.radius = maxf(it["r"] as float, 0.2); cyl.height = maxf(it["h"] as float, 0.5); cs.shape = cyl
			cs.position = xf.origin + Vector3(0, cyl.height * 0.5, 0)
		else:
			var ab: AABB = (mi["local"] as Transform3D) * (mi["aabb"] as AABB)
			var bx := BoxShape3D.new(); bx.size = ab.size * xf.basis.get_scale() * 0.85; cs.shape = bx
			cs.transform = Transform3D(xf.basis.orthonormalized(), xf.origin + xf.basis * (ab.position + ab.size * 0.5))
		body.add_child(cs)
	root.add_child(body)

# Rocks come out cream-white on the pack atlas and outshine the foliage: the same atlas multiplied by a grey-brown (QA look note).
static func _rock_mat(ctx: Dictionary) -> Material:
	var ms: Dictionary = ctx["mats"]
	if ms.has("rock_tint"): return ms["rock_tint"]
	var m := (_mat(ctx, "nature") as StandardMaterial3D).duplicate() as StandardMaterial3D
	m.albedo_color = Color(0.58, 0.55, 0.5); ms["rock_tint"] = m; return m

# The first mesh of an FBX piece with its local transform and bounds (cached in ctx).
static func _mesh_of(ctx: Dictionary, key: String) -> Dictionary:
	var inst := _scene(ctx, key).instantiate() as Node3D
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		var local := Transform3D.IDENTITY; var n: Node = m
		while n != null and n != inst: local = (n as Node3D).transform * local; n = n.get_parent()
		var r := {"mesh": m.mesh, "local": local, "aabb": m.mesh.get_aabb()}
		inst.free(); return r
	inst.free(); return {}
