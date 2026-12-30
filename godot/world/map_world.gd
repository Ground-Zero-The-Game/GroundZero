extends Node
# Turns a MapData (world/map_data.gd) into the live world: the editor and the game share one map.
#  - Geography: the city scene's mountains, beaches, land plates, backdrops and tunnel entrances become map objects
#    (kind "landmark", extra.legacy = node path). Moving, rotating, scaling or deleting such an object in the editor moves,
#    turns, scales or hides the scene node, and its colliders with it. They are exempt from batching (meta "geo").
#  - Everything else the map holds (props, buildings, vehicles placed by hand) is instanced by art name at its position.
#  - spawn_object(obj) / free_object(id) / refresh(id) are the hooks the editor asked for (docs/map-editor.md).
# The map file is `res://editor/maps/live.json` when it exists; otherwise the geography is exported fresh from the city.
const ArtCatalog := preload("res://world/art_catalog.gd")
const MapData := preload("res://world/map_data.gd")
const TerrainCell := preload("res://world/terrain_cell.gd")
const KitBuildings := preload("res://world/kit_buildings.gd")
const BiomeScatter := preload("res://world/biome_scatter.gd")
const MapStream := preload("res://world/map_stream.gd")
const LIVE := "res://editor/maps/live.json"
const GEO := [["Mountains", "mountain"], ["Beach", "coast"], ["SemiCircle", "backdrop"], ["BackgroundCard", "backdrop"], ["Generic_Ground_0", "land"], ["Tunnel_Entrance", "tunnel"]]

var level: Node
var map: MapData
var city: Node
var _nodes := {}                # id -> Node3D (instanced objects and bound legacy nodes)
var holder: Node3D
var stream: Node                # distance streaming of regions, cells, roads and biome chunks (world/map_stream.gd)
var _terrain_height_cb: Callable
var _covered := {}              # legacy land plate id -> true while an editable terrain cell lies over it (plate hidden, not deleted)

func setup(lv: Node, c: Node) -> void:
	level = lv; city = c
	holder = Node3D.new(); holder.name = "MapObjects"; lv.add_child(holder)
	map = MapData.new()
	var lp := OS.get_environment("GZ_MAP_FILE")                      # tests point this at a missing file so the smoke does not depend on the launch map content
	if lp == "": lp = LIVE
	if FileAccess.file_exists(lp): map.load_file(lp)
	if not map.has_legacy(): export_geography()
	map.changed.connect(_on_changed)
	_terrain_height_cb = Callable(self, "_terrain_height")
	stream = MapStream.new(); stream.name = "Stream"; add_child(stream); stream.setup(self)

# Before batching: bind every legacy record to its scene node and apply the saved transform.
func bind_all() -> int:
	var n := 0
	for id: int in map.objects:
		var o: Dictionary = map.objects[id]
		var ex := o["extra"] as Dictionary
		if ex.has("legacy"):
			var node := city.get_node_or_null(NodePath(ex["legacy"] as String)) as Node3D
			if node == null: continue
			node.set_meta("geo", true); node.set_meta("map_id", id); _nodes[id] = node; _apply(id); n += 1
		elif not (o["kind"] in ["zone", "route", "spawn", "loot", "road", "region", "world_region", "biome", "world_bounds", "bookmark"]) and (o["art"] as String) != "":
			if o["kind"] != "landmark" and stream.enabled: continue        # cells, props and buildings stream in by distance (map_stream.gd)
			spawn_object(o)
	_recover()
	_apply_bounds()
	rebuild_biomes()
	return n

# The editor's one `world_bounds` record (extra {mode: city|auto|unlimited, rect: [x0, z0, x1, z1]}) decides the world's extent: the safety floor and the nav box
# follow it (no city-sized numbers). "unlimited" = a floor far larger than any map; "city" keeps the original land.
func _apply_bounds() -> void:
	if level == null or not level.has_method("set_world_bounds"): return
	for id: int in map.objects:
		if map.objects[id]["kind"] != "world_bounds": continue
		var ex := map.objects[id]["extra"] as Dictionary; var r: Array = ex.get("rect", [])
		if str(ex.get("mode", "city")) == "unlimited": level.call("set_world_bounds", Rect2(-20000.0, -20000.0, 40000.0, 40000.0))
		elif r.size() == 4 and float(r[2]) > float(r[0]): level.call("set_world_bounds", Rect2(float(r[0]), float(r[1]), float(r[2]) - float(r[0]), float(r[3]) - float(r[1])))
		return

