extends RefCounted
# Draw-call batching for the city: the demo scene is ~8000 separate MeshInstance3D nodes, each its
# own draw call (and again in the shadow pass). Instances of the same mesh and material that are
# close together are drawn as one MultiMesh instead. The look is identical; physics is untouched
# (the colliders are separate nodes and stay where they are). Mirrored instances (negative scale)
# stay as they are: MultiMesh would draw them inside out.
const CELL := 96.0       # chunk size in metres: keeps frustum culling useful
const MIN_GROUP := 2     # fewer instances than this: not worth a MultiMesh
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
		if String(mi.name).begins_with("SM_Bld_Door_Barricaded"): continue      # breakable: must stay a node (world/containers.gd)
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
	for key in groups:
		var list: Array = groups[key]
		if list.size() < MIN_GROUP:
			for mi in list: _apply_range(mi as MeshInstance3D, mi as MeshInstance3D, (mi as MeshInstance3D).global_transform)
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
		inst.cast_shadow = first.cast_shadow; inst.layers = first.layers; inst.gi_mode = first.gi_mode
		_apply_range(inst, first, first.global_transform)
		into.add_child(inst)
		for mi in list: (mi as MeshInstance3D).visible = false
		batched += list.size(); chunks += 1
	return {"before": total, "batched": batched, "chunks": chunks}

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
