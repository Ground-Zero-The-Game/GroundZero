extends Node3D
# The level: loads the city (or the flat test level), its environment, the fallback ground, and
# answers "where can things stand". Everything else asks this node; nobody else touches the city.
const Art := preload("res://core/art.gd")
const Nav := preload("res://world/nav.gd")
const Batch := preload("res://world/batch.gd")
const Interiors := preload("res://world/interiors.gd")
const Containers := preload("res://world/containers.gd")
const Zones := preload("res://world/zones.gd")
const Sweep := preload("res://world/sweep.gd")
const MapWorld := preload("res://world/map_world.gd")
const Regions := preload("res://world/regions.gd")
const Clutter := preload("res://world/clutter.gd")
const NavLinks := preload("res://world/nav_links.gd")
const Occluders := preload("res://world/occluders.gd")
const START_SPOT := Vector3(-2.48, 0.0, -1.21)      # where the old start (0, 0.2, 0) got pushed to by the damaged road piece it sat inside: the surface point next to it
const START := Vector3(0.0, 0.2, 0.0)      # where the player starts
const GROUND_LAYER := 17                   # layer 1 = world, 16 marks the fallback ground

var city: Node                             # the Synty city scene; null in the flat test level
var nav: Nav                               # street navigation: level.path(from, to)
var occluders: Array[Dictionary] = []      # box occluders inside large buildings (world/occluders.gd)
var clutter: Clutter                       # scattered war-torn props (A-C)
var regions: Regions                      # pack maps placed as regions (world/regions.gd)
var map_world: MapWorld                   # the map as live nodes: geography and hand-placed objects (world/map_world.gd); level.map_world.map is the MapData
var sweep: Sweep                           # room-by-room clearing data for the RTS (world/sweep.gd)
var zones: Zones                           # zone table + street lanes as data (world/zones.gd)
var containers: Containers                 # lootable furniture and bodies (I2)
var interiors: Interiors                   # furnished buildings and their room tags (I1)
var batch_stats: Dictionary = {}           # city meshes merged into MultiMeshes at load (world/batch.gd)
var mirrored_fixed: int = 0                # how many inside-out colliders were repaired at load

func _ready() -> void:
	if OS.has_environment("GZ_NOCITY"):
		_test_level(); mirrored_fixed = _fix_mirrored_colliders(self)
	else:
		city = Art.scene("city").instantiate(); add_child(city)
		var c := city.get_node_or_null("Main Camera")
		if c: c.queue_free()
		_tune_env((city.get_node("WorldEnvironment") as WorldEnvironment).environment)
		mirrored_fixed = _fix_mirrored_colliders(city)
		print("GZ level: ", mirrored_fixed, " mirrored mesh colliders made two-sided")
		print("GZ level: ", _clear_street_mannequins(city), " street mannequins removed")
		map_world = MapWorld.new(); map_world.name = "MapWorld"; add_child(map_world); map_world.setup(self, city)
		print("GZ level: ", map_world.bind_all(), " map objects bound (geography ", map_world.map.count(), " records)")
		if not OS.has_environment("GZ_NOINTERIORS"):
			interiors = Interiors.new(); interiors.name = "Interiors"; add_child(interiors)
			var t1 := Time.get_ticks_msec()
			print("GZ level: ", interiors.build(city, get_parent()), " buildings furnished, ", interiors.rooms.size(), " rooms, in ", Time.get_ticks_msec() - t1, " ms")
		if interiors != null:
			containers = Containers.new(); containers.name = "Containers"; add_child(containers)
			print("GZ level: ", containers.build(interiors, city, get_parent()), " lootable containers")
			sweep = Sweep.new(self)
			zones = Zones.new(); zones.build(city, interiors, containers); zones.safe_center = START
			print("GZ level: ", zones.zones.size(), " zones, ", zones.street_nodes.size(), " street nodes")
		if OS.has_environment("GZ_OCCLUDERS"):     # OFF by default: on a fast-moving camera (map editor, RTS flight) the box occluders made buildings flicker and cut black holes in ground chunks
			get_viewport().use_occlusion_culling = true
			occluders = Occluders.build(city, self)
			print("GZ level: ", occluders.size(), " building occluders")
		if not OS.has_environment("GZ_NOBATCH"):          # GZ_NOBATCH=1: draw the city unbatched, for comparing
			var t0 := Time.get_ticks_msec()
			var b := Batch.run(city, self); batch_stats = b
			print("GZ level: ", b.batched, " of ", b.before, " meshes batched into ", b.chunks, " multimeshes, ", b.merged, " singles merged into ", b.merged_meshes, " meshes, in ", Time.get_ticks_msec() - t0, " ms")
	_fallback_ground()
	nav = Nav.new(); add_child(nav)
	if city != null: _finish_city()        # the flat test level has no buildings to path around