func export_geography() -> int:
	var n := 0
	for grp in ["Terrain", "Demo"]:
		var g := city.get_node_or_null(grp)
		if g == null: continue
		for node in g.get_children():
			if not (node is Node3D): continue
			var nm := String(node.name)
			var geo := ""
			for row: Array in GEO:
				if nm.contains(row[0] as String): geo = row[1] as String; break
			if geo == "": continue
			var t := (node as Node3D).global_transform
			var sc := t.basis.get_scale()
			if t.basis.determinant() < 0.0: continue                 # mirrored pieces stay as they are
			var eu := t.basis.orthonormalized().get_euler()
			var stem := nm; var i := stem.find(" ("); if i > 0: stem = stem.substr(0, i)
			map.add({"kind": "landmark", "art": stem, "pos": [t.origin.x, t.origin.y, t.origin.z], "yaw": eu.y, "scale": (sc.x + sc.y + sc.z) / 3.0, "pinned": false,
				"extra": {"geo": geo, "legacy": str(city.get_path_to(node)), "euler": [eu.x, eu.y, eu.z], "scale3": [sc.x, sc.y, sc.z], "scale0": (sc.x + sc.y + sc.z) / 3.0, "deleted": false}})
			n += 1
	return n

func _apply(id: int) -> void:
	var o: Dictionary = map.objects.get(id, {})
	var node: Node3D = _nodes.get(id)
	if o.is_empty() or node == null: return
	var ex := o["extra"] as Dictionary
	var p := o["pos"] as Array
	if o["kind"] == "terrain":
		TerrainCell.apply(node, o); _recover()
		if level != null and level.get("nav") != null: level.nav.mark_dirty()      # carved or raised ground changes where units can walk (debounced rebake)
		return
	if ex.has("legacy"):
		if not node.has_meta("orig_xf"):
			node.set_meta("orig_xf", node.global_transform); var g0 := node.global_transform; node.set_meta("orig_pos", [g0.origin.x, g0.origin.y, g0.origin.z]); node.set_meta("orig_yaw", g0.basis.orthonormalized().get_euler().y); node.set_meta("orig_scale", float(ex.get("scale0", 1.0)))
			var lay := {}
			for c in node.find_children("*", "CollisionObject3D", true, false): lay[c.get_path()] = [(c as CollisionObject3D).collision_layer, (c as CollisionObject3D).collision_mask]
			node.set_meta("orig_layers", lay)
		var op := node.get_meta("orig_pos") as Array
		var moved: bool = Vector3(op[0], op[1], op[2]).distance_to(Vector3(float(p[0]), float(p[1]), float(p[2]))) > 0.001 or not is_equal_approx(float(node.get_meta("orig_yaw")), float(o["yaw"])) or not is_equal_approx(float(node.get_meta("orig_scale")), float(o["scale"]))
		var gone := bool(ex.get("deleted", false)) or _covered.has(id)
		if moved:
			var eu := ex["euler"] as Array; var s3 := ex["scale3"] as Array
			var k := float(o["scale"]) / maxf(float(ex.get("scale0", 1.0)), 0.0001)
			var basis := Basis.from_euler(Vector3(float(eu[0]), float(o["yaw"]), float(eu[2]))) * Basis.from_scale(Vector3(float(s3[0]), float(s3[1]), float(s3[2])) * k)
			node.global_transform = Transform3D(basis, Vector3(float(p[0]), float(p[1]), float(p[2])))
		else:
			node.global_transform = node.get_meta("orig_xf")
		node.visible = not gone
		var lay0: Dictionary = node.get_meta("orig_layers")
		for c in node.find_children("*", "CollisionObject3D", true, false):
			var co := c as CollisionObject3D
			var l: Array = lay0.get(co.get_path(), [co.collision_layer, co.collision_mask])
			co.collision_layer = 0 if gone else int(l[0]); co.collision_mask = 0 if gone else int(l[1])
	else:
		node.global_position = Vector3(float(p[0]), float(p[1]), float(p[2])); node.rotation = Vector3(float(o.get("pitch", 0.0)), float(o["yaw"]), float(o.get("roll", 0.0))); node.scale = Vector3.ONE * float(o["scale"])      # pitch and roll: leaning / fallen props (editor)

