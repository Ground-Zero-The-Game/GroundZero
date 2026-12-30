extends Node
# Distance streaming of the map (M5, launch map): regions, terrain cells, roads and biome-patch scatter load when the focus (the active camera's x/z: player or RTS)
# comes within LOAD metres of their footprint and free again beyond UNLOAD (hysteresis), so the city start view only pays for what is near (perf budget).
# Loads are rationed per tick (one region, a few cells/chunks/roads) and regions already load in time-sliced steps. `set_streaming(false)` (the editor) loads everything.
const Roads := preload("res://editor/roads.gd")
const BiomeScatter := preload("res://world/biome_scatter.gd")
const TerrainCell := preload("res://world/terrain_cell.gd")
const SKIP := ["zone", "route", "spawn", "loot", "road", "region", "world_region", "biome", "world_bounds", "terrain", "line_build", "landmark", "geo", "template", "bookmark"]
const LOAD := 220.0
const UNLOAD := 300.0
const TICK := 0.5
const CHUNK := 128.0
const MAX_CHUNKS_PER_TICK := 3
const MAX_CELLS_PER_TICK := 3

var mw: Node                       # MapWorld
var enabled := true
var focus_override: Variant = null # tests: a Vector3 replaces the camera
var _t := 0.0
var _regions := {}                 # record id -> {handle}
var _roads := {}                   # record id -> Node3D
var _chunks := {}                  # "recipe|cx|cz" -> Node3D (null while being known as empty)
var _chunk_index := {}             # recipe -> {key: Rect2} chunks that hold part of some patch
var _dirty_index := true

func setup(map_world: Node) -> void:
	mw = map_world; process_mode = Node.PROCESS_MODE_ALWAYS

func focus() -> Vector3:
	if focus_override != null: return focus_override as Vector3
	var cam := get_viewport().get_camera_3d()
	return cam.global_position if cam != null else Vector3.ZERO

static func dist_to_rect(p: Vector3, r: Rect2) -> float:
	var dx := maxf(maxf(r.position.x - p.x, 0.0), p.x - r.end.x); var dz := maxf(maxf(r.position.y - p.z, 0.0), p.z - r.end.y)
	return sqrt(dx * dx + dz * dz)

func mark_dirty() -> void: _dirty_index = true

func _process(dt: float) -> void:
	if OS.has_environment("GZ_NOSTREAM"): return      # bisecting
	_t += dt
	if _t < TICK: return
	_t = 0.0
	tick()

func loaded_counts() -> Dictionary:
	var c := 0
	for k in _chunks: if _chunks[k] != null: c += 1
	var terr := 0
	for id: int in mw.get("_nodes"): if (mw.get("map") as RefCounted).get("objects").get(id, {}).get("kind", "") == "terrain": terr += 1
	return {"regions": _regions.size(), "roads": _roads.size(), "chunks": c, "terrain": terr}

func tick() -> void:
	if not is_instance_valid(mw): return
	var map := mw.get("map") as RefCounted; var objs := map.get("objects") as Dictionary
	var f := focus(); var all := not enabled
	var objs_left := 6; var cells_left := MAX_CELLS_PER_TICK; var chunks_left := MAX_CHUNKS_PER_TICK; var region_left := 1
	for id: int in objs:
		var o: Dictionary = objs[id]; var kind := str(o["kind"])
		if kind == "terrain":
			var rct := TerrainCell.footprint(o); var d := dist_to_rect(f, rct); var have := (mw.get("_nodes") as Dictionary).has(id)
			if not have and (all or d < LOAD) and cells_left > 0: mw.call("spawn_object", o); cells_left -= 1
			elif have and not all and d > UNLOAD and not (mw.get("_held") as Dictionary).has(id): mw.call("unload_object", id)
		elif kind == "world_region" and enabled:
			var rr := _region_rect(o); var d2 := dist_to_rect(f, rr)
			if not _regions.has(id) and d2 < LOAD and region_left > 0:
				var p := o["pos"] as Array
				_regions[id] = {"h": (mw.get("level") as Node).call("spawn_region", str(o["art"]), Transform3D(Basis(Vector3.UP, float(o["yaw"])), Vector3(float(p[0]), float(p[1]), float(p[2]))), {"cut": (o["extra"] as Dictionary).get("cut", []), "clear": (o["extra"] as Dictionary).get("clear", [])})}
				region_left -= 1
			elif _regions.has(id) and d2 > UNLOAD:
				(mw.get("level") as Node).call("free_region", (_regions[id] as Dictionary)["h"]); _regions.erase(id)
		elif enabled and not (kind in SKIP) and not (o["extra"] as Dictionary).has("legacy") and str(o["art"]) != "":      # props, buildings, vehicles: instanced by art key
			var pp := o["pos"] as Array; var rad := 30.0
			if str(o["art"]).begins_with("kitbld."):
				var dd: Dictionary = (preload("res://world/kit_buildings.gd").DEFS as Dictionary).get(str(o["art"]), {})
				if dd.has("footprint"): rad = maxf((dd["footprint"] as Vector2).x, (dd["footprint"] as Vector2).y) * 0.5 + 10.0
			var orect := Rect2(float(pp[0]) - rad, float(pp[2]) - rad, rad * 2.0, rad * 2.0); var d5 := dist_to_rect(f, orect)
			var have3 := (mw.get("_nodes") as Dictionary).has(id)
			if not have3 and d5 < LOAD * 0.7 and objs_left > 0: mw.call("spawn_object", o); objs_left -= 1
			elif have3 and d5 > UNLOAD * 0.7 and not (mw.get("_held") as Dictionary).has(id): mw.call("unload_object", id)
		elif kind == "road" and enabled:
			var rd := _road_rect(o); var d3 := dist_to_rect(f, rd)
			if not _roads.has(id) and d3 < LOAD: _load_road(id, o)
			elif _roads.has(id) and d3 > UNLOAD: (_roads[id] as Node).queue_free(); _roads.erase(id)
	for id: int in _regions.keys():                       # records removed from the map
		if not objs.has(id): (mw.get("level") as Node).call("free_region", (_regions[id] as Dictionary)["h"]); _regions.erase(id)
	for id: int in _roads.keys():
		if not objs.has(id): (_roads[id] as Node).queue_free(); _roads.erase(id)
	if _dirty_index: _reindex_chunks()
	for recipe: String in _chunk_index:
		for key: String in (_chunk_index[recipe] as Dictionary):
			var r: Rect2 = (_chunk_index[recipe] as Dictionary)[key]; var d4 := dist_to_rect(f, r)
			var have2 := _chunks.has(key)
			if not have2 and (all or d4 < LOAD) and chunks_left > 0:
				var node := BiomeScatter.build_chunk(map, recipe, r, mw.get("_terrain_height_cb"))
				_chunks[key] = node; chunks_left -= 1
				if node != null: (mw.get("holder") as Node).add_child(node)
				if node != null and mw.get("level") != null and (mw.get("level") as Node).get("nav") != null: ((mw.get("level") as Node).get("nav") as Node).call("mark_dirty")
			elif have2 and not all and d4 > UNLOAD:
				if _chunks[key] != null: (_chunks[key] as Node).queue_free()
				_chunks.erase(key)

