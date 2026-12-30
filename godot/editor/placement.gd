extends RefCounted
# Placement tools with NO UI or camera dependencies: the map editor and the future in-game base builder both call this.
# Everything is a command on the map (undo/redo through commands.gd). `sel` is the caller's selected-id array.
const SNAPS := [0.0, 0.25, 0.5, 1.0, 2.0]
var map: RefCounted
var cmds: RefCounted
var snap_i: int = 3

var ground: Callable = Callable()          # (x, z) -> terrain height; templates store each object's height above it and stand on it again when placed
func _init(m: RefCounted, c: RefCounted) -> void: map = m; cmds = c

func is_region(id: int) -> bool: return (map.call("get_obj", id) as Dictionary).get("kind", "") == "world_region"
# World grid (128 m), then edge snapping: within EDGE_SNAP metres a region's side lines up flush against another region's side
# (or its centre/edge lines up along the other axis). `id` = the region being dragged (0 = the ghost, `size` is its footprint).
const EDGE_SNAP := 40.0
func snap_region(v: Vector3, id: int = 0, size: Vector2 = Vector2.ZERO) -> Vector3:
	var g := 128.0
	var out := Vector3(snappedf(v.x, g), v.y, snappedf(v.z, g))
	if id > 0: size = region_rect(id).size
	if size == Vector2.ZERO: return out
	var h := size * 0.5; var bx := EDGE_SNAP; var bz := EDGE_SNAP
	for oid: int in (map.get("objects") as Dictionary):
		if oid == id or not is_region(oid): continue
		var r := region_rect(oid); var c := r.get_center()
		for cx: float in [r.end.x + h.x, r.position.x - h.x, c.x, r.position.x + h.x, r.end.x - h.x]:
			if absf(v.x - cx) < bx: bx = absf(v.x - cx); out.x = cx
		for cz: float in [r.end.y + h.y, r.position.y - h.y, c.y, r.position.y + h.y, r.end.y - h.y]:
			if absf(v.z - cz) < bz: bz = absf(v.z - cz); out.z = cz
	return out

func snapv(v: Vector3) -> Vector3:
	var s: float = SNAPS[snap_i]
	return v if s <= 0.0 else Vector3(snappedf(v.x, s), v.y, snappedf(v.z, s))
func snap_step() -> float: return maxf(SNAPS[snap_i], 0.25)
func cycle_snap() -> void: snap_i = (snap_i + 1) % SNAPS.size()

func place(art: String, kind: String, pos: Vector3, yaw: float = 0.0, scl: float = 1.0, extra: Dictionary = {}, pitch: float = 0.0, roll: float = 0.0) -> int:
	var o := {"kind": kind, "art": art, "pos": [pos.x, pos.y, pos.z], "yaw": yaw, "scale": scl, "pinned": true, "extra": extra}
	if pitch != 0.0: o["pitch"] = pitch
	if roll != 0.0: o["roll"] = roll
	return cmds.add(o)

func delete(ids: Array) -> void:
	var grp: Array = []
	for id: int in ids:
		var o: Dictionary = map.call("remove", id)
		if not o.is_empty(): grp.append(["remove", o])
	if not grp.is_empty(): cmds.group(grp)

func duplicate(ids: Array, offset: Vector3 = Vector3(1, 0, 1)) -> Array[int]:
	var grp: Array = []; var out: Array[int] = []
	for id: int in ids:
		var o: Dictionary = (map.call("get_obj", id) as Dictionary).duplicate(true)
		if o.is_empty(): continue
		o.erase("id"); var p := o["pos"] as Array; o["pos"] = [p[0] + offset.x, p[1] + offset.y, p[2] + offset.z]
		var nid: int = map.call("add", o); out.append(nid); grp.append(["add", (map.call("get_obj", nid) as Dictionary).duplicate(true)])
	if not grp.is_empty(): cmds.group(grp)
	return out

func move(ids: Array, delta: Vector3) -> void:
	var grp: Array = []
	for id: int in ids:
		var old := ((map.call("get_obj", id) as Dictionary)["pos"] as Array).duplicate(); var p: Vector3 = (map.call("pos_of", id) as Vector3) + delta
		map.call("set_field", id, "pos", [p.x, p.y, p.z]); grp.append(["set", id, "pos", old, [p.x, p.y, p.z]])
		var ex: Dictionary = (map.call("get_obj", id) as Dictionary)["extra"]
		if ex.has("pts"):                                 # roads, regions, zones, routes: the whole line moves with the object
			var nex := ex.duplicate(true); var np: Array = []
			for q: Array in (ex["pts"] as Array): np.append([q[0] + delta.x, q[1] + delta.z])
			nex["pts"] = np; map.call("set_field", id, "extra", nex); grp.append(["set", id, "extra", ex, nex])
	if not grp.is_empty(): cmds.group(grp)