# --- the hooks the editor calls -----------------------------------------------------------------
func _nav_dirty() -> void:      # land came or went: the main navmesh (it parses the gz_nav group) must bake again, once for any number of changes in a row
	if level != null and level.get("nav") != null: (level.get("nav") as Node).call("mark_dirty")

func spawn_object(o: Dictionary) -> Node3D:
	var id := int(o["id"])
	if _nodes.has(id): return _nodes[id]
	if o["kind"] == "terrain":
		var tn := TerrainCell.build(o); tn.add_to_group(&"gz_nav"); holder.add_child(tn); tn.set_meta("map_id", id); _nodes[id] = tn; _recover(); _nav_dirty(); return tn
	if (o["art"] as String).begins_with("kitbld."):       # generated kit buildings (world/kit_buildings.gd)
		var kb := KitBuildings.build(o["art"] as String)
		if kb == null: return null
		holder.add_child(kb); kb.set_meta("map_id", id); _nodes[id] = kb; _apply(id); return kb
	var scn := ArtCatalog.scene(o["art"] as String)
	if scn == null: return null
	var n := scn.instantiate() as Node3D
	holder.add_child(n); n.set_meta("map_id", id); _nodes[id] = n; _apply(id)
	return n

func free_object(id: int) -> void:
	var n: Node3D = _nodes.get(id)
	if n == null: return
	if (map.objects.get(id, {}).get("extra", {}) as Dictionary).has("legacy"): return           # legacy nodes are hidden via extra.deleted, never freed
	var was_terrain: bool = n.has_meta("terrain")
	_nodes.erase(id); n.queue_free()
	if was_terrain: _recover()

func node_of(id: int) -> Node3D: return _nodes.get(id)

# Streaming on (the game): cells, regions, roads and biome chunks load by distance from the camera. Off (the editor): everything is loaded and stays.
func set_streaming(on: bool) -> void:
	stream.enabled = on
	if not on: stream.tick()                  # load everything now
	else: _held.clear(); stream.clear_chunks()

# Frees a streamed terrain cell's node; its record stays in the map.
func unload_object(id: int) -> void:
	var n: Node3D = _nodes.get(id)
	if n == null: return
	if (map.objects.get(id, {}).get("extra", {}) as Dictionary).has("legacy"): return
	var was_land: bool = map.objects.get(id, {}).get("kind", "") == "terrain"
	_nodes.erase(id); n.queue_free(); _recover()
	if was_land: _nav_dirty()

# The first player spawn marker the user dropped in the editor (art "spawn.player"), or null: level.player_start() prefers it.
func player_spawn() -> Variant:
	var ids: Array = map.objects.keys(); ids.sort()
	for id: int in ids:
		var o: Dictionary = map.objects[id]
		if o["art"] == "spawn.player" and o["kind"] == "spawn": return map.pos_of(id)
	return null

# Brush strokes (editor, <= 15/s): rebuild only the dirty rows of the cell's mesh and collider; the map record is not touched.
func terrain_preview(id: int, heights: PackedFloat32Array, dirty: Rect2i) -> void:
	var n: Node3D = _nodes.get(id)
	if n != null: TerrainCell.preview(n, heights, dirty)

# Land painting (editor, <= 15/s): swap the cell's splat texture region; the map record is not touched. dirty is in texel units.
func terrain_paint_preview(id: int, splat: PackedByteArray, dirty: Rect2i) -> void:
	var n: Node3D = _nodes.get(id)
	if n != null: TerrainCell.paint_preview(n, splat, dirty)

# Which baked land plates lie under an editable terrain cell: those are hidden (and un-solid), the others untouched. Rebakes the navmesh when it changed.
func _recover() -> void:
	var cells: Array[Rect2] = []
	for id: int in map.objects:
		var o: Dictionary = map.objects[id]
		if o["kind"] == "terrain" and _nodes.has(id):
			cells.append(TerrainCell.footprint(o))
			if level != null and level.has_method("grow_bounds"): level.call("grow_bounds", TerrainCell.footprint(o))
	var now := {}
	for id: int in map.objects:
		var o: Dictionary = map.objects[id]; var ex := o["extra"] as Dictionary
		if not ex.has("legacy") or ex.get("geo", "") != "land": continue
		var p := o["pos"] as Array
		for r in cells:
			if r.has_point(Vector2(float(p[0]), float(p[2]))): now[id] = true; break
	if now.hash() == _covered.hash() and now.size() == _covered.size(): return
	var changed := _covered.duplicate(); changed.merge(now)
	_covered = now
	for id: int in changed: if _nodes.has(id): _apply(id)
	if level != null and level.get("nav") != null: level.nav.mark_dirty()

