extends Node

# World regions (M5): a whole pack map placed, moved and freed as ONE unit on the world grid. The editor's `world_region`
# objects (art "wr.<name>") become real scenes here: terrain, buildings, props, own navmesh, with a loading state.
#   var h := level.spawn_region("wr.city", Transform3D(Basis.IDENTITY, Vector3(384, 0, 0)))
#   level.region_state(h) -> "loading" | "ready" | "missing" | "failed" | "freed"      (signal `region_ready(h)` when it turns ready)
#   level.move_region(h, xform)   level.free_region(h)   level.region_node(h)  level.region_at(pos) -> handle or 0
# The scene loads on a background thread; building the nodes, batching and baking the region's navmesh then run one step per frame.
# The navmesh of each region is baked on its own footprint, so neighbours join along their shared edge (map edge_connection_margin 1 m).
# Zone/container data for pack-map regions is NOT built yet (only the start city has it): see docs/world-layout.md.

const KitRegion := preload("res://world/kit_region.gd")
const Nav := preload("res://world/nav.gd")
const Batch := preload("res://world/batch.gd")

signal region_ready(h: int)

# art key -> {scene (res path), size (x, z metres, the footprint centred on the origin)}. Packs not imported yet are simply absent: state "missing".
const SCENES := {
	"wr.city": {"scene": "res://Assets/Synty/PolygonApocalypse/Scenes/Demo_City.tscn", "size": [660.0, 660.0]},
	"wr.apocalypse": {"scene": "res://Assets/Synty/PolygonApocalypse/Scenes/Demo_City.tscn", "size": [660.0, 660.0]},
	"wr.prison": {"kit": "prison", "size": [256.0, 256.0]},          # generated from the Prison kit pieces (world/kit_region.gd)
	"wr.police": {"kit": "police", "size": [128.0, 128.0]},
	"wr.woodland": {"kit": "woodland", "size": [512.0, 512.0]},
	"wr.forest_256": {"kit": "forest", "size": [256.0, 256.0]},          # the same forest generator, another seed and size
	"wr.alpine_512": {"kit": "alpine", "size": [512.0, 512.0]},
	"wr.town": {"scene": "res://Assets/PolygonTown/Scenes/Demo.tscn", "size": [384.0, 384.0]},
}
const EDGE_MARGIN := 1.0
const BUDGET_US := 4000          # per frame for the slices of a region load (batching); instantiate and the nav parse are single steps

var _r: Dictionary = {}         # handle -> {art, holder, state, xform, scene, step, nav}
var _next := 1
var _level: Node

func setup(level: Node) -> void:
	_level = level
	process_mode = Node.PROCESS_MODE_ALWAYS          # the editor pauses the game tree: region loading must keep stepping or placed regions stay flat squares
	NavigationServer3D.map_set_edge_connection_margin((level as Node3D).get_world_3d().navigation_map, EDGE_MARGIN)
	set_process(false)

# opts: {"cut": [[x, z, w, d], ...]} (region-local metres, centre + size): backdrop mountain pieces of the pack map whose footprint overlaps a rect are removed
# (mesh and collider), so a map can lay flat ground where the pack has hills (the launch map's Town region).
func spawn_region(art: String, xform: Transform3D, opts: Dictionary = {}) -> int:
	var h := _next; _next += 1
	var holder := Node3D.new(); holder.name = "Region_%d_%s" % [h, art.trim_prefix("wr.")]
	_level.add_child(holder); holder.global_transform = xform
	var rec := {"art": art, "holder": holder, "state": "loading", "xform": xform, "scene": null, "step": 0, "nav": null, "cut": opts.get("cut", []), "clear": opts.get("clear", [])}
	_r[h] = rec
	var def: Dictionary = SCENES.get(art, {})
	_grow_world(art, xform)
	if def.has("kit"):
		if DirAccess.open((KitRegion.PACK.get(def["kit"], "") as String) + "FBX") == null: rec["state"] = "missing"; return h      # kit not sliced here (tools/slice_kit.sh)
		rec["kit"] = def["kit"]; rec["path"] = ""; rec["step"] = 1; set_process(true); return h
	if def.is_empty() or not ResourceLoader.exists(def["scene"] as String):
		rec["state"] = "missing"; return h                      # a blank/biome plate or a pack that is not imported: the editor keeps its footprint plate
	ResourceLoader.load_threaded_request(def["scene"] as String)
	rec["path"] = def["scene"]; set_process(true)
	return h

# opts "clear": [[x, z, w, d], ...] (region-local, centre + size): fence/post/gate pieces of the pack map inside a rect are removed (a map road that runs through the pack's own fence).
func _clear_props(rec: Dictionary, inst: Node) -> void:
	var inv := (rec["holder"] as Node3D).global_transform.affine_inverse(); var gone := 0
	for n: Node in inst.find_children("*", "MeshInstance3D", true, false):
		var nm := String(n.name)
		if not (nm.contains("Fence") or nm.contains("Gate")): continue
		var c: Vector3 = inv * (n as Node3D).global_position
		for r: Variant in rec["clear"] as Array:
			var a := r as Array
			if absf(c.x - float(a[0])) <= float(a[2]) * 0.5 and absf(c.z - float(a[1])) <= float(a[3]) * 0.5: n.queue_free(); gone += 1; break
	if gone > 0: print("GZ region clear: ", gone, " fence pieces removed from ", rec["art"])