func clear_chunks() -> void:
	for k in _chunks: if _chunks[k] != null: (_chunks[k] as Node).queue_free()
	_chunks.clear(); _dirty_index = true

func _reindex_chunks() -> void:
	_dirty_index = false; _chunk_index.clear()
	var objs := (mw.get("map") as RefCounted).get("objects") as Dictionary
	for id: int in objs:
		var o: Dictionary = objs[id]
		if str(o["kind"]) != "biome": continue
		var ex := o["extra"] as Dictionary; var recipe := str(ex.get("recipe", "")); var r := float(ex.get("r", 12.0)); var p := o["pos"] as Array
		if not _chunk_index.has(recipe): _chunk_index[recipe] = {}
		for cx in range(floori((float(p[0]) - r) / CHUNK), floori((float(p[0]) + r) / CHUNK) + 1):
			for cz in range(floori((float(p[2]) - r) / CHUNK), floori((float(p[2]) + r) / CHUNK) + 1):
				(_chunk_index[recipe] as Dictionary)["%s|%d|%d" % [recipe, cx, cz]] = Rect2(cx * CHUNK, cz * CHUNK, CHUNK, CHUNK)

func _region_rect(o: Dictionary) -> Rect2:
	var sz: Array = ((mw.get("level") as Node).get("regions") as Node).get("SCENES").get(str(o["art"]), {}).get("size", [256.0, 256.0]) if (mw.get("level") as Node).get("regions") != null else [256.0, 256.0]
	var m := maxf(float(sz[0]), float(sz[1])) * 0.7072                    # a turned region: its bounding circle's square
	var p := o["pos"] as Array
	return Rect2(float(p[0]) - m, float(p[2]) - m, m * 2.0, m * 2.0)

func _road_rect(o: Dictionary) -> Rect2:
	var pts := (o["extra"] as Dictionary).get("pts", []) as Array
	var lo := Vector2(1.0e9, 1.0e9); var hi := Vector2(-1.0e9, -1.0e9)
	for q: Variant in pts:
		var a := q as Array; lo = Vector2(minf(lo.x, float(a[0])), minf(lo.y, float(a[1]))); hi = Vector2(maxf(hi.x, float(a[0])), maxf(hi.y, float(a[1])))
	if pts.is_empty(): return Rect2(float((o["pos"] as Array)[0]), float((o["pos"] as Array)[2]), 1.0, 1.0)
	return Rect2(lo - Vector2(12, 12), hi - lo + Vector2(24, 24))

# A road record (polyline) as the editor's own tile meshes plus solid ground under them (the tiles are meshes only).
func _load_road(id: int, o: Dictionary) -> void:
	var ex := o["extra"] as Dictionary; var pts := ex.get("pts", []) as Array
	var root := Node3D.new(); root.name = "Road_%d" % id
	root.add_child(Roads.node(Roads.tiles(pts, int(float(ex.get("lanes", 2.0))), true)))
	var body := StaticBody3D.new(); body.collision_layer = 1; body.collision_mask = 0
	var w := float(ex.get("width", 20.0))
	for i in pts.size() - 1:
		var a := Vector2(float((pts[i] as Array)[0]), float((pts[i] as Array)[1])); var b := Vector2(float((pts[i + 1] as Array)[0]), float((pts[i + 1] as Array)[1]))
		if a.distance_to(b) < 0.5: continue
		var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(a.distance_to(b) + w * 0.5, 0.4, w); cs.shape = bx
		var mid := (a + b) * 0.5; var ang := atan2(b.y - a.y, b.x - a.x)
		cs.transform = Transform3D(Basis(Vector3.UP, -ang), Vector3(mid.x, -0.2, mid.y)); body.add_child(cs)
	root.add_child(body); root.add_to_group(&"gz_nav"); (mw.get("holder") as Node).add_child(root); _roads[id] = root
	if (mw.get("level") as Node).get("nav") != null: ((mw.get("level") as Node).get("nav") as Node).call("mark_dirty")
