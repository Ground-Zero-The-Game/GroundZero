extends Node
# Street navigation for zombies. Bakes one navigation mesh from the city's static colliders (street
# level only: roofs are cut off by the bake box, so zombies never plan across a roof) and answers
# path queries. Until the bake finishes, path() just returns the straight line, so callers need no
# special case. Shared numbers (agent size, bake box) are the constants below.
const CELL := 0.25                # fine enough that a 1 m doorway stays open after the agent radius is taken off
const CELL_H := 0.2                # vertical cell: a 0.4 m climb is exactly 2 cells (0.25 would round it down to one)
const AGENT_RADIUS := 0.25        # a person is 0.35: corners are cut by 10 cm, doorways stay passable
const AGENT_HEIGHT := 1.75
const MAX_CLIMB := 0.4            # exactly what actors step up (core/actor.gd STEP_HEIGHT): the mesh must not promise a ledge they cannot climb
const MAX_SLOPE := 45.0
const BOX0 := AABB(Vector3(-330, -1.5, -330), Vector3(660, 46.0, 660))   # the city including upper floors and roofs (was 3.5 m: street level only)

signal baked

var ready_to_use: bool = false
var bake_ms: int = 0
var polygons: int = 0
var _t0: int = 0
var _nm: NavigationMesh
var _region: NavigationRegion3D

func _ready() -> void: set_process(false)

var _root: Node
var _extra: Array[Node] = []
var _dirty := false
var box := BOX0                       # the area the main navmesh covers: the city, grown by grow() as terrain cells are placed outside it (regions bake their own)

func start(root: Node, extra: Array[Node] = []) -> void:
	_root = root; _extra = extra
	_nm = NavigationMesh.new()
	_nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	_nm.geometry_collision_mask = 1
	_nm.cell_size = CELL; _nm.cell_height = CELL_H
	_nm.agent_radius = AGENT_RADIUS; _nm.agent_height = AGENT_HEIGHT
	_nm.agent_max_climb = MAX_CLIMB; _nm.agent_max_slope = MAX_SLOPE
	_nm.filter_baking_aabb = box
	var map := (root as Node3D).get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(map, CELL); NavigationServer3D.map_set_cell_height(map, CELL_H)
	_t0 = Time.get_ticks_msec()
	var src := NavigationMeshSourceGeometryData3D.new()
	# Bake the city and the clutter but not the interiors: both go in a group, and the parent is parsed once
	# (a second parse call would replace the first one's geometry).
	_nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	_nm.geometry_source_group_name = &"gz_nav"
	root.add_to_group(&"gz_nav")
	for e in extra: e.add_to_group(&"gz_nav")
	NavigationServer3D.parse_source_geometry_data(_nm, src, root.get_parent() if not extra.is_empty() else root)      # must run on the main thread
	NavigationServer3D.bake_from_source_geometry_data_async(_nm, src, _done)

func _done() -> void:
	_region = NavigationRegion3D.new(); _region.navigation_mesh = _nm; add_child(_region)
	polygons = _nm.get_polygon_count(); bake_ms = Time.get_ticks_msec() - _t0
	set_process(polygons > 0)

# The map links the new region in the background; queries return nothing until that has finished.
# An empty map answers "closest point" with the origin, so ask about a street spot 12 m from the start.
func _process(_dt: float) -> void:
	if NavigationServer3D.map_get_closest_point(_region.get_navigation_map(), Vector3(0, 0, 12)).z < 6.0: return
	ready_to_use = true; set_process(false)
	if _early: _early = false; mark_dirty()
	print("GZ nav: ", polygons, " polygons, baked in ", bake_ms, " ms, ready after ", Time.get_ticks_msec() - _t0, " ms")
	baked.emit()

# A collider was removed or added (a door broken): bake again soon, once for any number of changes in a row.
var _early := false
func mark_dirty() -> void:
	if not ready_to_use: _early = true; return          # geometry that arrived while the first bake ran: bake again as soon as it is ready
	if _dirty: return
	_dirty = true
	get_tree().create_timer(2.0).timeout.connect(_rebake)

var rebaking := false                  # true from the debounce firing until the new mesh is in place (tests wait for it)
func settled() -> bool: return not _dirty and not rebaking

# World bounds are data, not the city size: placing editable land beyond the baked box widens it (applied at the next, debounced, rebake).
func grow(r: Rect2) -> void:
	var b := box.merge(AABB(Vector3(r.position.x, -1.5, r.position.y), Vector3(r.size.x, 46.0, r.size.y)))
	if b != box: box = b; mark_dirty()

