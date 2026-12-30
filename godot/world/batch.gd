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
	var job := begin(root, into)
	while not step(job, 1 << 60): pass
	return job["result"]

# The same work in slices, so a region that streams in does not stall a frame: `step(job, budget_us)` does at most about budget_us of work
# and returns true when finished (job["result"] is then the dictionary run() returns). Phases: 0 collect, 1 multimeshes, 2 gather singles, 3 commit merged meshes.
static func begin(root: Node, into: Node3D) -> Dictionary:
	return {"into": into, "phase": 0, "stack": [root] as Array[Node], "groups": {}, "total": 0, "keys": [], "i": 0, "made": {}, "leftovers": [], "batched": 0, "chunks": 0,
		"buckets": {}, "bkeys": [], "merged": 0, "result": {}}

static func step(job: Dictionary, budget_us: int) -> bool:
	var t0 := Time.get_ticks_usec()
	var into := job["into"] as Node3D
	match int(job["phase"]):
		0:
			var stack: Array = job["stack"]; var groups: Dictionary = job["groups"]
			while not stack.is_empty():
				if Time.get_ticks_usec() - t0 > budget_us: return false
				var n: Node = stack.pop_back()
				stack.append_array(n.get_children())
				if not (n is MeshInstance3D): continue
				var mi := n as MeshInstance3D
				job["total"] = (job["total"] as int) + 1
				if mi.mesh == null or not mi.is_visible_in_tree() or mi.skin != null: continue
				if _moves(mi) or mi.has_meta("geo"): continue      # doors swing or break, geography is edited in the map editor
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
			job["keys"] = groups.keys(); job["i"] = 0; job["phase"] = 1
		1:
			var keys: Array = job["keys"]; var groups: Dictionary = job["groups"]; var made: Dictionary = job["made"]; var leftovers: Array = job["leftovers"]
			while int(job["i"]) < keys.size():
				if Time.get_ticks_usec() - t0 > budget_us: return false
				var list: Array = groups[keys[int(job["i"])]]; job["i"] = int(job["i"]) + 1
				if list.size() < MIN_GROUP:
					for mi in list: leftovers.append(mi)
					continue
				var first := list[0] as MeshInstance3D
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = _mesh_with_materials(first, made)
				mm.instance_count = list.size()
				for i in list.size(): mm.set_instance_transform(i, into.global_transform.affine_inverse() * (list[i] as MeshInstance3D).global_transform)     # relative to `into`: a region holder that is not at the origin would otherwise double its own offset
				var inst := MultiMeshInstance3D.new()
				inst.multimesh = mm
				inst.material_override = first.material_override
				if _keep_far(first): inst.set_meta("keep_far", true)       # land, mountains and the like are never hidden by fog distance
				inst.cast_shadow = first.cast_shadow; inst.layers = first.layers; inst.gi_mode = first.gi_mode
				_apply_range(inst, first, first.global_transform)
				into.add_child(inst)
				for mi in list: _hide(mi as MeshInstance3D)
				job["batched"] = (job["batched"] as int) + list.size(); job["chunks"] = (job["chunks"] as int) + 1
			job["i"] = 0; job["phase"] = 2
		2:
			# What cannot be a MultiMesh (a mesh that occurs once in its chunk) is merged instead: all such surfaces that share a
			# material, a chunk and a range class become one static mesh, one draw call. Colliders stay on the original nodes.
			var list: Array = job["leftovers"]; var buckets: Dictionary = job["buckets"]
			while int(job["i"]) < list.size():
				if Time.get_ticks_usec() - t0 > budget_us: return false
				var mi := list[int(job["i"])] as MeshInstance3D; job["i"] = int(job["i"]) + 1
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
					(b["st"] as SurfaceTool).append_from(mi.mesh, s, into.global_transform.affine_inverse() * gt)
					b["n"] = (b["n"] as int) + 1
				_hide(mi)
			job["bkeys"] = buckets.keys(); job["i"] = 0; job["phase"] = 3
		3:
			var bkeys: Array = job["bkeys"]; var buckets: Dictionary = job["buckets"]
			while int(job["i"]) < bkeys.size():
				if Time.get_ticks_usec() - t0 > budget_us: return false
				var b: Dictionary = buckets[bkeys[int(job["i"])]]; job["i"] = int(job["i"]) + 1
				var mesh := (b["st"] as SurfaceTool).commit()
				if mesh == null or mesh.get_surface_count() == 0: continue
				var inst := MeshInstance3D.new(); inst.mesh = mesh
				inst.cast_shadow = b["shadow"] as GeometryInstance3D.ShadowCastingSetting; inst.layers = b["layers"] as int
				if b["keep"] as bool: inst.set_meta("keep_far", true)
				var rng: Array = b["rng"]
				if not rng.is_empty():
					inst.visibility_range_end = (rng[1] as float) + (rng[2] as float) * 0.7; inst.visibility_range_end_margin = 10.0
				into.add_child(inst); job["merged"] = (job["merged"] as int) + 1
			job["result"] = {"before": job["total"], "batched": job["batched"], "chunks": job["chunks"], "merged": (job["leftovers"] as Array).size(), "merged_meshes": job["merged"]}
			job["phase"] = 4
	return int(job["phase"]) >= 4

# Hide a mesh that is now drawn by a batch. `visible = false` also hides every child, and some children stay individual nodes (whole
# building pieces such as high-rise floor stacks, doors): their parent must stay "visible" but draw nothing, or the building vanishes and
# only its batched roof floats in the sky.
static func _hide(mi: MeshInstance3D) -> void:
	if _keeps_child(mi): mi.layers = 0
	else: mi.visible = false

static func _keeps_child(n: Node) -> bool:
	for c in n.get_children():
		if c is MeshInstance3D:
			var m := c as MeshInstance3D
			if m.visible and (_moves(m) or m.has_meta("geo") or _is_real_building(m)): return true
		if _keeps_child(c): return true
	return false

# A door (or part of one): it swings, rolls up or breaks, so it stays its own node.
static func _moves(mi: Node) -> bool:
	var n := String(mi.name)
	if n.begins_with("SM_Bld_Door") or n.contains("Diner_Door"): return true
	for p in [mi, mi.get_parent()]:
		if p != null and (load("res://world/containers.gd") as GDScript).call("is_door", String(p.name)): return true
	return false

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