# Painted biome patches become trees, rocks and bushes (world/biome_scatter.gd). Rebuilt (debounced) whenever a patch is added, edited or removed.
var _biomes: Node3D
var _biomes_wait := false
func rebuild_biomes() -> void:
	if is_instance_valid(_biomes): _biomes.queue_free()
	_biomes = null
	_hcache.clear(); _refresh_hcache()
	if stream.enabled:                       # streaming: chunks rebuild themselves near the camera
		stream.clear_chunks(); _biomes_wait = false; return
	_biomes = BiomeScatter.build(map, _terrain_height)
	if _biomes != null: holder.add_child(_biomes)
	if level != null and level.get("nav") != null and _biomes != null: level.nav.mark_dirty()
	_biomes_wait = false

func _schedule_biomes() -> void:
	if _biomes_wait: return
	_biomes_wait = true
	get_tree().create_timer(0.5).timeout.connect(rebuild_biomes)

var _held := {}                 # ids spawned by an editor add: the stream does not unload them
var _hcache := {}
# Ground height under (x, z) from the terrain cells (0 elsewhere), NAN where the cell is under its water level (nothing is scattered in water).
func _terrain_height(x: float, z: float) -> float:
	var hv := _terrain_height_raw(x, z)
	for tid: int in _hcache:
		var water := float((map.objects[tid]["extra"] as Dictionary).get("water", TerrainCell.NO_WATER))
		if water <= TerrainCell.NO_WATER + 1.0: continue
		var lim := water + 0.15
		if hv < lim: return NAN
		for o: Vector2 in [Vector2(1.5, 0), Vector2(-1.5, 0), Vector2(0, 1.5), Vector2(0, -1.5)]:      # 1.5 m margin: nothing stands on the lip of the water
			if _terrain_height_raw(x + o.x, z + o.y) < lim: return NAN
	return hv

# Slope in degrees at a world point from the terrain cells (0 on the flat city and outside cells): the editor's template/POI placement uses it for rules.slope_max_deg.
func slope_deg_at(x: float, z: float) -> float:
	_refresh_hcache()
	var d := 1.0
	var dx := _terrain_height_raw(x + d, z) - _terrain_height_raw(x - d, z); var dz := _terrain_height_raw(x, z + d) - _terrain_height_raw(x, z - d)
	return rad_to_deg(atan(sqrt(dx * dx + dz * dz) / (2.0 * d)))

func _refresh_hcache() -> void:
	if not _hcache.is_empty(): return
	for tid: int in map.objects:
		if map.objects[tid]["kind"] == "terrain": _hcache[tid] = null if TerrainCell.is_flat(map.objects[tid]) else TerrainCell.heights_of(map.objects[tid])      # converted once, not per tree; flat cells need no array

func _terrain_height_raw(x: float, z: float) -> float:
	for tid: int in _hcache:
		var hv := 0.0 if _hcache[tid] == null and TerrainCell.footprint(map.objects[tid]).has_point(Vector2(x, z)) else TerrainCell.height_at(map.objects[tid], x, z, _hcache[tid] as PackedFloat32Array) if _hcache[tid] != null else NAN
		if not is_nan(hv): return hv
	return 0.0

func _on_changed(id: int, op: String) -> void:
	if (map.objects.has(id) and map.objects[id]["kind"] in ["terrain", "world_region", "road"]) or op == "remove": _hcache.clear()
	if map.objects.has(id) and map.objects[id]["kind"] in ["road", "biome"]: stream.mark_dirty()
	if (map.objects.has(id) and map.objects[id]["kind"] == "biome") or (op == "remove" and is_instance_valid(_biomes)): _schedule_biomes()
	if map.objects.has(id) and map.objects[id]["kind"] == "world_bounds": _apply_bounds(); return
	match op:
		"add": if map.objects.has(id): spawn_object(map.objects[id]); _held[id] = true      # placed by hand (the editor): stays loaded until streaming is switched back on
		"remove": free_object(id)
		"set": _apply(id)
		"load": pass
	var ex := (map.objects.get(id, {}).get("extra", {}) as Dictionary)
	if ex.has("legacy") and level != null and level.get("nav") != null: level.nav.mark_dirty()
