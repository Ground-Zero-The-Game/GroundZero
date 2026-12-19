extends RefCounted
# Save / load v1: one JSON file, user://save.json. Keeps the player (position, facing, health), inventory + equipment,
# time of day and weather. Settings and key bindings have their own file (settings.cfg) and are always kept.
# NOT saved yet: zombies, the squad, bases, world changes. Bump VERSION when the format changes; unknown versions are ignored.
const PATH := "user://save.json"
const VERSION := 1

static func exists() -> bool:
	return FileAccess.file_exists(PATH)

static func _atmosphere(main: Node) -> Node:
	for c: Node in main.get_children():
		if c.has_method("set_hour"): return c
	return null

static func save(main: Node) -> bool:
	var p := main.get("player") as Node3D
	if p == null or (p.get("dead") as bool): return false
	var inv: RefCounted = main.get("player_inv")
	var d := {"version": VERSION, "player": {"pos": [p.global_position.x, p.global_position.y, p.global_position.z], "yaw": p.get("yaw"), "pitch": p.get("pitch"), "hp": p.get("hp")},
		"inventory": {"slots": inv.get("slots"), "equipment": inv.get("equipment")}, "objectives": (main.get("hud_ui") as Node).get("objectives").to_data()}
	var a := _atmosphere(main)
	if a != null:
		d["time"] = {"hour": a.get("hour"), "auto": a.get("auto_cycle"), "minutes": a.get("cycle_minutes")}
		var w: Variant = a.get("weather")
		if w != null: d["weather"] = (w as Node).get("target")
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null: return false
	f.store_string(JSON.stringify(d)); f.close(); return true

static func read() -> Dictionary:
	if not exists(): return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if typeof(v) != TYPE_DICTIONARY or int((v as Dictionary).get("version", 0)) != VERSION: return {}
	return v as Dictionary

# Applies a save to the running game (call after the world is loaded). Returns true if something was loaded.
static func apply(main: Node, d: Dictionary) -> bool:
	if d.is_empty(): return false
	var p := main.get("player") as Node3D
	if p == null: return false
	var pd: Dictionary = d.get("player", {})
	var pos: Array = pd.get("pos", [])
	if pos.size() == 3: p.global_position = Vector3(float(pos[0]), float(pos[1]) + 0.2, float(pos[2])); p.set("velocity", Vector3.ZERO)
	p.set("yaw", float(pd.get("yaw", 0.0))); p.set("pitch", float(pd.get("pitch", 0.0)))
	var maxhp := ((p.get("stats") as Resource).get("max_hp") as float)
	p.set("hp", clampf(float(pd.get("hp", maxhp)), 1.0, maxhp))
	var inv: RefCounted = main.get("player_inv")
	var idata: Dictionary = d.get("inventory", {})
	var slots: Array[Dictionary] = []
	for s: Variant in idata.get("slots", []):
		if typeof(s) == TYPE_DICTIONARY: slots.append({"id": str((s as Dictionary).get("id", "")), "n": int((s as Dictionary).get("n", 1))})
	inv.set("slots", slots)
	var eq := {}
	for k: String in (idata.get("equipment", {}) as Dictionary): eq[k] = str((idata["equipment"] as Dictionary)[k])
	inv.set("equipment", eq); inv.emit_signal("changed")
	for slot: String in eq: main.get("inv_ui").call("apply_equipment", slot, eq[slot] as String)         # put the equipped gun back in hand
	if d.has("objectives"): (main.get("hud_ui") as Node).get("objectives").from_data(d["objectives"] as Array)
	var a := _atmosphere(main)
	if a != null and d.has("time"):
		var t: Dictionary = d["time"]
		a.set("auto_cycle", bool(t.get("auto", false))); a.set("cycle_minutes", float(t.get("minutes", 5.0))); a.call("set_hour", float(t.get("hour", 18.0)))
	if a != null and d.has("weather") and a.get("weather") != null: (a.get("weather") as Node).call("set_weather", str(d["weather"]))
	return true