func _cut_mountains(rec: Dictionary, inst: Node) -> void:
	var holder := rec["holder"] as Node3D; var inv := holder.global_transform.affine_inverse(); var gone := 0
	for n: Node in inst.find_children("*Mountains*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null: continue
		var b := mi.global_transform * mi.get_aabb(); var lo: Vector3 = inv * b.position; var hi: Vector3 = inv * b.end      # the region is only moved/yawed in steps of 90 deg: min/max below
		var fx0 := minf(lo.x, hi.x); var fx1 := maxf(lo.x, hi.x); var fz0 := minf(lo.z, hi.z); var fz1 := maxf(lo.z, hi.z)
		for r: Variant in rec["cut"] as Array:
			var a := r as Array
			if fx1 > float(a[0]) - float(a[2]) * 0.5 and fx0 < float(a[0]) + float(a[2]) * 0.5 and fz1 > float(a[1]) - float(a[3]) * 0.5 and fz0 < float(a[1]) + float(a[3]) * 0.5: mi.queue_free(); gone += 1; break
	if gone > 0: print("GZ region cut: ", gone, " mountain pieces removed from ", rec["art"])

# Zone cells for the far simulation (docs/world-sim.md): one per 64 m of the footprint, in world space, so the region joins the zone table the moment it is ready.
# {id, region, center (world), size, difficulty (0 = inherit the region's), kind "region"}. Containers/interiors exist only for the start city so far.
func zones_of(h: int) -> Array:
	var rec: Dictionary = _r.get(h, {})
	if rec.is_empty() or rec["state"] != "ready": return []
	var sz: Array = (SCENES.get(rec["art"], {}) as Dictionary).get("size", [0.0, 0.0])
	var out: Array = []; var n := 64.0
	var nx := int(ceil(float(sz[0]) / n)); var nz := int(ceil(float(sz[1]) / n))
	for ix in nx:
		for iz in nz:
			var local := Vector3(-float(sz[0]) * 0.5 + (ix + 0.5) * n, 0.0, -float(sz[1]) * 0.5 + (iz + 0.5) * n)
			out.append({"id": "r%d_%d_%d" % [h, ix, iz], "region": h, "center": (rec["xform"] as Transform3D) * local, "size": n, "difficulty": 0, "kind": "region"})
	return out

# World bounds follow the placed regions (no city-sized limit): the safety floor and the nav box grow to cover the footprint.
func _grow_world(art: String, xform: Transform3D) -> void:
	var sz: Array = (SCENES.get(art, {}) as Dictionary).get("size", [256.0, 256.0])
	var lo := Vector2(1.0e9, 1.0e9); var hi := Vector2(-1.0e9, -1.0e9)
	for c in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1)]:
		var p := xform * Vector3(c.x * float(sz[0]) * 0.5, 0.0, c.z * float(sz[1]) * 0.5)
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z)); hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
	if _level.has_method("grow_bounds"): _level.call("grow_bounds", Rect2(lo, hi - lo))

func region_state(h: int) -> String: return (_r.get(h, {}) as Dictionary).get("state", "freed")
func region_node(h: int) -> Node3D: return (_r.get(h, {}) as Dictionary).get("holder")
func handles() -> Array: return _r.keys()

func move_region(h: int, xform: Transform3D) -> void:
	var rec: Dictionary = _r.get(h, {})
	if rec.is_empty(): return
	rec["xform"] = xform; (rec["holder"] as Node3D).global_transform = xform
	_grow_world(rec["art"] as String, xform)        # its NavigationRegion3D is a child, so the navmesh moves with it

func free_region(h: int) -> void:
	var rec: Dictionary = _r.get(h, {})
	if rec.is_empty(): return
	(rec["holder"] as Node).queue_free(); rec["state"] = "freed"; _r.erase(h)

# One line on where a still-loading region is (tests print it when a load times out): step 0 = file load, 15 = nodes added, 2 = batching, 3/4 = navmesh bake.
func debug_state(h: int) -> String:
	var rec: Dictionary = _r.get(h, {})
	if rec.is_empty(): return "no record"
	var nav: Variant = _level.get("nav")
	return "state %s step %s path-status %s nav-node %s main-nav rebaking %s settled %s" % [rec["state"], rec["step"], str(ResourceLoader.load_threaded_get_status(str(rec.get("path", "")))) if int(rec["step"]) == 0 else "-", str(rec["nav"] != null), str((nav as Object).get("rebaking")) if nav != null else "-", str((nav as Object).call("settled")) if nav != null else "-"]

