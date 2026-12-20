extends RefCounted
# Save / load v1: one JSON file, user://save.json. Keeps the player (position, facing, health), inventory + equipment,
# time of day and weather. Settings and key bindings have their own file (settings.cfg) and are always kept.
# Squad members (position, health) and living zombies (position, health, model) are saved too; their AI state is not (they resume idle).
# RTS outposts and building jobs' results are saved (rts/rts.gd to_data/from_data).
# NOT saved yet: bases, world changes (doors, loot taken). Bump VERSION when the format changes; unknown versions are ignored.
const PATH := "user://save.json"
const GameMode := preload("res://ui/game_mode.gd")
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
		"inventory": {"slots": inv.get("slots"), "equipment": inv.get("equipment")}, "objectives": (main.get("hud_ui") as Node).get("objectives").to_data(),
		"squad": _squad(main), "zombies": _zombies(main), "creative": GameMode.creative, "world": _world(main), "rts": _rts(main)}
	var a := _atmosphere(main)
	if a != null:
		d["time"] = {"hour": a.get("hour"), "auto": a.get("auto_cycle"), "minutes": a.get("cycle_minutes")}
		var w: Variant = a.get("weather")
		if w != null: d["weather"] = (w as Node).get("target")
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null: return false
	f.store_string(JSON.stringify(d)); f.close(); return true

static func _v(p: Vector3) -> Array: return [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)]

static func _squad(main: Node) -> Array:
	var out: Array = []
	for u in (main.get("squad") as Array):
		out.append({"pos": _v(u.global_position), "hp": u.get("hp")} if is_instance_valid(u) and not (u.get("dead") as bool) else {"dead": true})
	return out

static func _zombies(main: Node) -> Array:
	var out: Array = []
	for z in (main.get("zombies") as Array):
		if out.size() >= 400: break
		if is_instance_valid(z) and not (z.get("dead") as bool): out.append({"pos": _v(z.global_position), "hp": z.get("hp"), "art": z.get("art")})
	return out

# World state that must survive a Continue: contents of every container that was touched (looted houses stay looted) and door states.
# Ids are indices into world/containers.gd (list / doors), stable because the level builds them in the same order from the same seed.
static func _containers(main: Node) -> Node:
	var lv := main.get("level") as Node
	return null if lv == null else lv.get("containers") as Node

static func _world(main: Node) -> Dictionary:
	var c := _containers(main)
	if c == null: return {}
	var looted := {}
	var inv: Dictionary = c.get("_inv")
	for id: int in inv: looted[str(id)] = c.call("contents", id)
	var doors := {}
	var dl: Array = c.get("doors")
	for i in dl.size():
		var d: Dictionary = dl[i]
		if d["state"] != "closed" or d.get("broken", false): doors[str(i)] = {"state": d["state"], "sign": d.get("sign", 0.0)}
	return {"containers": looted, "doors": doors}

# RTS state (outposts, what each building has had done to it): rts/rts.gd owns the format.
static func _rts(main: Node) -> Dictionary:
	var r: Object = main.get("rts_ctl")
	return r.call("to_data") as Dictionary if r != null and r.has_method("to_data") else {}

static func _apply_world(main: Node, w: Dictionary) -> void:
	var c := _containers(main)
	if c == null or w.is_empty(): return
	var lst: Array = c.get("list")
	for k: String in (w.get("containers", {}) as Dictionary):
		var id := int(k)
		if id < 0 or id >= lst.size(): continue
		var items := {}
		for it: String in (w["containers"][k] as Dictionary): items[it] = int((w["containers"][k] as Dictionary)[it])
		c.call("set_contents", id, items, true)
	var dl: Array = c.get("doors")
	for k: String in (w.get("doors", {}) as Dictionary):
		var id := int(k)
		if id < 0 or id >= dl.size(): continue
		var st := str(w["doors"][k]["state"]); var d: Dictionary = dl[id]
		if st == "broken": c.call("break_door", id)
		elif st == "open" and d["state"] == "closed": d["sign"] = float(w["doors"][k].get("sign", 1.5708)); d["state"] = "open"; c.call("_swing", d, d["sign"], true)
		elif st == "locked": d["state"] = "locked"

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
	inv.set("equipment", eq); inv.call("refresh_caps"); inv.emit_signal("changed")
	for slot: String in eq: main.get("inv_ui").call("apply_equipment", slot, eq[slot] as String)         # put the equipped gun back in hand
	if d.has("objectives"): (main.get("hud_ui") as Node).get("objectives").from_data(d["objectives"] as Array)
	var a := _atmosphere(main)
	if a != null and d.has("time"):
		var t: Dictionary = d["time"]
		a.set("auto_cycle", bool(t.get("auto", false))); a.set("cycle_minutes", float(t.get("minutes", 5.0))); a.call("set_hour", float(t.get("hour", 18.0)))
	if a != null and d.has("weather") and a.get("weather") != null: (a.get("weather") as Node).call("set_weather", str(d["weather"]))
	GameMode.creative = bool(d.get("creative", false))
	_apply_world(main, d.get("world", {}) as Dictionary)
	var rc: Object = main.get("rts_ctl")
	if rc != null and rc.has_method("from_data"): rc.call("from_data", d.get("rts", {}) as Dictionary)
	_apply_squad_and_zombies(main, d)
	return true

static func _apply_squad_and_zombies(main: Node, d: Dictionary) -> void:
	var sq: Array = d.get("squad", [])
	var units: Array = main.get("squad")
	for i in mini(sq.size(), units.size()):
		var e: Dictionary = sq[i]; var u := units[i] as Node3D
		if not is_instance_valid(u) or (u.get("dead") as bool) or e.has("dead"): continue
		var q: Array = e.get("pos", [])
		if q.size() == 3: u.global_position = Vector3(float(q[0]), float(q[1]) + 0.1, float(q[2])); u.set("velocity", Vector3.ZERO)
		u.set("hp", float(e.get("hp", u.get("hp"))))
	if not d.has("zombies"): return
	for u in (main.get("squad") as Array):                         # nobody may keep a target that is about to be freed
		if is_instance_valid(u): u.set("tgt", null); u.set("forced_tgt", null)
	for z in (main.get("zombies") as Array).duplicate():
		if is_instance_valid(z): z.queue_free()
	for e: Variant in (d["zombies"] as Array):
		var q: Array = (e as Dictionary).get("pos", [])
		if q.size() == 3: main.call("spawn_zombie_at", Vector3(float(q[0]), float(q[1]) - 0.2, float(q[2])), str((e as Dictionary).get("art", "")), float((e as Dictionary).get("hp", -1.0)))
