extends RefCounted
# Buildings as the RTS sees them: the World thread's furnished rooms (world/interiors.gd `rooms`) grouped by building,
# keeping only rooms a person can walk to (on the navigation mesh). Gives "which building is under this click" and
# the rooms of a building in a sensible visiting order. Read-only: nothing here changes the world.
const REACH_XZ := 1.5               # a room is walkable if the mesh has a point this close under its centre
var _by_name: Dictionary = {}       # building name -> {name, center, radius, rooms: Array[Dictionary]}
var _built: bool = false

func build(level: Node) -> void:
	_by_name.clear(); _built = true
	var inter: Variant = level.get("interiors")
	var nav: Node = level.get("nav")
	if inter == null or nav == null or not nav.get("ready_to_use"): _built = false; return
	for r: Dictionary in inter.get("rooms"):
		var c: Vector3 = r.center
		var on: Vector3 = nav.call("snap", c)
		if Vector2(on.x - c.x, on.z - c.z).length() > REACH_XZ or absf(on.y - c.y) > 2.0: continue
		var b: Dictionary = _by_name.get(r.building, {"name": r.building, "center": Vector3.ZERO, "radius": 0.0, "rooms": []})
		(b.rooms as Array).append({"pos": on, "tag": r.tag, "radius": r.radius})
		_by_name[r.building] = b
	for k in _by_name:
		var b: Dictionary = _by_name[k]
		var mid := Vector3.ZERO
		for r: Dictionary in b.rooms: mid += r.pos as Vector3
		mid /= (b.rooms as Array).size(); b.center = mid
		var rad := 0.0
		for r: Dictionary in b.rooms: rad = maxf(rad, Vector2(r.pos.x - mid.x, r.pos.z - mid.z).length())
		b.radius = rad + 3.0

func ready(level: Node) -> bool:
	if not _built: build(level)
	return _built

func names() -> Array: return _by_name.keys()

func get_building(n: String) -> Dictionary: return _by_name.get(n, {})

# The building whose rooms are nearest to a clicked point (within `within` metres on the ground plane), or "".
func at_point(p: Vector3, within: float = 5.0) -> String:
	var best := ""; var bd := within
	for k in _by_name:
		for r: Dictionary in (_by_name[k] as Dictionary).rooms:
			var d := Vector2(r.pos.x - p.x, r.pos.z - p.z).length()
			if d < bd: bd = d; best = k as String
	return best

# The rooms of a building as visiting order from `from` (nearest next), split between `n` units: returns n arrays of positions.
func routes(name: String, from: Vector3, n: int) -> Array:
	var b: Dictionary = get_building(name)
	var out: Array = []
	for i in n: out.append([] as Array[Vector3])
	if b.is_empty(): return out
	var left: Array = (b.rooms as Array).duplicate()
	var cur := from; var i := 0
	while not left.is_empty():
		var best := 0; var bd := 1e18
		for k in left.size():
			var d := (left[k].pos as Vector3).distance_squared_to(cur)
			if d < bd: bd = d; best = k
		var room: Dictionary = left.pop_at(best)
		(out[i % n] as Array).append(room.pos as Vector3); cur = room.pos; i += 1
	return out

# The room tag at a visited position (kitchen, bedroom...), "" if unknown.
func tag_at(bname: String, pos: Vector3) -> String:
	for r: Dictionary in (get_building(bname).get("rooms", []) as Array):
		if Vector2(r.pos.x - pos.x, r.pos.z - pos.z).length() < 1.0: return r.tag as String
	return ""
