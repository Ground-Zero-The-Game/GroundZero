extends SceneTree
# Writes the room tags of every furnished building to res://world/rooms.json (data for the loot system, I2).
#   godot --headless --path godot -s res://world/dump_rooms.gd
func _init() -> void:
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	while m.get("player") == null: await create_timer(0.5).timeout
	var iv: Node = m.get("level").interiors
	var out := {"tags": [], "buildings": [], "rooms": []}
	for b: Dictionary in iv.buildings:
		var c := b["center"] as Vector3
		(out["buildings"] as Array).append({"name": b["name"], "kind": b["kind"], "tier": b["tier"], "center": [snappedf(c.x, 0.01), snappedf(c.y, 0.01), snappedf(c.z, 0.01)], "radius": snappedf(b["radius"] as float, 0.1)})
	var tags := {}
	for r: Dictionary in iv.rooms:
		var c := r["center"] as Vector3; tags[r["tag"]] = true
		(out["rooms"] as Array).append({"building": r["building"], "tag": r["tag"], "tier": r["tier"], "center": [snappedf(c.x, 0.01), snappedf(c.y, 0.01), snappedf(c.z, 0.01)], "radius": snappedf(r["radius"] as float, 0.1), "items": (r["items"] as Array).size()})
	out["tags"] = tags.keys()
	var f := FileAccess.open("res://world/rooms.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "\t")); f.close()
	print("DUMP wrote ", (out["rooms"] as Array).size(), " rooms")
	quit(0)
