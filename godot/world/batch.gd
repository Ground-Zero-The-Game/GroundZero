extends RefCounted
# Draw-call batching for the city: the demo scene is ~8000 separate MeshInstance3D nodes, each its
# own draw call (and again in the shadow pass). Instances of the same mesh and material that are
# close together are drawn as one MultiMesh instead. The look is identical; physics is untouched
# (the colliders are separate nodes and stay where they are). Mirrored instances (negative scale)
# stay as they are: MultiMesh would draw them inside out.
const CELL := 96.0       # chunk size in metres: keeps frustum culling useful
const MIN_GROUP := 2     # fewer instances than this: not worth a MultiMesh
const MERGE_CELL := 40.0 # merged singles use small chunks: frustum culling still works on them
# Street clutter ("SM_Prop_*") is hidden beyond a distance by its size; fog hides most of the pop. Chunks of
# clutter are small, because the range is measured to the chunk's centre. Ground, terrain, trees and buildings
# are never hidden. [largest dimension up to, hide beyond (m), chunk size (m)]
const CLUTTER := [[1.5, 70.0, 32.0], [4.0, 130.0, 48.0], [10.0, 220.0, 64.0]]
const NEAR_NOSHADOW := 0.5     # props smaller than this cast no shadow: they are only worth a draw call, not two

# Returns {"before": mesh instances, "batched": hidden originals, "chunks": multimeshes made}.
static func run(root: Node, into: Node3D) -> Dictionary:
	var groups := {}
	var total := 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if not (n is MeshInstance3D): continue
		var mi := n as MeshInstance3D
		total += 1
		if mi.mesh == null or not mi.is_visible_in_tree() or mi.skin != null: continue
		if String(mi.name).begins_with("SM_Bld_Door") or String(mi.name).contains("Diner_Door") or mi.has_meta("geo"): continue      # doors swing or break, geography is edited in the map editor: they stay nodes (world/containers.gd, map_world.gd)
		if _is_real_building(mi): continue                                      # whole buildings stay nodes: the RTS thread cuts their roof away (rts/roofs.gd)
		var gt := mi.global_transform
		if gt.basis.determinant() < 0.0: continue
		var key := str(mi.mesh.get_rid().get_id()) + "|" + str(mi.material_override.get_rid().get_id() if mi.material_override else 0) \
			+ "|" + str(mi.cast_shadow) + "|" + str(mi.layers) + "|" + str(mi.gi_mode)
		for s in mi.mesh.get_surface_count():       # the prefabs set their materials as per-surface overrides
			var o := mi.get_surface_override_material(s)
			if o != null: key += "|s%d:%d" % [s, o.get_rid().get_id()]
		var rng := _clutter(mi, gt)
		var cell := CELL if rng.is_empty() else rng[2] as float
		key += "|%d,%d,%d" % [floori(gt.origin.x / cell), floori(gt.origin.z / cell), rng[0] if not rng.is_empty() else -1]
		if not groups.has(key): groups[key] = []
		(groups[key] as Array).append(mi)
	var batched := 0; var chunks := 0
	var made := {}
	var leftovers: Array = []
	for key in groups:
		var list: Array = groups[key]
		if list.size() < MIN_GROUP:
			for mi in list: leftovers.append(mi)
			continue
		var first := list[0] as MeshInstance3D
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _mesh_with_materials(first, made)
		mm.instance_count = list.size()
		for i in list.size(): mm.set_instance_transform(i, (list[i] as MeshInstance3D).global_transform)
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.material_override = first.material_override
		if _keep_far(first): inst.set_meta("keep_far", true)       # land, mountains and the like are never hidden by fog distance
		inst.cast_shadow = first.cast_shadow; inst.layers = first.layers; inst.gi_mode = first.gi_mode
		_apply_range(inst, first, first.global_transform)
		into.add_child(inst)
		for mi in list: (mi as MeshInstance3D).visible = false
		batched += list.size(); chunks += 1
	var merged := _merge(leftovers, into)
	return {"before": total, "batched": batched, "chunks": chunks, "merged": leftovers.size(), "merged_meshes": merged}

# A whole building (not a door, sign or porch piece): big in plan and tall. About 130 of these stay individual nodes so a roof can fade.
static func _is_real_building(mi: MeshInstance3D) -> bool:
	if not String(mi.name).begins_with("SM_Bld_") or mi.mesh == null: return false
	var sz := mi.mesh.get_aabb().size * mi.global_transform.basis.get_scale()
	return sz.x >= 8.0 and sz.z >= 8.0 and sz.y >= 4.5

