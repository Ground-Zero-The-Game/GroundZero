extends RefCounted
# Temporary MapData (editor/): the interface docs/map-editor.md asks World for, in memory, with JSON save/load.
# Objects: {id, kind, art, pos:[x,y,z], yaw, scale, pinned, extra}. kind: prop, building, spawn, loot, road, region.
# Roads and regions keep their points in extra.pts as [[x,z],...] (extra.width, extra.biome).
# When World's real MapData lands, this file is deleted or becomes the adapter; the editor only calls what is below.
signal changed(id: int, op: String)          # op: "add", "remove", "set"
var objects: Dictionary = {}                  # id -> Dictionary
var next_id: int = 1
var path: String = ""

func add(obj: Dictionary) -> int:
	var o := obj.duplicate(true)
	if not o.has("id") or int(o["id"]) <= 0: o["id"] = next_id
	next_id = maxi(next_id, int(o["id"]) + 1)          # ids are never reused
	for k: String in ["kind", "art"]: if not o.has(k): o[k] = ""
	if not o.has("pos"): o["pos"] = [0.0, 0.0, 0.0]
	if not o.has("yaw"): o["yaw"] = 0.0
	if not o.has("scale"): o["scale"] = 1.0
	if not o.has("pinned"): o["pinned"] = true          # hand-made things are pinned
	if not o.has("extra"): o["extra"] = {}
	objects[int(o["id"])] = o; changed.emit(int(o["id"]), "add")
	return int(o["id"])

func remove(id: int) -> Dictionary:
	var o: Dictionary = objects.get(id, {})
	if not o.is_empty(): objects.erase(id); changed.emit(id, "remove")
	return o

func get_obj(id: int) -> Dictionary: return objects.get(id, {})
func set_field(id: int, field: String, value: Variant) -> Variant:
	var o: Dictionary = objects.get(id, {})
	if o.is_empty(): return null
	var old: Variant = o.get(field); o[field] = value; changed.emit(id, "set"); return old
func objects_in(rect: Rect2) -> Array:       # chunk hook: everything until World has chunks
	var out: Array = []
	for id: int in objects: 
		var p := objects[id]["pos"] as Array
		if rect.has_point(Vector2(p[0], p[2])): out.append(id)
	return out
func pos_of(id: int) -> Vector3:
	var p := objects[id]["pos"] as Array; return Vector3(p[0], p[1], p[2])
func count() -> int: return objects.size()

# A regenerate stand-in: drops unpinned objects, keeps pinned ones.
func regenerate_keep_pinned() -> void:
	for id: int in objects.keys(): if not (objects[id]["pinned"] as bool): remove(id)

func to_text() -> String:
	var ids := objects.keys(); ids.sort()
	var arr: Array = []
	for id in ids: arr.append(objects[id])
	return JSON.stringify({"version": 1, "next_id": next_id, "objects": arr}, "\t", true)

func from_text(t: String) -> bool:
	var d: Variant = JSON.parse_string(t)
	if not (d is Dictionary) or not (d as Dictionary).has("objects"): return false
	objects.clear(); next_id = int((d as Dictionary).get("next_id", 1))
	for o: Dictionary in (d as Dictionary)["objects"]:
		o["id"] = int(o["id"]); objects[int(o["id"])] = o
	changed.emit(0, "load"); return true

func save(p: String = "") -> bool:
	if p != "": path = p
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null: return false
	f.store_string(to_text()); return true

func load_file(p: String) -> bool:
	if not FileAccess.file_exists(p): return false
	path = p
	return from_text(FileAccess.get_file_as_string(p))
