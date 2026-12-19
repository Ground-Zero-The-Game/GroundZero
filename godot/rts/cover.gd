extends RefCounted
# Finds cover spots around a point: places where a wall, car or barrier stands right in front of you
# on the side the threat comes from. Dynamic (ray probes against the level), so it works on any map
# without a baked table; a baked cover table (R2) can replace find() later with the same output.
# A spot: {pos: Vector3, kind: &"low" | &"high", dir: Vector3 (toward the threat)}.
const STEP := 1.0
const HUG := 0.55                   # stand this far from the obstacle (back almost against it)
const REACH := 1.3                  # the obstacle must be this close in front
const LOW_Y := 0.55                 # probe heights: a low wall or car stops the low probe only
const HIGH_Y := 1.6

static func find(world: World3D, nav: Node, centre: Vector3, threat_dir: Vector3, radius: float = 6.0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var d := Vector3(threat_dir.x, 0.0, threat_dir.z)
	if d.length() < 0.01: return out
	d = d.normalized()
	var space := world.direct_space_state
	var n := int(radius / STEP)
	for ix in range(-n, n + 1):
		for iz in range(-n, n + 1):
			var p := centre + Vector3(ix * STEP, 0.0, iz * STEP)
			if Vector2(p.x - centre.x, p.z - centre.z).length() > radius: continue
			if nav != null and nav.get("ready_to_use"):
				var on: Vector3 = nav.call("snap", p)
				if Vector2(on.x - p.x, on.z - p.z).length() > 0.7: continue
				p = on
			var lo := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, LOW_Y, 0), p + Vector3(0, LOW_Y, 0) + d * REACH, 1))
			if lo.is_empty() or (lo.normal as Vector3).y > 0.5: continue          # nothing there, or just the ground
			var face_pt: Vector3 = lo.position
			var spot := Vector3(face_pt.x - d.x * HUG, p.y, face_pt.z - d.z * HUG)     # right up against the obstacle, not floating 1 m off it
			if nav != null and nav.get("ready_to_use"):
				var on2: Vector3 = nav.call("snap", spot)
				if Vector2(on2.x - spot.x, on2.z - spot.z).length() > 1.2: continue        # nowhere to stand near the obstacle (the mesh keeps ~0.7 m off walls): not a cover spot
				spot = on2                                                              # the closest walkable point to the wall
			var dup := false
			for o in out:
				if Vector2((o.pos as Vector3).x - spot.x, (o.pos as Vector3).z - spot.z).length() < 0.8: dup = true; break
			if dup: continue
			var hi := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, HIGH_Y, 0), p + Vector3(0, HIGH_Y, 0) + d * REACH, 1))
			out.append({"pos": spot, "kind": &"high" if not hi.is_empty() else &"low", "dir": d})
	return out

# The candidate nearest to `p` within `max_d`, or an empty dictionary.
static func nearest(cands: Array[Dictionary], p: Vector3, max_d: float, taken: Array = []) -> Dictionary:
	var best: Dictionary = {}; var bd := max_d
	for c in cands:
		if taken.has(c): continue
		var dd := Vector2((c.pos as Vector3).x - p.x, (c.pos as Vector3).z - p.z).length()
		if dd < bd: bd = dd; best = c
	return best
