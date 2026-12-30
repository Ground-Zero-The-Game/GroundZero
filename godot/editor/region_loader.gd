extends Node
# Region loader. With a game level it calls World's API (level.spawn_region / move_region / free_region / region_state: threaded load, batching,
# its own navmesh baked on the footprint, neighbours join across shared edges). Without one (tests, flat level) it falls back to the minimal
# loader below: a world_region object whose art has a scene in LOADABLE gets its REAL content
# (terrain, buildings, props, colliders) instanced in the world at the object's transform; moving or turning the object moves it all, deleting frees it.
# Load is threaded (a loading state shows on the plate); the one instantiate hitch is unavoidable. Static meshes are merged with world/batch.gd
# exactly as the main city is. NOT included (World's job): navmesh, interiors, containers, zones for the region.
const Batch := preload("res://world/batch.gd")
const Art := preload("res://core/art.gd")
const LOADABLE := {"wr.apocalypse": "city"}            # art key -> core/art.gd scene key; other pack maps are not imported into godot/ yet (missing-assets.md)
signal state_changed(id: int, state: String)
var _jobs: Dictionary = {}                             # id -> {path}
var holders: Dictionary = {}                           # id -> Node3D (loaded regions)
var state: Dictionary = {}                             # id -> "loading" | "loaded" | "unavailable"

# World's own state word for an object's region ("loading", "ready", "missing", "failed", "freed"), "" without a level handle.
func raw_state(id: int) -> String:
	var lv := _level()
	return lv.call("region_state", _handles[id] as int) as String if lv != null and _handles.has(id) else ""

func supports(art: String) -> bool: return LOADABLE.has(art)

var _handles: Dictionary = {}                          # object id -> World's region handle
func _level() -> Node:
	var ed := get_parent()
	var m: Node = ed.get("main") if ed else null
	var lv: Node = m.get("level") if m else null
	return lv if lv != null and lv.has_method("spawn_region") and lv.get("city") != null else null

func _xform(o: Dictionary) -> Transform3D:
	var p := o["pos"] as Array
	return Transform3D(Basis(Vector3.UP, float(o["yaw"])), Vector3(p[0], p[1], p[2]))

func _sync_level(lv: Node, id: int, o: Dictionary) -> void:
	if _handles.has(id):
		var h := _handles[id] as int
		lv.call("move_region", h, _xform(o))
		var n: Node3D = lv.call("region_node", h)
		if n: n.visible = bool((o["extra"] as Dictionary).get("visible", true))
		return
	var h2: int = lv.call("spawn_region", o["art"] as String, _xform(o), {"cut": (o["extra"] as Dictionary).get("cut", []), "clear": (o["extra"] as Dictionary).get("clear", [])})
	var rn: Variant = lv.get("regions")                   # World's loader steps in _process; edit mode pauses the game, so without this a region stays at "loading..." (a flat plate) for as long as you edit
	if rn is Node: (rn as Node).process_mode = Node.PROCESS_MODE_ALWAYS
	_handles[id] = h2; state[id] = "loading"; state_changed.emit(id, "loading"); set_process(true)

func _poll_level(lv: Node) -> void:
	var any := false
	for id: int in _handles.keys():
		var st: String = lv.call("region_state", _handles[id] as int)
		var mapped := "loading" if st == "loading" else ("loaded" if st == "ready" else "unavailable")
		if state.get(id, "") != mapped:
			state[id] = mapped; state_changed.emit(id, mapped)
			if mapped == "loaded": holders[id] = lv.call("region_node", _handles[id] as int)
		if st == "loading": any = true
	if not any: set_process(false)

# Called on every change of the region object (add, move, turn, show/hide).
func sync(id: int, o: Dictionary) -> void:
	var lv := _level()
	if lv != null: _sync_level(lv, id, o); return
	var art := o["art"] as String
	if not LOADABLE.has(art): state[id] = "unavailable"; return
	if holders.has(id): _place(id, o); return
	if _jobs.has(id) or state.get(id, "") == "loaded": return
	var path := (Art.KEYS[LOADABLE[art]] as String)
	if not ResourceLoader.exists(path): state[id] = "unavailable"; return
	_jobs[id] = {"path": path}; state[id] = "loading"; state_changed.emit(id, "loading")
	ResourceLoader.load_threaded_request(path)
	set_process(true)

func _process(_dt: float) -> void:
	var lv := _level()
	if lv != null: _poll_level(lv); return
	for id: int in _jobs.keys():
		var path := (_jobs[id] as Dictionary)["path"] as String
		var st := ResourceLoader.load_threaded_get_status(path)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
		_jobs.erase(id)
		if st != ResourceLoader.THREAD_LOAD_LOADED: state[id] = "unavailable"; state_changed.emit(id, "unavailable"); continue
		var holder := Node3D.new(); holder.name = "Region_%d" % id; add_child(holder)         # identity while merging: chunk transforms are baked in world space
		var content := (ResourceLoader.load_threaded_get(path) as PackedScene).instantiate() as Node3D
		holder.add_child(content)
		for n in ["Main Camera", "WorldEnvironment", "Directional Light", "Directional Light (2)"]:
			var x := content.get_node_or_null(n)
			if x: x.queue_free()
		Batch.run(content, holder)
		holders[id] = holder; state[id] = "loaded"
		var map: Dictionary = (get_parent().get("map") as Object).get("objects")
		if map.has(id): _place(id, map[id] as Dictionary)
		state_changed.emit(id, "loaded")
	if _jobs.is_empty(): set_process(false)

func _place(id: int, o: Dictionary) -> void:
	var h := holders[id] as Node3D
	var p := o["pos"] as Array
	h.transform = Transform3D(Basis(Vector3.UP, float(o["yaw"])), Vector3(p[0], p[1], p[2]))
	h.visible = bool((o["extra"] as Dictionary).get("visible", true))

func release(id: int) -> void:
	var lv := _level()
	if lv != null and _handles.has(id): lv.call("free_region", _handles[id] as int); _handles.erase(id); holders.erase(id); state.erase(id); return
	if holders.has(id): (holders[id] as Node).queue_free(); holders.erase(id)
	_jobs.erase(id); state.erase(id)

func release_all() -> void:
	for id: int in holders.keys(): release(id)
	_jobs.clear()