# axis: "yaw" (turn), "pitch" (lean forward/back), "roll" (lean sideways): fallen and leaning things. Regions only turn, in 90 degree steps.
func rotate(ids: Array, rad: float, axis: String = "yaw") -> void:
	for id: int in ids:
		if is_region(id):
			if axis == "yaw": cmds.set_field(id, "yaw", float((map.call("get_obj", id) as Dictionary)["yaw"]) + signf(rad) * PI / 2.0)
			continue
		cmds.set_field(id, axis, float((map.call("get_obj", id) as Dictionary).get(axis, 0.0)) + rad)
func reset_rotation(ids: Array) -> void:
	var grp: Array = []
	for id: int in ids:
		var o: Dictionary = map.call("get_obj", id)
		for a: String in ["yaw", "pitch", "roll"]:
			var old: float = float(o.get(a, 0.0))
			if old != 0.0 and not (is_region(id) and a != "yaw"): map.call("set_field", id, a, 0.0); grp.append(["set", id, a, old, 0.0])
	if not grp.is_empty(): cmds.group(grp)
func lift(ids: Array, dy: float) -> void:                  # free height
	move(ids, Vector3(0, dy, 0))
# Copy / paste: the clipboard is a template (offsets from the centre), pasted as one undo step with its rotation kept.
func copy(ids: Array) -> Dictionary: return template_of(ids, "clipboard")
func paste(clip: Dictionary, pos: Vector3, yaw: float = 0.0) -> Array[int]: return place_template(clip, pos, yaw)
func scale_by(ids: Array, f: float) -> void:
	for id: int in ids:
		if is_region(id): continue                                                      # footprints are real metres: never scaled
		cmds.set_field(id, "scale", clampf(float((map.call("get_obj", id) as Dictionary)["scale"]) * f, 0.1, 20.0))
func toggle_pin(ids: Array) -> void:
	for id: int in ids: cmds.set_field(id, "pinned", not ((map.call("get_obj", id) as Dictionary)["pinned"] as bool))

# A road or region from clicked [x,z] points. Returns the new id, or 0 if there are too few points.
func path_object(tool: String, pts: Array, biome: String = "forest", value: float = 0.5, faction: String = "", lanes: int = 2, look_pool: String = "", surface: String = "") -> int:
	var closed := tool == "region" or tool == "zone"
	if pts.size() < (3 if closed else 2): return 0
	var extra := {"pts": pts.duplicate()}
	var art := tool + ".road"
	match tool:
		"road": extra["lanes"] = float(lanes); extra["width"] = lanes * 5.0 + 10.0
		"region": extra["biome"] = biome; art = "region." + biome
		"zone": extra["value"] = value; extra["faction"] = faction; art = biome; extra["look_pool"] = look_pool; extra["surface"] = surface   # biome carries the zone type art key here, e.g. zone.turf; look_pool = zombie look pool ("" = default)
		"route": extra["faction"] = faction; art = "route.scout"
	return cmds.add({"kind": tool, "art": art, "pos": [pts[0][0], 0.0, pts[0][1]], "extra": extra, "pinned": true})

# ---- templates: a named group of objects with offsets (bases, sandbags beside a tower...). Also reused by the map generator and colony builder.
const TPL_DIR := "res://editor/templates/"
# Template file (docs/design-templates-pois.md): {name, category, tags, footprint:[w,d] m, objects, rules:{}, effects:[]}.
# rules (POI placement rules) and effects (gameplay link) are open dictionaries/lists for later; only category, tags and footprint are filled today.
const CATEGORIES := ["", "Hospital", "Forge", "Outpost", "Watchpost", "Farm", "Camp", "Checkpoint", "Shop", "Workshop", "Church", "Other"]
# rules (all optional): {biomes:[], regions:[art keys, empty = anywhere], min_road_dist:m, max_road_dist:m (0 = anywhere), count:[min,max] per map, slope_max_deg, min_poi_dist:m}
const RULE_DEFAULTS := {"biomes": [], "regions": [], "min_road_dist": 0.0, "count": [0, 1], "slope_max_deg": 25.0, "min_poi_dist": 60.0}
func template_of(ids: Array, tname: String, category: String = "", tags: Array = [], rules: Dictionary = {}) -> Dictionary:
	if ids.is_empty(): return {}
	var c := Vector3.ZERO
	for id: int in ids: c += map.call("pos_of", id)
	c /= ids.size(); c.y = (map.call("pos_of", ids[0]) as Vector3).y
	var objs: Array = []
	for id: int in ids:
		var o: Dictionary = (map.call("get_obj", id) as Dictionary).duplicate(true); var p: Vector3 = (map.call("pos_of", id) as Vector3) - c
		for k: String in ["id", "pos"]: o.erase(k)
		o["off"] = [p.x, p.y, p.z]
		if ground.is_valid(): o["gy"] = snappedf(((map.call("pos_of", id) as Vector3).y) - float(ground.call((map.call("pos_of", id) as Vector3).x, (map.call("pos_of", id) as Vector3).z)), 0.01)   # height above the ground it stood on
		objs.append(o)
	var x0 := INF; var z0 := INF; var x1 := -INF; var z1 := -INF
	for o: Dictionary in objs:
		var of := o["off"] as Array; x0 = minf(x0, float(of[0])); x1 = maxf(x1, float(of[0])); z0 = minf(z0, float(of[2])); z1 = maxf(z1, float(of[2]))
	return {"name": tname, "category": category, "tags": tags, "footprint": [snappedf(x1 - x0, 0.1), snappedf(z1 - z0, 0.1)], "objects": objs, "rules": rules, "effects": []}