# Things that make the horizon: terrain pieces and mountains stay drawn at any distance.
static func _keep_far(mi: Node) -> bool:
	var par := mi.get_parent()
	var nm := String(mi.name)
	return (par != null and String(par.name) == "Terrain") or nm.contains("Mountain") or nm.contains("Skydome") or nm.contains("Cloud") or nm.contains("Background") or nm.contains("Lake")

# [row index, hide distance, chunk size] for street clutter, or [] for things that are always drawn.
static func _clutter(mi: MeshInstance3D, gt: Transform3D) -> Array:
	if not String(mi.name).begins_with("SM_Prop_"): return []
	var a := mi.mesh.get_aabb().size * gt.basis.get_scale()
	var big := maxf(a.x, maxf(a.y, a.z))
	for i in CLUTTER.size():
		if big <= (CLUTTER[i][0] as float): return [i, CLUTTER[i][1], CLUTTER[i][2]]
	return []

static func _apply_range(g: GeometryInstance3D, mi: MeshInstance3D, gt: Transform3D) -> void:
	var rng := _clutter(mi, gt)
	if rng.is_empty(): return
	g.visibility_range_end = rng[1] as float; g.visibility_range_end_margin = 10.0
	var a := mi.mesh.get_aabb().size * gt.basis.get_scale()
	if maxf(a.x, maxf(a.y, a.z)) < NEAR_NOSHADOW: g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# MultiMeshInstance3D has no per-surface overrides, so the instance's materials are put on a copy of
# the mesh (one copy per mesh+materials, shared by every chunk).
static func _mesh_with_materials(mi: MeshInstance3D, made: Dictionary) -> Mesh:
	var key := str(mi.mesh.get_rid().get_id())
	var any := false
	for s in mi.mesh.get_surface_count():
		var o := mi.get_surface_override_material(s)
		if o != null: key += "|%d:%d" % [s, o.get_rid().get_id()]; any = true
	if not any: return mi.mesh
	if not made.has(key):
		var copy := mi.mesh.duplicate() as Mesh
		for s in mi.mesh.get_surface_count():
			var o := mi.get_surface_override_material(s)
			if o != null: copy.surface_set_material(s, o)
		made[key] = copy
	return made[key]

# What cannot be a MultiMesh (a mesh that occurs once in its chunk) is merged instead: all such surfaces that share a
# material, a chunk and a range class become one static mesh, one draw call. Colliders stay on the original nodes.
static func _merge(list: Array, into: Node3D) -> int:
	var buckets := {}
	for it in list:
		var mi := it as MeshInstance3D
		var gt := mi.global_transform
		var rng := _clutter(mi, gt)
		var cell := MERGE_CELL if rng.is_empty() else minf(rng[2] as float, MERGE_CELL)
		for s in mi.mesh.get_surface_count():
			var mat: Material = mi.get_surface_override_material(s)
			if mat == null: mat = mi.mesh.surface_get_material(s)
			if mi.material_override != null: mat = mi.material_override
			if mat == null: continue
			var key := "%d|%d,%d|%d|%d|%d" % [mat.get_rid().get_id(), floori(gt.origin.x / cell), floori(gt.origin.z / cell), rng[0] if not rng.is_empty() else -1, mi.cast_shadow, mi.layers]
			if not buckets.has(key):
				var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_material(mat)
				buckets[key] = {"st": st, "rng": rng, "keep": _keep_far(mi), "shadow": mi.cast_shadow, "layers": mi.layers, "n": 0}
			var b: Dictionary = buckets[key]
			(b["st"] as SurfaceTool).append_from(mi.mesh, s, gt)
			b["n"] = (b["n"] as int) + 1
		mi.visible = false
	var made := 0
	for key in buckets:
		var b: Dictionary = buckets[key]
		var mesh := (b["st"] as SurfaceTool).commit()
		if mesh == null or mesh.get_surface_count() == 0: continue
		var inst := MeshInstance3D.new(); inst.mesh = mesh
		inst.cast_shadow = b["shadow"] as GeometryInstance3D.ShadowCastingSetting; inst.layers = b["layers"] as int
		if b["keep"] as bool: inst.set_meta("keep_far", true)
		var rng: Array = b["rng"]
		if not rng.is_empty():
			inst.visibility_range_end = (rng[1] as float) + (rng[2] as float) * 0.7; inst.visibility_range_end_margin = 10.0
		into.add_child(inst); made += 1
	return made