# Needs the physics world to know the city's colliders (a frame or two after load), so the clutter is
# placed first and the navigation mesh baked after it, with the clutter in it.
func _finish_city() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var extra: Array[Node] = []
	if not OS.has_environment("GZ_NOCLUTTER"):
		clutter = Clutter.new(); clutter.name = "Clutter"; add_child(clutter)
		var t := Time.get_ticks_msec()
		var n := clutter.build(self)
		print("GZ level: ", n, " clutter props placed in ", Time.get_ticks_msec() - t, " ms")
		extra.append(clutter)
		await get_tree().physics_frame       # the new colliders must be in the physics world before the bake reads them
	if containers != null: print("GZ level: ", containers.prune_floating(), " containers have no floor and are disabled")
	if interiors != null: extra.append(interiors)          # furniture is solid: the mesh must route round crates and shelves, not through them
	nav.baked.connect(_make_links, CONNECT_ONE_SHOT)
	nav.start(city, extra)

# Vault/climb links across the city's and the clutter's low barriers (world/nav_links.gd), once the mesh is ready.
func _make_links() -> void:
	var t := Time.get_ticks_msec()
	var holder := Node3D.new(); holder.name = "NavLinks"; add_child(holder)
	var groups: Array[Node] = [city.get_node("Props")]
	if clutter != null and clutter.get_node_or_null("Props") != null: groups.append(clutter.get_node("Props"))
	nav.links = NavLinks.build(nav, holder, groups)
	var cls := {}
	for l in nav.links: cls[l["cls"]] = int(cls.get(l["cls"], 0)) + 1
	print("GZ level: ", nav.links.size(), " vault/climb links ", cls, " in ", Time.get_ticks_msec() - t, " ms")
	print("GZ level: ", _bridge_doorways(holder), " doorways bridged the navmesh closed up")

# Some 1.1 m doorways vanish in the bake (walls rounded up to whole cells, then shrunk by the agent radius), so a whole shop has no way in.
# Where the two sides of a door are not connected, add a walk link across it. Barricaded (locked) doors stay shut.
func _bridge_doorways(holder: Node3D) -> int:
	if containers == null: return 0
	var made := 0
	for d: Dictionary in containers.doors:
		if d["state"] == "locked" or not d.has("leaf_dir"): continue
		var n := (d["leaf_dir"] as Vector3).cross(Vector3.UP)
		var p := d["pos"] as Vector3
		var a: Vector3 = nav.snap(p + n * 0.8); var b: Vector3 = nav.snap(p - n * 0.8)
		if Vector2(a.x - p.x - n.x * 0.8, a.z - p.z - n.z * 0.8).length() > 0.6 or Vector2(b.x - p.x + n.x * 0.8, b.z - p.z + n.z * 0.8).length() > 0.6 or absf(a.y - b.y) > 0.6: continue
		var path: PackedVector3Array = nav.path(a, b, 1)
		var walk := 0.0
		for i in range(1, path.size()): walk += path[i].distance_to(path[i - 1])
		if path.size() > 1 and path[path.size() - 1].distance_to(b) < 0.4 and walk < 8.0: continue     # already connected
		var link := NavigationLink3D.new()
		link.bidirectional = true; link.navigation_layers = 1; link.start_position = a; link.end_position = b
		holder.add_child(link); made += 1
	return made

# --- fog distance ----------------------------------------------------------------------------------
# Atmosphere publishes where fog is fully opaque (main.get_meta("fog_end"), metres; it follows the quality preset and a
# slider). Nothing past it can be seen, so nothing past it is drawn: every city mesh and batch chunk gets that as its
# visibility range (plus a margin; chunks are measured to their centre, so they get half a chunk more). Land and
# mountains are exempt. Re-applied whenever the fog distance moves.
const FOG_MARGIN := 40.0
const CHUNK_PAD := 70.0
var _fog_nodes: Array = []                 # [GeometryInstance3D, base range (0 = none), pad]
var _fog_applied := -1.0
var _fog_t := 0.0
const CLUTTER_SCALE := [0.5, 0.75, 1.0]     # small-prop ranges per quality (Low, Medium, High): clutter vanishes sooner on weak PCs
var _q_scale := 1.0

