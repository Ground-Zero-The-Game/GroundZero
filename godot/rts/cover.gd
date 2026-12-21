extends RefCounted
# Finds cover spots around a point: places where a wall, car or barrier stands right in front of you
# on the side the threat comes from. Dynamic (ray probes against the level), so it works on any map
# without a baked table; a baked cover table (R2) can replace find() later with the same output.
# A spot: {pos: Vector3, kind: &"low" | &"high", dir: Vector3 (toward the threat), peek}.
# With the baked map (rts/cover_map.gd, built once from the level's colliders) find() is a table lookup over every solid obstacle; without it
# (no level colliders baked yet) it falls back to probing.
const STEP := 1.0
const HUG := 0.55                   # stand this far from the obstacle (back almost against it)
const REACH := 1.3                  # the obstacle must be this close in front
const LOW_Y := 0.55                 # probe heights: a low wall or car stops the low probe only
const HIGH_Y := 1.6

const CoverMap := preload("res://rts/cover_map.gd")
static var _nav: Node

static func find(world: World3D, nav: Node, centre: Vector3, threat_dir: Vector3, radius: float = 6.0) -> Array[Dictionary]:
	_nav = nav
	if CoverMap.baked: return CoverMap.query(centre, threat_dir, radius)
	var out: Array[Dictionary] = []
	var d := Vector3(threat_dir.x, 0.0, threat_dir.z)
	if d.length() < 0.01: return out
	d = d.normalized()
	var space := world.direct_space_state
	var step := STEP if radius <= 7.0 else STEP * 1.5                # wide searches (long line moves) use a coarser grid
	var n := int(radius / step)
	for ix in range(-n, n + 1):
		for iz in range(-n, n + 1):
			var p := centre + Vector3(ix * step, 0.0, iz * step)
			if Vector2(p.x - centre.x, p.z - centre.z).length() > radius: continue
			var lo := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, LOW_Y, 0), p + Vector3(0, LOW_Y, 0) + d * REACH, 1))
			if lo.is_empty() or (lo.normal as Vector3).y > 0.5: continue          # nothing there, or just the ground
			var face_pt: Vector3 = lo.position
			var spot := Vector3(face_pt.x - d.x * HUG, p.y, face_pt.z - d.z * HUG)     # right up against the obstacle, not floating 1 m off it
			if nav != null and nav.get("ready_to_use"):
				var on2: Vector3 = nav.call("snap", spot)                              # the spot must be reachable on foot; the mesh margin is ignored for the final step
				if Vector2(on2.x - spot.x, on2.z - spot.z).length() > 3.0: continue
				spot.y = on2.y
			var dup := false
			for o in out:
				if Vector2((o.pos as Vector3).x - spot.x, (o.pos as Vector3).z - spot.z).length() < 0.8: dup = true; break
			if dup: continue
			var hi := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, HIGH_Y, 0), p + Vector3(0, HIGH_Y, 0) + d * REACH, 1))
			# peek: is the obstacle's edge right beside this spot? If one side is open and the other is not, the unit leans out toward the open side
			var lat := Vector3(-d.z, 0.0, d.x)                                         # to the right of facing (d x up)
			var right_clear := space.intersect_ray(PhysicsRayQueryParameters3D.create(spot + lat * 0.9 + Vector3(0, LOW_Y, 0), spot + lat * 0.9 + Vector3(0, LOW_Y, 0) + d * REACH, 1)).is_empty()
			var left_clear := space.intersect_ray(PhysicsRayQueryParameters3D.create(spot - lat * 0.9 + Vector3(0, LOW_Y, 0), spot - lat * 0.9 + Vector3(0, LOW_Y, 0) + d * REACH, 1)).is_empty()
			var peek := 0.0
			if right_clear and not left_clear: peek = 1.0
			elif left_clear and not right_clear: peek = -1.0
			out.append({"pos": spot, "kind": &"high" if not hi.is_empty() else &"low", "dir": d, "peek": peek})
	return out

# The candidate nearest to `p` within `max_d`, or an empty dictionary.
static func nearest(cands: Array[Dictionary], p: Vector3, max_d: float, taken: Array = []) -> Dictionary:
	var best: Dictionary = {}; var bd := max_d
	for c in cands:
		if taken.has(c): continue
		var dd := Vector2((c.pos as Vector3).x - p.x, (c.pos as Vector3).z - p.z).length()
		if dd < bd and absf((c.pos as Vector3).y - p.y) <= 0.7 and _reachable(c): bd = dd; best = c         # not onto a ledge or a vehicle roof
	return best

# Baked spots are checked against the navmesh only when they are about to be chosen (one snap each, cached on the spot).
static func _reachable(c: Dictionary) -> bool:
	var v: int = c.get("valid", 1)
	if v >= 0: return v == 1
	if _nav == null or not _nav.get("ready_to_use"): c["valid"] = 1; return true
	var spot: Vector3 = c.pos
	var on2: Vector3 = _nav.call("snap", spot)
	if Vector2(on2.x - spot.x, on2.z - spot.z).length() > 3.0 or absf(on2.y - spot.y) > 2.5: c["valid"] = 0; return false
	c.pos = Vector3(spot.x, on2.y, spot.z); c["valid"] = 1
	return true
