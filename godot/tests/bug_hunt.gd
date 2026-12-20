extends SceneTree
# Bug hunt (docs/bug-hunt.md): scripted checks on buildings, looting, inventory, save/load. Prints BUG lines and a summary.
#   godot --headless --fixed-fps 60 --path godot -s res://tests/bug_hunt.gd      (about 2 minutes, loads the real city)
const Save := preload("res://ui/save.gd")
const Items := preload("res://ui/items.gd")
const Inventory := preload("res://ui/inventory.gd")
var bugs: Array[String] = []
func bug(s: String) -> void: bugs.append(s); print("BUG: ", s)

func _init() -> void:
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	while m.get("player") == null: await create_timer(0.5).timeout
	var lv: Node = m.get("level")
	var t := 0.0
	while (not lv.nav.ready_to_use or lv.nav.links.is_empty()) and t < 120.0: await create_timer(0.5).timeout; t += 0.5
	await create_timer(2.0).timeout
	_items(); _containers(lv); _doors(lv, m); _rooms(lv, m); await _save(m)
	print("BUG HUNT DONE: %d findings" % bugs.size())
	quit(0)

func _items() -> void:
	for k: String in Items.TABLE:
		var d: Dictionary = Items.TABLE[k]
		for f: String in ["name", "weight", "stack", "tier", "cat", "equip"]:
			if not d.has(f): bug("item %s has no field %s" % [k, f])
		if (d.get("stack", 1) as int) < 1: bug("item %s stack < 1" % k)
		if (d.get("weight", 0.0) as float) < 0.0: bug("item %s negative weight" % k)
	var inv := Inventory.new(); inv.max_slots = 3; inv.max_weight = 5.0
	var left := inv.add("water", 100)
	if left <= 0 or inv.weight() > 5.001: bug("inventory add ignored its weight cap (weight %.2f, left %d)" % [inv.weight(), left])
	var inv2 := Inventory.new(); inv2.max_slots = 2; inv2.max_weight = 0.0
	for id in ["water", "beans", "scrap"]: inv2.add(id, 1)
	if inv2.slots.size() > 2: bug("inventory exceeded max_slots (%d)" % inv2.slots.size())
	var inv3 := Inventory.new(); inv3.max_weight = 0.0; inv3.add("bandage", 25)
	var total := 0
	for s in inv3.slots: total += s["n"] as int
	if total != 25: bug("inventory lost items on a stack split (25 in, %d held)" % total)
	var taken := inv3.remove_at(0, 999)
	if taken > 10: bug("remove_at removed more than the slot held (%d)" % taken)

func _containers(lv: Node) -> void:
	var ct: Node = lv.containers
	var list: Array = ct.list; var empty_by_tag := {}; var all_by_tag := {}
	var space: PhysicsDirectSpaceState3D = (lv as Node3D).get_world_3d().direct_space_state
	var bad_pos := 0; var floating := 0; var in_wall := 0
	for tag: String in ct.LOOT:
		for k: String in (ct.LOOT[tag] as Dictionary):
			if not Items.TABLE.has(k) and not (load("res://weapons/ammo.tres") as Resource).call("has_type", k): bug("loot table '%s' lists unknown item '%s'" % [tag, k])
			if (ct.LOOT[tag][k] as float) <= 0.0: bug("loot table '%s' item '%s' has weight <= 0" % [tag, k])
	var sigs := {}; var dup_run := 0
	for c: Dictionary in list:
		var p: Vector3 = c["pos"]
		if not is_finite(p.x + p.y + p.z): bad_pos += 1; continue
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.3, 0), p + Vector3(0, -3.0, 0), 1)
		if space.intersect_ray(q).is_empty(): floating += 1
		var tag: String = c["tag"]; all_by_tag[tag] = int(all_by_tag.get(tag, 0)) + 1
		var inv: RefCounted = ct.inventory_of(c["id"] as int)
		if inv.slots.is_empty(): empty_by_tag[tag] = int(empty_by_tag.get(tag, 0)) + 1
		var sig := str(ct.contents(c["id"] as int))
		var key := "%s|%s" % [c["building"], sig]
		if not (ct.contents(c["id"] as int) as Dictionary).is_empty():
			sigs[key] = int(sigs.get(key, 0)) + 1
	if bad_pos > 0: bug("%d containers have a non-finite position" % bad_pos)
	if floating > 0: bug("%d of %d containers have no ground within 3 m below them (floating or outside the world)" % [floating, list.size()])
	for tag: String in all_by_tag:
		var fr := float(empty_by_tag.get(tag, 0)) / float(all_by_tag[tag])
		if fr > 0.6: bug("loot tag '%s': %d%% of %d containers are empty (table or tier filter strips everything)" % [tag, roundi(fr * 100), all_by_tag[tag]])
	for tag: String in ct.LOOT:
		if not all_by_tag.has(tag) and tag != "body": print("note: loot tag '%s' has no container in the city" % tag)
	var worst := 0; var worst_key := ""
	for k: String in sigs: if sigs[k] > worst: worst = sigs[k]; worst_key = k
	if worst >= 6: bug("one building has %d containers with identical contents (%s): loot reads as duplicated" % [worst, worst_key])
	# take loot: search 40 containers into a fresh inventory, items must move exactly
	var n := 0
	for c: Dictionary in list:
		if n >= 40: break
		n += 1
		var id := c["id"] as int; var before: Dictionary = ct.contents(id); var want := 0
		for k: String in before: want += before[k] as int
		var into := Inventory.new(); into.max_slots = 40; into.max_weight = 0.0
		var moved: int = ct.search_now(id, into)
		if moved != want: bug("container %d (%s %s): searched %d items, held %d" % [id, c["building"], c["name"], moved, want])
		if not (list[id]["searched"] as bool): bug("container %d not marked searched after search_now" % id)
		if not ct.contents(id).is_empty(): bug("container %d still holds items after a full search" % id)
	# nearest(): standing on a container finds it; on another floor does not
	for c: Dictionary in list.slice(0, 20):
		var p: Vector3 = c["pos"]
		if ct.nearest(p) < 0: bug("nearest() does not find container %d from its own position" % (c["id"] as int))
		if ct.nearest(p + Vector3(0, 4.0, 0)) == c["id"]: bug("container %d reachable from 4 m above (another floor)" % (c["id"] as int))