func _rebake() -> void:
	_dirty = false; rebaking = true
	var nm := _nm.duplicate() as NavigationMesh
	nm.filter_baking_aabb = box
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, _root.get_parent() if not _extra.is_empty() else _root)
	NavigationServer3D.bake_from_source_geometry_data_async(nm, src, func() -> void:
		_nm = nm; _region.navigation_mesh = nm; polygons = nm.get_polygon_count(); rebaking = false)

# Vault/climb links across low barriers (world/nav_links.gd): [{a, b, cls}], filled a moment after the mesh is ready.
var links: Array[Dictionary] = []

# The link class ("vault" / "climb") if `p` is within `r` metres of a link end, else "": lets a unit that reaches
# a path point know it has to hop (RTS) instead of walking.
func link_at(p: Vector3, r: float = 0.9) -> Dictionary:
	for l in links:
		if (l["a"] as Vector3).distance_to(p) < r: return {"cls": l["cls"], "from": l["a"], "to": l["b"]}
		if (l["b"] as Vector3).distance_to(p) < r: return {"cls": l["cls"], "from": l["b"], "to": l["a"]}
	return {}

# Points to walk from `from` to `to` (first point is near `from`). Straight line when there is no mesh.
func path(from: Vector3, to: Vector3, mask: int = 3) -> PackedVector3Array:     # mask: 1 walk, 2 vault links, 4 climb links
	if not ready_to_use: return PackedVector3Array([from, to])
	var map := _region.get_navigation_map()
	var p := NavigationServer3D.map_get_path(map, from, to, true, mask)
	return p if p.size() > 0 else PackedVector3Array([from, to])

# Crowd rules (a horde asking every 0.4 s was the periodic multi-second stall): a clear straight line needs no path, and the
# paths computed in one physics frame share a time budget; over it, a caller just walks straight for another 0.4 s.
const BUDGET_US := 2000
const CLEAR_MAX := 45.0
var _spent_us := 0
var stat_queries := 0          # queries answered by a real path this second (for F3)
var stat_clear := 0            # answered by a clear straight line
var stat_skipped := 0          # answered straight because the frame budget was spent
var stat_ms := 0.0             # milliseconds spent on paths this second
var _stat_t := 0.0
var _acc_us := 0

func _physics_process(dt: float) -> void:
	_spent_us = 0
	_stat_t += dt
	if _stat_t >= 1.0:
		_stat_t = 0.0; stat_ms = _acc_us / 1000.0; _acc_us = 0
		stat_queries = _q; stat_clear = _c; stat_skipped = _sk; _q = 0; _c = 0; _sk = 0
var _q := 0
var _c := 0
var _sk := 0

func _line_clear(from: Vector3, to: Vector3) -> bool:
	if from.distance_to(to) > CLEAR_MAX: return false
	var w := (get_parent() as Node3D).get_world_3d()
	var a := from + Vector3(0, 0.9, 0); var b := to + Vector3(0, 0.9, 0)
	if not w.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty(): return false
	var lo := from + Vector3(0, 0.3, 0); var lo2 := to + Vector3(0, 0.3, 0)       # low things (curbs are stepped, barricades are not)
	return w.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(lo, lo2, 1)).is_empty()

# The next spot to head for on the way to `to`: the first path point further than `reach` away.
func next_point(from: Vector3, to: Vector3, reach: float = 0.6, force: bool = false) -> Vector3:     # force: always a real path (tests, tools)
	if not ready_to_use: return to
	if not force:
		if _line_clear(from, to): _c += 1; return to
		if _spent_us > BUDGET_US: _sk += 1; return to
	var t0 := Time.get_ticks_usec()
	var p := path(from, to)
	var dt_us := Time.get_ticks_usec() - t0
	_spent_us += dt_us; _acc_us += dt_us; _q += 1
	for i in range(1, p.size()):
		if Vector2(p[i].x - from.x, p[i].z - from.z).length() > reach: return p[i]
	return to

# The closest walkable point to `p` (null-safe: returns p itself with no mesh).
func snap(p: Vector3) -> Vector3:
	if not ready_to_use: return p
	return NavigationServer3D.map_get_closest_point(_region.get_navigation_map(), p)

# Is there a walkable route within `slack` metres of straight (used to reject spawns in sealed yards)?
func reachable(from: Vector3, to: Vector3, slack: float = 4.0) -> bool:
	if not ready_to_use: return true
	var p := path(from, to)
	return p.size() > 0 and p[p.size() - 1].distance_to(to) < slack
