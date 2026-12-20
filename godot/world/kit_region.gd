extends RefCounted
# Kit regions (M5): the Synty "SourceFiles" packs (Prison, Police Station, Woodland, Alpine) are modular kits, not assembled maps, so a region
# is GENERATED from their pieces by a layout function. Everything is data: LAYOUTS says where each piece goes, MATS gives each role a tileable
# texture (placeholder look, rule 1). `build(kit)` returns a Node3D (call it on a worker thread; nothing is in the tree yet).
# Pieces are placed by the centre of their footprint with their base on y = 0, so the exact pivot of a piece does not matter.
const PACK := {"prison": "res://Assets/PolygonPrison/"}
# role -> [texture file, uv scale hint (unused), alpha-cut]
const MATS := {
	"fence": ["Prison_Wire_01.png", true], "wall": ["Brick_Large_01.png", false], "roof": ["Prison_Corrugated_01.png", false],
	"tower": ["Stucco_01.png", false], "prop": ["Stucco_01.png", false], "ground": ["Grass_Dry_01.png", false], "floor": ["Tile_Ground_01.png", false],
}
const GRASS := Color(0.45, 0.47, 0.32)

static func build(kit: String, size: float = 256.0) -> Node3D:
	var root := Node3D.new(); root.name = "Kit_" + kit
	var ctx := {"kit": kit, "root": root, "scenes": {}, "mats": {}, "aabbs": {}}
	_ground(ctx, size)
	match kit:
		"prison": _prison(ctx)
	return root

# --- placing -------------------------------------------------------------------
static func _scene(ctx: Dictionary, fbx: String) -> PackedScene:
	var sc: Dictionary = ctx["scenes"]
	if not sc.has(fbx): sc[fbx] = load((PACK[ctx["kit"]] as String) + "FBX/" + fbx + ".fbx")
	return sc[fbx]

static func _mat(ctx: Dictionary, role: String) -> Material:
	var ms: Dictionary = ctx["mats"]
	if ms.has(role): return ms[role]
	var def: Array = MATS[role]
	var m := StandardMaterial3D.new(); m.roughness = 1.0
	var path := (PACK[ctx["kit"]] as String) + "Textures/" + (def[0] as String)
	if ResourceLoader.exists(path): m.albedo_texture = load(path)
	if role == "ground": m.uv1_scale = Vector3(40, 40, 1)
	if def[1] as bool: m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; m.alpha_scissor_threshold = 0.5; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	ms[role] = m; return m

# One piece: `pos` = centre of its footprint at ground level (y = base), `yaw` in radians, role picks the material. Returns the wrapper.
static func piece(ctx: Dictionary, fbx: String, pos: Vector3, yaw: float, role: String, solid: bool = true) -> Node3D:
	var inst := _scene(ctx, fbx).instantiate() as Node3D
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
	_hall(ctx, Vector3(-30, 0, -12), 40.0, 12.0, true)             # cell block
	_hall(ctx, Vector3(40, 0, -25), 20.0, 10.0, false)             # guard house
	for i in 4: piece(ctx, "SM_Prop_Prison_Table_01", Vector3(-10 + i * 6.0, 0, 28), 0.0, "prop")

# A rectangular hall of cell-wall pieces (1.25 m) with a 2.5 m doorway in the middle of its south wall, a corrugated roof on top, optional bunk beds.
static func _hall(ctx: Dictionary, centre: Vector3, w: float, d: float, beds: bool) -> void:
	var x0 := centre.x - w * 0.5; var z0 := centre.z - d * 0.5
	var nx := int(round(w / 1.25)); var nz := int(round(d / 1.25))
	for i in nx:
		var x := x0 + 1.25 * (i + 0.5)
		piece(ctx, "SM_Bld_Wall_Cell_Half_01", Vector3(x, 0, z0), 0.0, "wall")
		if absf(x - centre.x) < 1.3: continue                      # doorway gap in the south wall (two half pieces)
		piece(ctx, "SM_Bld_Wall_Cell_Half_01", Vector3(x, 0, z0 + d), 0.0, "wall")
	for j in nz:
		var z := z0 + 1.25 * (j + 0.5)
		piece(ctx, "SM_Bld_Wall_Cell_Half_01", Vector3(x0, 0, z), PI / 2.0, "wall")
		piece(ctx, "SM_Bld_Wall_Cell_Half_01", Vector3(x0 + w, 0, z), PI / 2.0, "wall")
	for i in int(round(w / 2.5)):                                  # roof, 2.5 m tiles at wall height
		for j in int(round(d / 2.5)):
			piece(ctx, "SM_Bld_Roof_Corrugated_01", Vector3(x0 + 2.5 * (i + 0.5), 3.0, z0 + 2.5 * (j + 0.5)), 0.0, "roof", false)
	if beds:
		for i in int(w / 5.0) - 1: piece(ctx, "SM_Prop_Prison_Bunkbed_01", Vector3(x0 + 4.0 + i * 5.0, 0, z0 + 2.0), 0.0, "prop")
