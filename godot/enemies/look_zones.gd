extends RefCounted
# Look pools by map zone (docs/design-zombie-looks.md): a map zone object (kind "zone", editor Zone tool) may carry extra.look_pool
# ("" = the default grounded pool, "oddballs" = the comic looks). pool_at() gives the pool of the zone a point lies in.
# The polygon list is rebuilt only when the map's object count changes; a lookup is a bounding box test then a point-in-polygon test.
static var _zones: Array = []           # [{"pool": String, "pts": PackedVector2Array, "box": Rect2}]
static var _count: int = -1

static func pool_at(main: Node, p: Vector3) -> String:
	var lv: Variant = main.get("level") if main != null else null
	var mw: Variant = (lv as Object).get("map_world") if lv != null else null
	var map: Variant = (mw as Object).get("map") if mw != null else null
	if map == null: return ""
	var objs := (map as Object).get("objects") as Dictionary
	if objs.size() != _count: _rebuild(objs)
	var pt := Vector2(p.x, p.z)
	for z: Dictionary in _zones:
		if (z["box"] as Rect2).has_point(pt) and Geometry2D.is_point_in_polygon(pt, z["pts"] as PackedVector2Array): return z["pool"] as String
	return ""

static func _rebuild(objs: Dictionary) -> void:
	_count = objs.size(); _zones.clear()
	for id: int in objs:
		var o := objs[id] as Dictionary
		if o.get("kind", "") != "zone": continue
		var ex := o["extra"] as Dictionary
		var pool := str(ex.get("look_pool", ""))
		var pts := PackedVector2Array()
		for q: Variant in (ex.get("pts", []) as Array): pts.append(Vector2(float((q as Array)[0]), float((q as Array)[1])))
		if pool == "" or pts.size() < 3: continue
		var box := Rect2(pts[0], Vector2.ZERO)
		for v in pts: box = box.expand(v)
		_zones.append({"pool": pool, "pts": pts, "box": box})