func _collect_fog_nodes() -> void:
	_fog_nodes.clear()
	var roots: Array[Node] = [city]
	if clutter != null: roots.append(clutter)
	for r in roots:
		for g in r.find_children("*", "GeometryInstance3D", true, false):
			var gi := g as GeometryInstance3D
			if gi is MeshInstance3D and not gi.visible: continue          # batched originals
			if gi.has_meta("keep_far") or Batch._keep_far(gi): continue
			_fog_nodes.append([gi, gi.visibility_range_end, CHUNK_PAD if gi is MultiMeshInstance3D else 0.0])
	for c in get_children():
		if (c is MultiMeshInstance3D or (c is MeshInstance3D and c.get_parent() == self)) and not c.has_meta("keep_far") and c is GeometryInstance3D:
			_fog_nodes.append([c, (c as GeometryInstance3D).visibility_range_end, CHUNK_PAD])

func _apply_fog(end: float) -> void:
	_fog_applied = end
	for row: Array in _fog_nodes:
		var gi := row[0] as GeometryInstance3D
		if not is_instance_valid(gi): continue
		var lim := end + FOG_MARGIN + (row[2] as float)
		var base := (row[1] as float) * _q_scale
		gi.visibility_range_end = minf(base, lim) if base > 0.0 else lim
		gi.visibility_range_end_margin = 20.0          # hysteresis: a camera hovering at the limit must not flip it every frame

var _occ_t := 0.0
func _process(dt: float) -> void:
	if city == null: return
	_occ_t -= dt
	if _occ_t <= 0.0 and not occluders.is_empty():
		_occ_t = 0.2
		var pl := get_parent().get("player") as Node3D if get_parent() != null else null
		var rts_on := get_parent() != null and (get_parent().get("rts") as bool)
		if rts_on:                      # the RTS view looks down into buildings whose roof is faded: a box occluder inside would hide what is there
			for o in occluders: (o["node"] as OccluderInstance3D).visible = false
		elif pl != null:
			var p := pl.global_position
			for o in occluders:       # the player's own building (and the roof it stands on) must not occlude from inside
				var bx := (o["box"] as AABB).grow(1.5)
				(o["node"] as OccluderInstance3D).visible = not bx.has_point(p + Vector3(0, 1.0, 0))
	_fog_t -= dt
	if _fog_t > 0.0: return
	_fog_t = 1.0
	var main := get_parent()
	var end := (main.get_meta("fog_end") as float) if main != null and main.has_meta("fog_end") else 300.0
	if _fog_nodes.is_empty() and batch_stats.size() > 0: _collect_fog_nodes()
	var pm := main.get("pause_menu") as Node if main != null else null
	var q := clampi(pm.get("quality") as int, 0, 2) if pm != null and pm.get("quality") != null else 2
	var sc := CLUTTER_SCALE[q] as float
	if absf(end - _fog_applied) > 8.0 or not is_equal_approx(sc, _q_scale):
		_q_scale = sc; _apply_fog(end)

# Milliseconds the world's own work took recently, for the F3 breakdown (main.level.perf()).
func perf() -> Dictionary:
	return {"nav_ms": nav.stat_ms if nav != null else 0.0, "nav_paths": nav.stat_queries if nav != null else 0, "nav_clear": nav.stat_clear if nav != null else 0,
		"nav_skipped": nav.stat_skipped if nav != null else 0, "fog_nodes": _fog_nodes.size(), "fog_end": _fog_applied}

# Points to walk from one spot to another around buildings and cars; the straight line until the
# navigation mesh is baked (a second or so after load) and in the flat test level.
func path(from: Vector3, to: Vector3, mask: int = 3) -> PackedVector3Array: return nav.path(from, to, mask)
func next_point(from: Vector3, to: Vector3, reach: float = 0.6, force: bool = false) -> Vector3: return nav.next_point(from, to, reach, force)

# Stand on whatever surface is at the start point: the damaged road piece there rises to ~1.3 m, and a player placed at y 0.2 starts INSIDE it
# and is shoved out in a random direction, sometimes through the one-sided mesh collider (the intermittent "player falls out of the world" smoke failure).
# Zombie spawn weight at a point (0 in the safe start area, the zone's density further out); 1.0 in the flat test level.
func spawn_density(p: Vector3) -> float: return zones.density_at(p) if zones != null else 1.0

