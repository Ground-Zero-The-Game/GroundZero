extends RefCounted
# Map editor "Line" tool (key 8): hold the left button and drag, the structure builds under the cursor; release confirms,
# right-click or Esc cancels; press near the end of an old line to extend it. All the shape logic lives in line_build.gd.
const LB := preload("res://editor/line_build.gd")
var profile := "sandbag"
var courses := 0                                                      # 0 = the profile's own height
var draw: LB.Draw
var preview: Node3D
var _extend_id := 0
var _t := 0
var last_data: Dictionary = {}

func drawing() -> bool: return draw != null and draw.active

# ground height under (x,z): a ray down from just above `near_y` (so roofs and trees overhead are ignored); flat at near_y when nothing is hit
static func ground_fn(ed: Node, near_y: float) -> Callable:
	return func(x: float, z: float) -> float:
		var w: World3D = ed.cam.get_world_3d() if ed.cam else null
		if w == null: return near_y
		var h := w.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, near_y + 3.0, z), Vector3(x, near_y - 60.0, z), 1))
		return (h["position"] as Vector3).y if not h.is_empty() else near_y

func press(ed: Node, g: Vector3, extend: bool) -> void:
	_extend_id = 0; var from: Array = []
	if extend:                                                         # Shift + press near an end of an existing line continues it
		for id: int in ed.map.objects:
			var o: Dictionary = ed.map.objects[id]
			if o["kind"] != "line_build": continue
			var ps: Array = (o["extra"] as Dictionary)["pts"]
			if Vector2(ps[0][0], ps[0][1]).distance_to(Vector2(g.x, g.z)) < 3.0 or Vector2(ps[-1][0], ps[-1][1]).distance_to(Vector2(g.x, g.z)) < 3.0:
				_extend_id = id; from = ps; break
	draw = LB.Draw.new(); draw.start(Vector2(g.x, g.z), from); _show(ed, g.y, true)

func move(ed: Node, g: Vector3) -> void:
	if drawing() and draw.move(Vector2(g.x, g.z)): _show(ed, g.y, false)

func release(ed: Node, g: Vector3) -> int:
	if not drawing(): return 0
	var pts := draw.finish(Vector2(g.x, g.z)); var ext := _extend_id; _clear(); draw = null; _extend_id = 0
	return commit(ed, pts, ext, g.y)

# Store a finished line. Public so tests and the RTS can drive it. ext = id of the line it continues (replaced in one undo step).
func commit(ed: Node, pts: Array, ext: int = 0, y: float = 0.0, prof: String = "") -> int:
	if pts.size() < 2 or LB.length_of(LB.smooth(pts)) < 0.8: return 0
	var pr := prof if prof != "" else profile
	var sd := hash([roundi(float(pts[0][0]) * 10.0), roundi(float(pts[0][1]) * 10.0)])
	if ext > 0 and ed.map.objects.has(ext): sd = int((ed.map.objects[ext]["extra"] as Dictionary).get("seed", sd))
	var o := {"kind": "line_build", "art": "line." + pr, "pos": [pts[0][0], y, pts[0][1]], "extra": {"pts": pts, "profile": pr, "seed": sd, "courses": courses}, "pinned": true}
	var carve: Array = []
	if pr == "trench":                                                   # lower the terrain first (only the new part when extending), the lining then stands on the carved floor
		var part := pts
		if ext > 0 and ed.map.objects.has(ext): part = pts.slice(maxi(0, ((ed.map.objects[ext]["extra"] as Dictionary)["pts"] as Array).size() - 1))      # extending: carve only the new stretch
		carve = preload("res://editor/trench.gd").carve(ed, LB.smooth(part), LB.profile(pr))
	if ext > 0 and ed.map.objects.has(ext):
		var old: Dictionary = ed.map.remove(ext)
		var nid: int = ed.map.add(o)
		ed.cmds.group([["remove", old], ["add", (ed.map.get_obj(nid) as Dictionary).duplicate(true)]] + carve); return nid
	if not carve.is_empty():
		var nid2: int = ed.map.add(o); ed.cmds.group([["add", (ed.map.get_obj(nid2) as Dictionary).duplicate(true)]] + carve); return nid2
	return ed.cmds.add(o)

func cancel() -> void:
	if draw: draw.cancel()
	draw = null; _extend_id = 0; _clear()

func _clear() -> void:
	if preview: preview.queue_free(); preview = null

func _show(ed: Node, y: float, force: bool) -> void:
	var now := Time.get_ticks_msec()
	if not force and now - _t < 40: return                              # live, but not more than ~25 rebuilds a second
	_t = now; _clear()
	var seed := hash([roundi(float(draw.raw[0][0]) * 10.0), roundi(float(draw.raw[0][1]) * 10.0)])
	if _extend_id > 0 and ed.map.objects.has(_extend_id): seed = int((ed.map.objects[_extend_id]["extra"] as Dictionary).get("seed", seed))
	last_data = LB.build(draw.raw, profile, seed, (preload("res://editor/trench.gd").ground_fn(ed, y) if profile == "trench" else ground_fn(ed, y)), courses)
	preview = LB.node(last_data, ed.with_art); (preview.get_node("Collision") as StaticBody3D).collision_layer = 0     # the preview must not catch the cursor ray
	ed.add_child(preview)
	if ed._status: ed._status.text = "line: %d bags%s" % [last_data["count"], " (cap reached)" if last_data["truncated"] else ""]

# [ and ] lower/raise the wall (courses), \ cycles sandbag / jersey / wire. Returns true when the key was used.
func key(ed: Node, code: int) -> bool:
	if code == KEY_BRACKETLEFT or code == KEY_BRACKETRIGHT:
		courses = clampi((courses if courses > 0 else LB.heights(profile)) + (1 if code == KEY_BRACKETRIGHT else -1), 1, 6)
	elif code == KEY_BACKSLASH:
		var names: Array = LB.PROFILES.keys(); profile = names[(names.find(profile) + 1) % names.size()]; courses = 0
	else: return false
	if ed._status: ed._status.text = "line: %s, %d courses" % [profile, courses if courses > 0 else LB.heights(profile)]
	return true

# Ctrl+click on a line cuts a door gap (default 1.4 m) at that spot; Ctrl+click on an existing gap closes it again. One undo step.
func cut_gap(ed: Node, g: Vector3, width: float = 1.4) -> bool:
	for id: int in ed.map.objects:
		var o: Dictionary = ed.map.objects[id]
		if o["kind"] != "line_build": continue
		var ex: Dictionary = (o["extra"] as Dictionary).duplicate(true); var pts: Array = ex["pts"]
		var gp := Vector2(g.x, g.z)
		if LB.dist_to_line(pts, gp) > 1.5: continue
		var s := LB.arc_of(pts, gp); var gaps: Array = ex.get("gaps", [])
		for i in gaps.size():
			if s >= float(gaps[i][0]) and s <= float(gaps[i][1]): gaps.remove_at(i); ex["gaps"] = gaps; ed.cmds.set_field(id, "extra", ex); return true
		gaps.append([maxf(0.0, s - width * 0.5), s + width * 0.5]); ex["gaps"] = gaps; ed.cmds.set_field(id, "extra", ex); return true
	return false
