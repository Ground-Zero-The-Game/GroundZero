extends RefCounted
# Follows a street path to a goal for anything the RTS orders around (squad units and the player's pilot).
# plan() once, then tick() each physics frame: it says where to head next and whether the goal is reached.
const REACH := 0.6                  # a waypoint counts as reached inside this
const GOAL := 0.5                   # the goal counts as reached inside this
const SPEED := 3.8                  # for the "am I moving at all" test only

var path: PackedVector3Array = PackedVector3Array()
var pi: int = 0
var goal: Vector3 = Vector3.ZERO
var dest: Vector3 = Vector3.ZERO    # the point to head for now
var done: bool = true
var _stuck: float = 0.0
var _near_t: float = 0.0            # time spent within NEAR of the final spot without reaching it (squad mates shoving each other)
const NEAR := 2.0
const NEAR_GIVE_UP := 4.0
var _retries: int = 0
var _last: Vector3 = Vector3.ZERO

func plan(nav: Node, from: Vector3, to: Vector3) -> void:
	goal = nav.call("snap", to); done = false; _stuck = 0.0; _near_t = 0.0
	path = nav.call("path", from, goal); pi = 1 if path.size() > 1 else 0
	dest = goal

func stop() -> void: done = true; path = PackedVector3Array()

func _flat(a: Vector3, b: Vector3) -> float: return Vector2(a.x - b.x, a.z - b.z).length()

# Returns true while still walking. A unit wedged for 1.2 s plans again from where it stands (twice), then gives up.
func tick(nav: Node, pos: Vector3, dt: float) -> bool:
	if done: return false
	while pi < path.size() - 1 and _flat(path[pi], pos) < REACH: pi += 1
	dest = path[mini(pi, path.size() - 1)] if path.size() > 0 else goal
	if pi >= path.size() - 1 and _flat(dest, pos) < GOAL: done = true; return false
	if pi >= path.size() - 1 and _flat(dest, pos) < NEAR:           # close, but crowded off the exact spot: good enough after a few seconds
		_near_t += dt
		if _near_t > NEAR_GIVE_UP: done = true; return false
	else: _near_t = 0.0
	_stuck += dt
	if Vector2(pos.x - _last.x, pos.z - _last.z).length() > 0.3 * SPEED * dt: _stuck = 0.0      # moving along the ground at a third of speed or better (not just bouncing up and down)
	_last = pos
	if _stuck > 1.2:
		if _retries < 2: _retries += 1; plan(nav, pos, goal)
		else: done = true; return false
	return true

# The rest of the route, from the current waypoint, for drawing.
func route(pos: Vector3) -> PackedVector3Array:
	if done or path.size() == 0: return PackedVector3Array()
	var out := PackedVector3Array([pos])
	for i in range(mini(pi, path.size() - 1), path.size()): out.append(path[i])
	return out