func player_start() -> Vector3:
	if map_world != null:                                       # a spawn marker from the map editor wins
		var ms: Variant = map_world.player_spawn()
		if ms != null: return (ms as Vector3) + Vector3(0, 0.3, 0)
	if not is_inside_tree() or city == null: return START      # the flat test level has no road piece to start inside
	var r := _space().intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(START_SPOT.x, 8.0, START_SPOT.z), Vector3(START_SPOT.x, -3.0, START_SPOT.z), 1))
	return Vector3(START_SPOT.x, (r.position as Vector3).y + 0.05, START_SPOT.z) if not r.is_empty() else START

# --- building the level --------------------------------------------------------
# The safety floor under the world (nothing can fall out of it). It follows the world bounds instead of the city size: it starts at 1500 m and grows
# (grow_bounds) to cover every placed region and terrain cell plus a margin, so stitched maps have no edge to fall off.
var bounds := Rect2(-750, -750, 1500, 1500)
var _ground_cs: CollisionShape3D
# The demo scene dumps shop mannequins in the street; next to the zombies they read as unclothed people. The ones standing inside a
# building (shop windows) stay. Run before anything collects meshes or colliders.
func _clear_street_mannequins(c: Node) -> int:
	var props := c.get_node_or_null("Props")
	if props == null: return 0
	var houses: Array[AABB] = []
	for n: Node in c.find_children("SM_Bld_*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null: continue
		var bb := mi.global_transform * mi.mesh.get_aabb()
		if bb.size.x >= 8.0 and bb.size.z >= 8.0 and bb.size.y >= 4.5: houses.append(bb)
	var gone := 0
	for n: Node in props.get_children():
		if not String(n.name).begins_with("SM_Prop_Mannequin") or not (n is Node3D): continue
		var p := (n as Node3D).global_position
		if houses.any(func(b: AABB) -> bool: return p.x > b.position.x and p.x < b.end.x and p.z > b.position.z and p.z < b.end.z): continue
		n.free(); gone += 1
	return gone

func _fallback_ground() -> void:
	var g := StaticBody3D.new(); g.collision_layer = GROUND_LAYER
	_ground_cs = CollisionShape3D.new(); _ground_cs.shape = BoxShape3D.new()
	g.add_child(_ground_cs); add_child(g); _fit_ground()

func _fit_ground() -> void:
	(_ground_cs.shape as BoxShape3D).size = Vector3(bounds.size.x, 1.0, bounds.size.y)
	_ground_cs.position = Vector3(bounds.position.x + bounds.size.x * 0.5, -0.5, bounds.position.y + bounds.size.y * 0.5)

# Set the world extent from the map's world_bounds record (map_world._apply_bounds): the floor covers it with the usual 200 m margin and the main navmesh grows to it
# when the land is bigger than the city (never shrinks below the city, so the start area keeps its bake).
func set_world_bounds(r: Rect2) -> void:
	bounds = Rect2(-750, -750, 1500, 1500).merge(r.grow(200.0))
	if _ground_cs != null: _fit_ground()
	if nav != null and r.size.x < 5000.0 and r.size.y < 5000.0: nav.grow(r)

# Widen the world bounds (and the main navmesh box) to include a world-space rectangle, with a 200 m margin.
func grow_bounds(r: Rect2) -> void:
	var b := bounds.merge(r.grow(200.0))
	if b != bounds:
		bounds = b
		if _ground_cs != null: _fit_ground()
	if nav != null: nav.grow(r)

func _test_level() -> void:   # flat lit ground, for fast tests without the city
	var l := DirectionalLight3D.new(); l.rotation = Vector3(-0.8, 0.6, 0); l.shadow_enabled = true; add_child(l)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.55, 0.6, 0.7); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color.WHITE; e.ambient_light_energy = 0.6; we.environment = e; add_child(we)
	var m := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(200, 200); m.mesh = pm; add_child(m)
	var curb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(40, 0.15, 6)
	cs.shape = bx; curb.add_child(cs); var cm := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = bx.size; cm.mesh = bm; curb.add_child(cm)
	var ramp := StaticBody3D.new(); var rcs := CollisionShape3D.new(); var rbx := BoxShape3D.new(); rbx.size = Vector3(8, 0.4, 14)
	rcs.shape = rbx; ramp.add_child(rcs); var rm := MeshInstance3D.new(); var rbm := BoxMesh.new(); rbm.size = rbx.size; rm.mesh = rbm; ramp.add_child(rm)
	add_child(ramp); ramp.position = Vector3(40, 1.9, -9.0); ramp.rotation.x = deg_to_rad(18.0)      # an 18 degree ramp at x=40, for the ramp test
	# a 32 cm doorstep at x=-40, placed mirrored like some city buildings: tests the step-up and the collider fix
	var step := StaticBody3D.new(); var sm := BoxMesh.new(); sm.size = Vector3(6, 0.32, 6)
	var scs := CollisionShape3D.new(); scs.shape = sm.create_trimesh_shape(); step.add_child(scs)
	var smi := MeshInstance3D.new(); smi.mesh = sm; step.add_child(smi)
	add_child(step); step.position = Vector3(-40, 0.16, -6.0); step.scale = Vector3(-1, -1, -1)
	add_child(curb); curb.position = Vector3(0, 0.075, -6.0)      # a 15 cm curb 3 m ahead of the start, for the step-up test