func _doors(lv: Node, m: Node) -> void:
	var ct: Node = lv.containers; var states := {}; var stuck := 0
	for d: Dictionary in ct.doors:
		states[d["state"]] = int(states.get(d["state"], 0)) + 1
		var id := d["id"] as int
		var p: Vector3 = d["pos"]
		if d["state"] == "closed":
			var ok: bool = ct.open_door(id, p + Vector3(1, 0, 0), true)
			if not ok or ct.door_state(id) != "open": stuck += 1; bug("door %d (%s at %s) cannot open: no hinge was made (its node has no mesh), so it stays closed forever (state %s)" % [id, (d["node"] as Node).name, p, ct.door_state(id)])
			ct.close_door(id, true)
			if ct.door_state(id) != "closed": bug("door %d did not close again (state %s)" % [id, ct.door_state(id)])
		elif d["state"] == "locked":
			if ct.open_door(id, p, true): bug("locked door %d opened without breaking" % id)
			ct.break_door(id)
			if ct.door_state(id) != "broken": bug("barricaded door %d not broken after break_door (state %s)" % [id, ct.door_state(id)])
	print("doors: ", states)

func _rooms(lv: Node, m: Node) -> void:
	var space: PhysicsDirectSpaceState3D = (lv as Node3D).get_world_3d().direct_space_state
	var start: Vector3 = lv.player_start(); var unreachable := 0; var nofloor := 0; var types := {}
	for b: Dictionary in lv.interiors.buildings:
		types[b["name"]] = true
	for rm: Dictionary in lv.interiors.rooms:
		var c: Vector3 = rm["center"]
		var q := PhysicsRayQueryParameters3D.create(c + Vector3(0, 1.0, 0), c + Vector3(0, -2.5, 0), 1)
		if space.intersect_ray(q).is_empty(): nofloor += 1
	var by_b := {}
	for rm: Dictionary in lv.interiors.rooms:
		var bn: String = rm["building"]
		if by_b.has(bn): continue
		by_b[bn] = true
		if by_b.size() > 70: break
		var p: PackedVector3Array = lv.path(start, rm["center"], 7)
		if p.size() < 2: unreachable += 1; bug("building %s (room %s): no navmesh path from the start camp" % [bn, rm["tag"]])
	if nofloor > 0: bug("%d rooms have no floor collision below their centre" % nofloor)
	print("buildings=", lv.interiors.buildings.size(), " rooms=", lv.interiors.rooms.size(), " building types=", types.size())

func _save(m: Node) -> void:
	var p := m.get("player") as Node3D
	var inv: RefCounted = m.get("player_inv")
	p.global_position = Vector3(12.0, p.global_position.y, -7.0); p.set("hp", 61.0); inv.add("bandage", 3)
	var snap := {"pos": p.global_position, "hp": p.get("hp"), "bandage": inv.count("bandage"), "water": inv.count("water"), "slots": inv.slots.size()}
	if not Save.save(m): bug("Save.save returned false for a living player"); return
	p.global_position = Vector3(-30, p.global_position.y, 40); p.set("hp", 90.0)
	while inv.count("bandage") > 0: inv.remove_at(inv.slots.find_custom(func(s: Dictionary) -> bool: return s["id"] == "bandage"), 99)
	inv.add("beans", 2)
	if not Save.apply(m, Save.read()): bug("Save.apply returned false"); return
	await create_timer(0.3).timeout
	if Vector2(p.global_position.x - (snap["pos"] as Vector3).x, p.global_position.z - (snap["pos"] as Vector3).z).length() > 0.5: bug("load did not restore the position (%s vs %s)" % [p.global_position, snap["pos"]])
	if absf(float(p.get("hp")) - 61.0) > 3.0: bug("load did not restore hp (%s vs 61)" % p.get("hp"))
	if inv.count("bandage") != snap["bandage"] or inv.count("water") != snap["water"]: bug("load did not restore the inventory (bandage %d vs %d, water %d vs %d)" % [inv.count("bandage"), snap["bandage"], inv.count("water"), snap["water"]])
	if inv.count("beans") != 3: print("note: beans after load: ", inv.count("beans"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
