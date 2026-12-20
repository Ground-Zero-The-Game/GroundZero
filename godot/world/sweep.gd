extends RefCounted
# Room-by-room clearing and looting on foot (I4): what the RTS thread needs to send units through a building.
#   level.sweep.rooms(building)        rooms in sweep order: [{idx, tag, center, radius, floor, entry (spot to go to), cleared, containers: [ids]}]
#   level.sweep.entries(building)      doorway/entry spots on the navmesh, nearest to the street first: [Vector3]
#   level.sweep.set_cleared(building, idx, bool) / is_cleared(...)
#   level.sweep.next_room(building)    the first room not cleared yet (a room dict) or {}
#   level.containers.stand_of(id)      {spot (on the navmesh), face (yaw radians toward the furniture)}, state_of(id) -> "closed"|"searched"|"empty"|"disabled"
# Order: ground floor first, then up; inside a floor the nearest room to the previous one (starting at the entry).
var level: Node
var _rooms := {}              # building -> Array[Dictionary] (built on first request)
var _entries := {}

func _init(l: Node) -> void: level = l

func rooms(building: String) -> Array[Dictionary]:
	if _rooms.has(building): return _rooms[building]
	var list: Array[Dictionary] = []
	var base_y := 1e9
	var src: Array = level.interiors.rooms.filter(func(r: Dictionary) -> bool: return r["building"] == building)
	for r: Dictionary in src: base_y = minf(base_y, (r["center"] as Vector3).y)
	for r: Dictionary in src:
		list.append({"idx": 0, "tag": r["tag"], "center": r["center"], "radius": r["radius"], "floor": roundi(((r["center"] as Vector3).y - base_y) / 3.0), "entry": r["center"], "cleared": false, "containers": [] as Array[int]})
	var ents := entries(building)
	var pos: Vector3 = ents[0] if not ents.is_empty() else (src[0]["center"] if not src.is_empty() else Vector3.ZERO)
	var ordered: Array[Dictionary] = []
	var floors := {}
	for r in list: floors[r["floor"]] = true
	var fl := floors.keys(); fl.sort()
	for f in fl:
		var group := list.filter(func(r: Dictionary) -> bool: return r["floor"] == f)
		while not group.is_empty():
			var bi := 0; var bd := 1e9
			for i in group.size():
				var d := Vector2((group[i]["center"] as Vector3).x - pos.x, (group[i]["center"] as Vector3).z - pos.z).length()
				if d < bd: bd = d; bi = i
			var r: Dictionary = group.pop_at(bi)
			r["idx"] = ordered.size(); ordered.append(r); pos = r["center"]
	for r in ordered:                                           # a spot on the navmesh to walk to, and which containers sit in the room
		var snap: Vector3 = level.nav.snap(r["center"]) if level.nav.ready_to_use else r["center"]
		r["entry"] = snap
	for c: Dictionary in level.containers.list:
		if c["building"] != building or (c.get("disabled", false) as bool): continue
		var best := -1; var bd2 := 1e9
		for r in ordered:
			var d2 := (r["center"] as Vector3).distance_to(c["pos"] as Vector3) - (r["radius"] as float)
			if d2 < bd2 and absf((r["center"] as Vector3).y - (c["pos"] as Vector3).y) < 2.0: bd2 = d2; best = r["idx"] as int
		if best >= 0: (ordered[best]["containers"] as Array[int]).append(c["id"] as int)
	_rooms[building] = ordered
	return ordered

# Entry spots: where a path from the street first reaches the building's footprint. Needs the navmesh.
func entries(building: String) -> Array[Vector3]:
	if _entries.has(building): return _entries[building]
	var out: Array[Vector3] = []
	var b: Dictionary = {}
	for x: Dictionary in level.interiors.buildings:
		if x["name"] == building: b = x; break
	if b.is_empty() or not level.nav.ready_to_use: return out
	var c: Vector3 = b["center"]; var r: float = b["radius"]
	var rng := RandomNumberGenerator.new(); rng.seed = hash(building)
	var start := Vector3.INF
	for k in 200:
		var a := rng.randf() * TAU; var rr := rng.randf_range(r + 2.0, r + 30.0)
		var sp: Variant = level.open_spot(c.x + cos(a) * rr, c.z + sin(a) * rr, 0.6)
		if sp == null: continue
		var on: Vector3 = level.nav.snap(sp as Vector3)
		if Vector2(on.x - (sp as Vector3).x, on.z - (sp as Vector3).z).length() < 0.8: start = on; break
	if start == Vector3.INF: return out
	var tgt: Vector3 = level.nav.snap(c)
	var path: PackedVector3Array = level.path(start, tgt, 1)
	for p in path:                                   # the first path point inside the footprint is the doorway
		if Vector2(p.x - c.x, p.z - c.z).length() < r - 1.0:
			out.append(p); break
	_entries[building] = out
	return out

func set_cleared(building: String, idx: int, v: bool) -> void:
	var l := rooms(building)
	if idx >= 0 and idx < l.size(): l[idx]["cleared"] = v

func is_cleared(building: String, idx: int) -> bool:
	var l := rooms(building)
	return idx >= 0 and idx < l.size() and (l[idx]["cleared"] as bool)

func next_room(building: String) -> Dictionary:
	for r in rooms(building):
		if not (r["cleared"] as bool): return r
	return {}