func _tune_env(e: Environment) -> void:   # the look the user likes: do not change
	e.fog_enabled = true
	e.fog_light_color = Color(1.0, 0.72, 0.45)
	e.fog_density = 0.002
	e.volumetric_fog_enabled = true
	e.volumetric_fog_density = 0.006
	e.volumetric_fog_albedo = Color(1.0, 0.78, 0.55)
	e.glow_enabled = true
	e.glow_intensity = 0.3

# --- collision fixes (never edit the Synty files; patch the loaded scene here) -------
# Some city pieces are placed mirrored (negative scale). That turns their mesh colliders inside out:
# you fall through their floors, cannot step through their doorways, and rays and bullets pass
# through their walls. Making those shapes two-sided fixes all three. Returns how many were fixed.
func _fix_mirrored_colliders(n: Node) -> int:
	var fixed := 0
	if n is CollisionShape3D and (n as CollisionShape3D).shape is ConcavePolygonShape3D \
			and (n as CollisionShape3D).global_transform.basis.determinant() < 0.0:
		var sh := (n as CollisionShape3D).shape as ConcavePolygonShape3D
		if not sh.backface_collision:
			(n as CollisionShape3D).shape = sh.duplicate()      # the shape is shared with unmirrored copies: leave those alone
			((n as CollisionShape3D).shape as ConcavePolygonShape3D).backface_collision = true
			fixed += 1
	for c in n.get_children(): fixed += _fix_mirrored_colliders(c)
	return fixed

# --- open ground ------------------------------------------------------------------
func _space() -> PhysicsDirectSpaceState3D: return get_world_3d().direct_space_state

# The street-level ground under (x, z), or null if the top surface there is a roof, a prop or a slope.
# --- regions (world/regions.gd): the editor's world_region objects as real, movable scenes ---
func fix_mirrored(n: Node) -> int: return _fix_mirrored_colliders(n)
func _regions() -> Regions:
	if regions == null: regions = Regions.new(); regions.name = "Regions"; add_child(regions); regions.setup(self)
	return regions
func spawn_region(art: String, xform: Transform3D, opts: Dictionary = {}) -> int: return _regions().spawn_region(art, xform, opts)
func world_rect() -> Rect2: return bounds
func move_region(h: int, xform: Transform3D) -> void: _regions().move_region(h, xform)
func free_region(h: int) -> void: _regions().free_region(h)
func region_state(h: int) -> String: return _regions().region_state(h)
func region_zones(h: int) -> Array: return _regions().zones_of(h)
func region_debug(h: int) -> String: return _regions().debug_state(h)
func region_node(h: int) -> Node3D: return _regions().region_node(h)
func region_at(p: Vector3) -> int: return _regions().region_at(p)

