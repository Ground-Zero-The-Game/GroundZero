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
	var space := p.get_world_3d().direct_space_state
	var feet := p.global_position
	var ex := [p.get_rid()]
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(feet + Vector3(0, 0.3, 0), feet + Vector3(0, 0.3, 0) + dir * REACH, MASK, ex))
	if hit.is_empty(): return {}
	var c: Vector3 = hit.position
	var norm: Vector3 = hit.normal
	if absf(norm.y) > 0.5: return {}                      # a slope, not a wall
	# top of the obstacle: look down just past the wall face
	var probe_xz := c + dir * 0.12
	var top := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(probe_xz.x, feet.y + 2.4, probe_xz.z), Vector3(probe_xz.x, feet.y - 0.2, probe_xz.z), MASK, ex))
	if top.is_empty(): return {}
	var h: float = (top.position as Vector3).y - feet.y
	if h < MIN_H or h > 2.1: return {}
	var cls := "vault" if h <= (CLASSES.vault.max_h as float) else "climb"
	var cd: Dictionary = CLASSES[cls]
	# headroom above the top for the body
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create((top.position as Vector3) + Vector3(0, 0.1, 0), (top.position as Vector3) + Vector3(0, 1.7, 0), MASK, ex)).is_empty(): return {}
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
	if land == Vector3.INF or thick > (cd.max_thick as float): return {}
	var mid := (c + land) * 0.5
	var apex := Vector3(mid.x, (top.position as Vector3).y + (cd.arc as float), mid.z)
	return {"cls": cls, "start": feet, "apex": apex, "land": land, "dur": cd.dur, "clip": cd.clip, "speed": cd.speed}

# Where the body is t seconds into the move (0..dur): a smooth arc start -> apex -> land.
static func point(o: Dictionary, t: float) -> Vector3:
	var u := clampf(t / (o.dur as float), 0.0, 1.0)
	u = u * u * (3.0 - 2.0 * u)
	var a: Vector3 = o.start; var b: Vector3 = o.apex; var c: Vector3 = o.land
	return (a * (1.0 - u) * (1.0 - u) + b * 2.0 * (1.0 - u) * u + c * u * u)