func save_template(ids: Array, tname: String, category: String = "", tags: Array = [], rules: Dictionary = {}) -> bool:
	var t := template_of(ids, tname, category, tags, rules)
	if t.is_empty(): return false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TPL_DIR))
	var f := FileAccess.open(TPL_DIR + tname + ".json", FileAccess.WRITE)
	if f == null: return false
	f.store_string(JSON.stringify(t, "\t", true)); return true

func load_template(tname: String) -> Dictionary:
	var p := TPL_DIR + tname + ".json"
	if not FileAccess.file_exists(p): return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	return d if d is Dictionary else {}

func template_names() -> Array:
	var out: Array = []
	var files := DirAccess.get_files_at(ProjectSettings.globalize_path(TPL_DIR))          # the disk, not res:// (which can miss a file saved a moment ago)
	if files.is_empty(): files = DirAccess.get_files_at(TPL_DIR)
	for f in files: if f.ends_with(".json"): out.append(f.get_basename())
	out.sort(); return out

# Places a template as one unit (one undo step): offsets rotate with yaw. Returns the new ids.
func place_template(t: Dictionary, pos: Vector3, yaw: float = 0.0, rng: RandomNumberGenerator = null) -> Array[int]:
	var out: Array[int] = []
	var grp := template_cmds(t, pos, yaw, out, rng)
	if not grp.is_empty(): cmds.group(grp)
	return out

# Adds the template's objects to the map and returns the undo entries (the caller pushes them, alone or inside a bigger group); ids go to `out`.
# Variant slots: objects whose extra.variant names a group are alternatives; exactly one object per group is placed (seeded by `rng`, else random).
func template_cmds(t: Dictionary, pos: Vector3, yaw: float, out: Array[int], rng: RandomNumberGenerator = null) -> Array:
	var grp: Array = []
	if rng == null: rng = RandomNumberGenerator.new(); rng.randomize()
	var groups := {}
	for i in (t.get("objects", []) as Array).size():
		var vg := str((((t["objects"] as Array)[i] as Dictionary).get("extra", {}) as Dictionary).get("variant", ""))
		if vg != "": if not groups.has(vg): groups[vg] = []; (groups[vg] as Array).append(i)
	var keep := {}
	for vg: String in groups: keep[(groups[vg] as Array)[rng.randi_range(0, (groups[vg] as Array).size() - 1)]] = true
	for i in (t.get("objects", []) as Array).size():
		var src: Dictionary = (t["objects"] as Array)[i]
		if str((src.get("extra", {}) as Dictionary).get("variant", "")) != "" and not keep.has(i): continue
		var o := src.duplicate(true); var off := o["off"] as Array; o.erase("off")
		var r := Vector3(off[0], off[1], off[2]).rotated(Vector3.UP, yaw) + pos
		if ground.is_valid() and o.has("gy"): r.y = float(ground.call(r.x, r.z)) + float(o["gy"])       # stands on the terrain where it lands (slopes), at the same height above it as when saved
		o["pos"] = [r.x, r.y, r.z]; o["yaw"] = float(o.get("yaw", 0.0)) + yaw; o["pinned"] = true; o.erase("gy")
		var nid: int = map.call("add", o); out.append(nid); grp.append(["add", (map.call("get_obj", nid) as Dictionary).duplicate(true)])
	return grp

# ---- build slots: an object with stages (empty, half, full, broken); extra.stage is the one shown.
const STAGES := ["empty", "half", "full", "broken"]
func set_stage(ids: Array, stage: int) -> void:
	for id: int in ids:
		var o: Dictionary = map.call("get_obj", id)
		if o.get("kind") != "slot": continue
		var ex := (o["extra"] as Dictionary).duplicate(true); ex["stage"] = clampi(stage, 0, STAGES.size() - 1)
		cmds.set_field(id, "extra", ex)

# ---- world regions: footprint rectangle (axis aligned: yaw is a multiple of 90 degrees) and overlap check
func region_rect(id: int) -> Rect2:
	var o: Dictionary = map.call("get_obj", id); var p: Vector3 = map.call("pos_of", id)
	var sz := (load("res://editor/palette.gd") as GDScript).call("region_size", o["art"]) as Vector2
	if int(roundf(absf(float(o["yaw"])) / (PI / 2.0))) % 2 == 1: sz = Vector2(sz.y, sz.x)
	return Rect2(Vector2(p.x, p.z) - sz * 0.5, sz)
func region_overlaps(id: int) -> Array[int]:
	var out: Array[int] = []; var r := region_rect(id)
	for oid: int in (map.get("objects") as Dictionary):
		if oid != id and is_region(oid) and r.intersects(region_rect(oid)): out.append(oid)
	return out