# Is (x,z) dry land of the Synty city? The invisible safety floor lies at y=0 under the whole world, so physics cannot tell street from sea.
# Land is whatever the city's ground and terrain meshes cover above water level (sea is at y=-2.2). Outside the city's footprint the answer is
# true (regions and terrain cells bring their own ground). Lazy: a 16 m grid index of the ground meshes, triangle tests only on a cell's meshes.
const LAND_CELL := 16.0
const LAND_MIN_Y := -1.0
var _land_idx := {}                 # Vector2i -> Array of [MeshInstance3D, TriangleMesh, Transform3D inverse]
var _land_rect := Rect2()
var _land_built := false
func _build_land() -> void:
	_land_built = true
	if city == null: return
	var tri := {}                   # mesh resource -> TriangleMesh
	var rect := Rect2(); var first := true
	for gname in ["Terrain", "Ground"]:
		var g := city.find_child(gname, true, false)
		if g == null: continue
		for c in g.get_children():
			var mi := c as MeshInstance3D
			if mi == null or mi.mesh == null: continue
			var nm := String(mi.name)
			if nm.contains("Mountains") or nm.contains("SemiCircle") or nm.contains("Bridge") or nm.contains("Motorway_Edge_Des"): continue
			var b := mi.global_transform * mi.get_aabb()
			if b.end.y < LAND_MIN_Y or b.size.x > 200.0: continue
			if not tri.has(mi.mesh): tri[mi.mesh] = mi.mesh.generate_triangle_mesh()
			var e := [mi, tri[mi.mesh], mi.global_transform.affine_inverse(), b]
			for cx in range(int(floor(b.position.x / LAND_CELL)), int(floor(b.end.x / LAND_CELL)) + 1):
				for cz in range(int(floor(b.position.z / LAND_CELL)), int(floor(b.end.z / LAND_CELL)) + 1):
					var k := Vector2i(cx, cz)
					if not _land_idx.has(k): _land_idx[k] = []
					(_land_idx[k] as Array).append(e)
			var r2 := Rect2(b.position.x, b.position.z, b.size.x, b.size.z)
			rect = r2 if first else rect.merge(r2); first = false
	_land_rect = rect.grow(60.0)
func is_land(x: float, z: float) -> bool:
	if not _land_built: _build_land()
	if _land_idx.is_empty() or not _land_rect.has_point(Vector2(x, z)): return true
	var cell: Array = _land_idx.get(Vector2i(int(floor(x / LAND_CELL)), int(floor(z / LAND_CELL))), [])
	for e: Array in cell:
		var b: AABB = e[3]
		if x < b.position.x or x > b.end.x or z < b.position.z or z > b.end.z: continue
		var inv: Transform3D = e[2]
		var h: Dictionary = (e[1] as TriangleMesh).intersect_ray(inv * Vector3(x, 60.0, z), inv.basis * Vector3(0, -1, 0))
		if not h.is_empty() and ((e[0] as MeshInstance3D).global_transform * (h["position"] as Vector3)).y > LAND_MIN_Y: return true
	return false

func ground_at(x: float, z: float) -> Variant:
	if not is_land(x, z): return null
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 60, z), Vector3(x, -5, z), 1)
	var r := _space().intersect_ray(q)
	if r.is_empty() or (r.normal as Vector3).y < 0.9 or (r.position as Vector3).y > 1.0: return null
	return r.position

# ground_at, but only if a sphere of radius `clear` standing there touches nothing.
func open_spot(x: float, z: float, clear: float) -> Variant:
	var g: Variant = ground_at(x, z)
	if g == null: return null
	var sh := SphereShape3D.new(); sh.radius = clear
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = sh; q.collision_mask = 1
	q.transform = Transform3D(Basis(), (g as Vector3) + Vector3(0, clear + 0.6, 0))
	if not _space().intersect_shape(q, 1).is_empty(): return null
	return g

# Up to n open street spots in a ring (rmin..rmax metres) around a position, for zombies and anything
# else that appears in the world. A spot is open ground at street level (never a roof, an interior
# above a roof, a slope or a canal bed), has `clear` metres of room (nothing inside a prop), is at
# least `gap` from the other spots, and, once the navigation mesh exists, is on it and reachable on
# foot from `around` (no sealed yards). May return fewer than n.
func spawn_spots(around: Vector3, n: int, rmin: float = 12.0, rmax: float = 35.0, clear: float = 1.0, gap: float = 2.0) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var tries := 0
	var checks := 0                      # path queries cost ~1 ms each: keep them bounded
	while out.size() < n and tries < 800:
		tries += 1
		var a := randf() * TAU; var r := sqrt(randf_range(rmin * rmin, rmax * rmax))      # even over the ring's area
		var s: Variant = open_spot(around.x + cos(a) * r, around.z + sin(a) * r, clear)
		if s == null or (s as Vector3).y < -0.5: continue
		var spot := s as Vector3
		var roof := PhysicsRayQueryParameters3D.create(spot + Vector3(0, 0.5, 0), spot + Vector3(0, 3.5, 0), 1)
		if not _space().intersect_ray(roof).is_empty(): continue          # under a roof, bridge or awning: not a street
		var close := false
		for o in out:
			if Vector2(o.x - spot.x, o.z - spot.z).length() < gap: close = true; break
		if close: continue
		if nav.ready_to_use:
			if checks >= 60: break
			checks += 1
			var on := nav.snap(spot)
			if Vector2(on.x - spot.x, on.z - spot.z).length() > 1.0 or not nav.reachable(around, spot): continue
		out.append(spot)
	return out
