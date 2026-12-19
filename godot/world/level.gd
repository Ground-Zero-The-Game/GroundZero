extends Node3D
# The level: loads the city (or the flat test level), its environment, the fallback ground, and
# answers "where can things stand". Everything else asks this node; nobody else touches the city.
const Art := preload("res://core/art.gd")
const Nav := preload("res://world/nav.gd")
const Batch := preload("res://world/batch.gd")
const Interiors := preload("res://world/interiors.gd")
const Containers := preload("res://world/containers.gd")
const Clutter := preload("res://world/clutter.gd")
const NavLinks := preload("res://world/nav_links.gd")
const START := Vector3(0.0, 0.2, 0.0)      # where the player starts
const GROUND_LAYER := 17                   # layer 1 = world, 16 marks the fallback ground

var city: Node                             # the Synty city scene; null in the flat test level
var nav: Nav                               # street navigation: level.path(from, to)
var clutter: Clutter                       # scattered war-torn props (A-C)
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
		if not OS.has_environment("GZ_NOINTERIORS"):
			interiors = Interiors.new(); interiors.name = "Interiors"; add_child(interiors)
			var t1 := Time.get_ticks_msec()
			print("GZ level: ", interiors.build(city, get_parent()), " buildings furnished, ", interiors.rooms.size(), " rooms, in ", Time.get_ticks_msec() - t1, " ms")
		if interiors != null:
			containers = Containers.new(); containers.name = "Containers"; add_child(containers)
			print("GZ level: ", containers.build(interiors, city, get_parent()), " lootable containers")
		if not OS.has_environment("GZ_NOBATCH"):          # GZ_NOBATCH=1: draw the city unbatched, for comparing
			var t0 := Time.get_ticks_msec()
			var b := Batch.run(city, self); batch_stats = b
			print("GZ level: ", b.batched, " of ", b.before, " meshes batched into ", b.chunks, " multimeshes in ", Time.get_ticks_msec() - t0, " ms")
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

# Points to walk from one spot to another around buildings and cars; the straight line until the
# navigation mesh is baked (a second or so after load) and in the flat test level.
func path(from: Vector3, to: Vector3, mask: int = 3) -> PackedVector3Array: return nav.path(from, to, mask)
func next_point(from: Vector3, to: Vector3, reach: float = 0.6) -> Vector3: return nav.next_point(from, to, reach)

func player_start() -> Vector3: return START

# --- building the level --------------------------------------------------------
func _fallback_ground() -> void:   # a huge floor at y=0, so nothing can fall out of the world
	var g := StaticBody3D.new(); g.collision_layer = GROUND_LAYER
	var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(1500, 1, 1500)
	cs.shape = bx; cs.position = Vector3(0, -0.5, 0); g.add_child(cs); add_child(g)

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
func ground_at(x: float, z: float) -> Variant:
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