# The region whose footprint (in its own turned frame) contains the world point, or 0.
func region_at(p: Vector3) -> int:
	for h: int in _r:
		var rec: Dictionary = _r[h]; var sz: Array = (SCENES.get(rec["art"], {}) as Dictionary).get("size", [0.0, 0.0])
		var q := (rec["xform"] as Transform3D).affine_inverse() * p
		if absf(q.x) <= float(sz[0]) * 0.5 and absf(q.z) <= float(sz[1]) * 0.5: return h
	return 0

func _process(_dt: float) -> void:
	var _t0 := Time.get_ticks_usec()
	var busy := false
	for h: int in _r.keys():
		var rec: Dictionary = _r[h]
		if rec["state"] != "loading": continue
		busy = true
		match int(rec["step"]):
			0:
				var st := ResourceLoader.load_threaded_get_status(rec["path"] as String)
				if st == ResourceLoader.THREAD_LOAD_LOADED: rec["scene"] = ResourceLoader.load_threaded_get(rec["path"] as String); rec["step"] = 1
				elif st != ResourceLoader.THREAD_LOAD_IN_PROGRESS: rec["state"] = "failed"
			1:                                                   # instantiate on a worker thread (nodes are not in the tree yet), then add them in one step
				if not rec.has("tid"):
					var ps := rec["scene"] as PackedScene
					var kit := rec.get("kit", "") as String
					var kseed := int((SCENES.get(rec["art"], {}) as Dictionary).get("seed", 0))
					var ksz := float(((SCENES.get(rec["art"], {}) as Dictionary).get("size", [256.0]) as Array)[0])
					rec["tid"] = WorkerThreadPool.add_task(func() -> void:
						var n: Node = KitRegion.build(kit, ksz, kseed) if kit != "" else ps.instantiate()
						for c in n.find_children("*", "", true, false):          # the demo's own camera, sky and sun (by type: their names differ per pack) would take over the game's
							if c is Camera3D or c is WorldEnvironment or c is DirectionalLight3D or c is AudioListener3D: c.get_parent().remove_child(c); c.free()
						rec["inst"] = n)
				elif WorkerThreadPool.is_task_completed(int(rec["tid"])):
					WorkerThreadPool.wait_for_task_completion(int(rec["tid"]))
					(rec["holder"] as Node3D).add_child(rec["inst"] as Node); rec["scene"] = null; rec["step"] = 15
			15:                                                  # one frame each: adding the nodes, then the collider clean-up walk
				var inst := rec["inst"] as Node
				if true:
					if _level.has_method("fix_mirrored"): _level.call("fix_mirrored", inst)
					if not (rec["cut"] as Array).is_empty(): _cut_mountains(rec, inst)
					if not (rec["clear"] as Array).is_empty(): _clear_props(rec, inst)
					rec["step"] = 2
			2:                                                   # batch the repeated meshes like the start city, in slices (BH10: no frame longer than ~BUDGET_MS)
				if not rec.has("job"): rec["job"] = Batch.begin(rec["inst"] as Node, rec["holder"] as Node3D)
				if Batch.step(rec["job"] as Dictionary, BUDGET_US): rec["batch"] = (rec["job"] as Dictionary)["result"]; rec["job"] = null; rec["step"] = 3
			3: _bake(h, rec); rec["step"] = 4
			4:
				if rec["nav"] != null and (rec["nav"] as NavigationRegion3D).navigation_mesh != null:
					rec["state"] = "ready"; region_ready.emit(h)
	if OS.has_environment("GZ_REGIONTIME") and (Time.get_ticks_usec() - _t0) > 20000: print("REGION step ", ((_r.values()[0] as Dictionary).get("step", -1) if not _r.is_empty() else -1), " ", (Time.get_ticks_usec() - _t0) / 1000.0, " ms")
	if not busy: set_process(false)

func _bake(h: int, rec: Dictionary) -> void:
	var sz: Array = (SCENES.get(rec["art"], {}) as Dictionary).get("size", [256.0, 256.0])
	var holder := rec["holder"] as Node3D
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	nm.cell_size = Nav.CELL; nm.cell_height = Nav.CELL_H
	nm.agent_radius = Nav.AGENT_RADIUS; nm.agent_height = Nav.AGENT_HEIGHT; nm.agent_max_climb = Nav.MAX_CLIMB; nm.agent_max_slope = Nav.MAX_SLOPE
	nm.filter_baking_aabb = AABB(Vector3(-float(sz[0]) * 0.5, -1.5, -float(sz[1]) * 0.5), Vector3(float(sz[0]), 46.0, float(sz[1])))     # in the region's own frame
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, holder)
	var reg := NavigationRegion3D.new(); reg.name = "Nav"; holder.add_child(reg); rec["nav"] = reg
	NavigationServer3D.bake_from_source_geometry_data_async(nm, src, func() -> void:
		if is_instance_valid(reg): reg.navigation_mesh = nm)
