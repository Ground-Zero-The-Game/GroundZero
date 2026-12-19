extends RefCounted
# Vault and climb over barriers (backlog M1). The obstacle is read straight from the physics world (its height and the
# ground on the far side); World can later tag obstacles with a "vault_class" meta to override. Looks are data: the clip per
# class is named in CLASSES, so real Mixamo vault/climb clips are a data change.
const CLASSES := {
	"vault": {"max_h": 1.25, "max_thick": 1.6, "dur": 0.75, "clip": "Jump_Idle", "arc": 0.28, "speed": 1.0},     # hop over a low barrier
	"climb": {"max_h": 2.1, "max_thick": 1.2, "dur": 1.5, "clip": "Jump_Idle", "arc": 0.15, "speed": 0.7},      # pull up and over a tall one
}
const MIN_H := 0.45          # lower than this the normal step-up handles it
const REACH := 1.25          # how far ahead of the body an obstacle can be to start
const MASK := 1

# Looks ahead of body `p` (a CharacterBody3D): returns {} or {cls, start, apex, land, dur, clip, speed}.
static func probe(p: CharacterBody3D, dir: Vector3) -> Dictionary:
	return _probe(p, dir, [])

# why: filled with one short reason when nothing can be vaulted (the survey tool and tests read it).
static func _probe(p: CharacterBody3D, dir: Vector3, why: Array) -> Dictionary:
	var space := p.get_world_3d().direct_space_state
	var feet := p.global_position
	var ex := [p.get_rid()]
	# look ahead at several heights and take the nearest thing (a chain-link fence, a car above its wheels or a railing has gaps at knee height)
	var hit := {}
	for hy: float in [0.3, 0.6, 0.95, 1.3]:
		var hh := space.intersect_ray(PhysicsRayQueryParameters3D.create(feet + Vector3(0, hy, 0), feet + Vector3(0, hy, 0) + dir * REACH, MASK, ex))
		if not hh.is_empty() and (hit.is_empty() or feet.distance_to(hh.position as Vector3) < feet.distance_to(hit.position as Vector3)): hit = hh
	if hit.is_empty(): why.append("nothing within reach"); return {}
	var c: Vector3 = hit.position
	var norm: Vector3 = hit.normal
	if absf(norm.y) > 0.5: why.append("a slope, not a wall"); return {}
	# top of the obstacle: look down at the wall face and a little behind it (thin railings and fences), keep the highest
	var top := {}
	for off: float in [0.04, 0.15, 0.3]:
		var probe_xz := c + dir * off
		var tt := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(probe_xz.x, feet.y + 2.4, probe_xz.z), Vector3(probe_xz.x, feet.y - 0.2, probe_xz.z), MASK, ex))
		if not tt.is_empty() and (top.is_empty() or (tt.position as Vector3).y > (top.position as Vector3).y): top = tt
	if top.is_empty(): why.append("no top found above the wall face"); return {}
	var h: float = (top.position as Vector3).y - feet.y
	if h < MIN_H: why.append("too low (%.2f m)" % h); return {}
	if h > 2.1: why.append("too tall (%.2f m)" % h); return {}
	var cls := "vault" if h <= (CLASSES.vault.max_h as float) else "climb"
	var cd: Dictionary = CLASSES[cls]
	# headroom above the top for the body
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create((top.position as Vector3) + Vector3(0, 0.1, 0), (top.position as Vector3) + Vector3(0, 1.7, 0), MASK, ex)).is_empty(): why.append("no headroom above the top"); return {}
	# landing: the first place beyond the far edge where the ground drops back near our own level
	var thick := 0.0
	var land := Vector3.INF
	var d := 0.15
	while d <= (cd.max_thick as float) + 0.8:
		var q := c + dir * d
		var g := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(q.x, (top.position as Vector3).y + 1.0, q.z), Vector3(q.x, feet.y - 1.0, q.z), MASK, ex))
		if not g.is_empty() and ((g.position as Vector3).y - feet.y) < 0.35:
			var q2 := c + dir * (d + 0.3)        # a step beyond the edge, so the capsule clears it
			var g2 := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(q2.x, (top.position as Vector3).y + 1.0, q2.z), Vector3(q2.x, feet.y - 1.0, q2.z), MASK, ex))
			if not g2.is_empty() and ((g2.position as Vector3).y - feet.y) < 0.35:
				land = Vector3(q2.x, (g2.position as Vector3).y, q2.z); thick = d; break
		d += 0.15
	if land == Vector3.INF or thick > (cd.max_thick as float): why.append("no landing within %.1f m (too thick or no ground)" % ((cd.max_thick as float) + 0.8)); return {}
	var mid := (c + land) * 0.5
	var apex := Vector3(mid.x, (top.position as Vector3).y + (cd.arc as float), mid.z)
	return {"cls": cls, "start": feet, "apex": apex, "land": land, "dur": cd.dur, "clip": cd.clip, "speed": cd.speed}

# Where the body is t seconds into the move (0..dur): a smooth arc start -> apex -> land.
static func point(o: Dictionary, t: float) -> Vector3:
	var u := clampf(t / (o.dur as float), 0.0, 1.0)
	u = u * u * (3.0 - 2.0 * u)
	var a: Vector3 = o.start; var b: Vector3 = o.apex; var c: Vector3 = o.land
	return (a * (1.0 - u) * (1.0 - u) + b * 2.0 * (1.0 - u) * u + c * u * u)
