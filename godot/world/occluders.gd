extends RefCounted
# Occlusion culling for street views: one box occluder inside every large building, so what stands behind a block of
# buildings is not drawn. The box is a bit smaller than the building (balconies and eaves stay drawn). Standing inside a
# building, its own box must be off (the camera would be inside a solid): Level switches it by the player's position.
const SKIP := ["Door", "Sign", "Beam", "Pylon", "Walkway", "Decoration", "Tent", "Shelter", "Dome", "Trailer", "Cooling", "Water", "Crane", "HeliPad", "Fence", "Wall", "Stool", "Booth", "Table", "Text", "Bunker", "Quarantine"]
const MIN_XZ := 8.0
const MIN_Y := 4.5
const SHRINK := Vector3(1.4, 0.8, 1.4)

# Returns [{node, box: AABB}] for the occluders it added under `into`.
static func build(city: Node, into: Node3D) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for b in city.get_node("Buildings").get_children():
		var nm := String(b.name)
		if not nm.begins_with("SM_Bld_") or not (b is Node3D): continue
		var skip := false
		for f: String in SKIP:
			if nm.contains(f): skip = true; break
		if skip: continue
		var box := _aabb(b as Node3D)
		if box.size.x < MIN_XZ or box.size.z < MIN_XZ or box.size.y < MIN_Y: continue
		var occ := OccluderInstance3D.new()
		var bo := BoxOccluder3D.new(); bo.size = box.size - SHRINK
		occ.occluder = bo
		into.add_child(occ); occ.global_position = box.get_center() - Vector3(0, SHRINK.y * 0.25, 0)
		out.append({"node": occ, "box": box})
	return out

static func _aabb(n: Node3D) -> AABB:
	var box := AABB(); var first := true
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var c: Node = stack.pop_back(); stack.append_array(c.get_children())
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
			var b := (c as MeshInstance3D).global_transform * (c as MeshInstance3D).get_aabb()
			if first: box = b; first = false
			else: box = box.merge(b)
	return box
