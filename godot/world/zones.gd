extends RefCounted
# World as data (docs/world-sim.md): a zone table the far simulation can run on paper, and street lanes for the crowd.
# Zones: 64 m cells over the city, each with its buildings, container ids, street nodes and an editable `density`
# (zombie weight, 1 = normal) and `turf` (faction id, -1 none). Container records get `zone` and `slot`.
# Streets: the road tiles (5 m grid) are thinned to a centre line (local maxima of the distance to the verge);
# nodes carry their junction flag and neighbours, so a crowd can flow along `street_links` without any navmesh query.
const ZONE := 64.0
const MIN := Vector2(-320.0, -320.0)           # south-west corner of the zone grid
const N := 10                                  # 10 x 10 zones (640 m)
const TILE := 5.0                              # road tile spacing

var zones: Array[Dictionary] = []
var street_nodes: Array[Dictionary] = []       # {id, pos, zone, junction, links: Array[int]}
var _street_at := {}                           # Vector2i cell -> node id

func zone_of(p: Vector3) -> int:
	var ix := clampi(floori((p.x - MIN.x) / ZONE), 0, N - 1); var iz := clampi(floori((p.z - MIN.y) / ZONE), 0, N - 1)
	return iz * N + ix

func zone(id: int) -> Dictionary: return zones[id]

# Safe start area: no hordes right where the player starts. `density_at(p)` is the zone's density (the editable field) scaled by distance from the
# start: 0 inside SAFE_R, rising linearly to full over RAMP metres. Zombie spawn rules should multiply their spawn weight by it (and may skip
# any spot where it is 0). `safe_center` is set by the level (player_start); tune SAFE_R / RAMP here.
const SAFE_R := 60.0
const RAMP := 60.0
var safe_center := Vector3.ZERO
func density_at(p: Vector3) -> float:
	var z := zones[zone_of(p)] if not zones.is_empty() else {}
	var base := float(z.get("density", 1.0))
	var d := Vector2(p.x - safe_center.x, p.z - safe_center.z).length()
	return base * clampf((d - SAFE_R) / RAMP, 0.0, 1.0)

func neighbours(id: int) -> Array[int]:
	var out: Array[int] = []
	var ix := id % N; var iz := id / N
	for dz in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if (dx != 0 or dz != 0) and ix + dx >= 0 and ix + dx < N and iz + dz >= 0 and iz + dz < N: out.append((iz + dz) * N + ix + dx)
	return out

func nearest_street_node(p: Vector3, max_d: float = 40.0) -> int:
	var best := -1; var bd := max_d
	var z := zone_of(p)
	for zid in [z] + neighbours(z):
		for sid: int in zones[zid]["streets"]:
			var d := Vector2((street_nodes[sid]["pos"] as Vector3).x - p.x, (street_nodes[sid]["pos"] as Vector3).z - p.z).length()
			if d < bd: bd = d; best = sid
	return best

func build(city: Node, interiors: Node, containers: Node) -> void:
	for iz in N:
		for ix in N:
			zones.append({"id": iz * N + ix, "ix": ix, "iz": iz, "center": Vector3(MIN.x + (ix + 0.5) * ZONE, 0.0, MIN.y + (iz + 0.5) * ZONE),
				"buildings": [] as Array[String], "containers": [] as Array[int], "streets": [] as Array[int], "density": 1.0, "turf": -1})
	if interiors != null:
		for b: Dictionary in interiors.buildings: (zones[zone_of(b["center"] as Vector3)]["buildings"] as Array[String]).append(b["name"] as String)
	if containers != null:
		var slots := {}
		for c: Dictionary in containers.list:
			var zid := zone_of(c["pos"] as Vector3)
			c["zone"] = zid
			var key := String(c["building"]) if c["building"] != "" else "z%d" % zid
			c["slot"] = int(slots.get(key, 0)); slots[key] = (c["slot"] as int) + 1
			(zones[zid]["containers"] as Array[int]).append(c["id"] as int)
	_build_streets(city)

func _build_streets(city: Node) -> void:
	var cells := {}
	for n in city.get_node("Ground").get_children():
		var nm := String(n.name)
		if not nm.begins_with("SM_Env_Road") or not (n is Node3D): continue
		var p := (n as Node3D).global_position
		if p.y > 2.0: continue
		cells[Vector2i(roundi(p.x / TILE), roundi(p.z / TILE))] = p.y
	if cells.is_empty(): return
	var dist := {}                                      # chamfer distance (in tiles) to the nearest non-road cell
	for c: Vector2i in cells:
		var d := 0
		while d < 6:
			var ring := false
			for dx in range(-d - 1, d + 2):
				for dz in range(-d - 1, d + 2):
					if maxi(absi(dx), absi(dz)) == d + 1 and not cells.has(c + Vector2i(dx, dz)): ring = true; break
				if ring: break
			if ring: break
			d += 1
		dist[c] = d
	for c: Vector2i in cells:                           # centre line: no neighbour is further from the verge, and not the verge itself
		var dc := dist[c] as int
		var best := true
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				if (dx != 0 or dz != 0) and dist.get(c + Vector2i(dx, dz), 0) > dc: best = false
		if not best: continue
		var pos := Vector3(c.x * TILE, cells[c] as float, c.y * TILE)
		var id := street_nodes.size()
		street_nodes.append({"id": id, "pos": pos, "zone": zone_of(pos), "junction": false, "links": [] as Array[int]})
		_street_at[c] = id
		(zones[zone_of(pos)]["streets"] as Array[int]).append(id)
	for c: Vector2i in _street_at:
		var id := _street_at[c] as int
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				var o := c + Vector2i(dx, dz)
				if (dx != 0 or dz != 0) and _street_at.has(o): (street_nodes[id]["links"] as Array[int]).append(_street_at[o] as int)
	for s in street_nodes:       # a junction: road continues in three or four of the four compass directions
		var card := 0
		var sc := Vector2i(roundi((s["pos"] as Vector3).x / TILE), roundi((s["pos"] as Vector3).z / TILE))
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if _street_at.has(sc + d): card += 1
		s["junction"] = card >= 3
