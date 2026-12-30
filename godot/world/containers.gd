extends Node
# Lootable containers (I2): the furniture that can be searched (drawers, cabinets, fridges, shelves, crates, desks,
# lockers) in every furnished building, plus the bodies lying in the city. Each is a data record
# {id, kind, name, pos, building, tag, tier, hand, searched}; nothing is a node, so 1,400 of them cost nothing.
# Player: walk up, "[E] Search <name>" appears, E plays the loot action and opens the search panel
# (inv_ui.open_container); what is taken goes to main.player_inv. Squad (O2): nearest(), search_now().
# Loot: a table by room tag, gated by the building's tier (see LOOT). Replaced later by the economy's tables (E1).
const Inventory := preload("res://ui/inventory.gd")
const Items := preload("res://ui/items.gd")
const Actions := preload("res://animation/actions.gd")
const REACH := 2.1            # metres (flat) the player may stand from a container to search it
const ROLLER_WIDTH := 1.6      # a door leaf wider than this rolls up
const MAX_DY := 1.6           # and at most this far above/below (another floor does not count)
# Furniture name fragment -> the loot action's hand height (Actions.T). First match wins; no match = not a container.
const KINDS := [
	["Freezer", "loot_low"], ["Fridge", "loot_mid"], ["Dresser", "loot_low"], ["Drawer", "loot_low"], ["KitchenCabinet", "loot_mid"], ["Cupboard", "loot_mid"],
	["Cabinet", "loot_mid"], ["Locker", "loot_high"], ["Bookshelf", "loot_high"], ["Medical_Shelf", "loot_high"], ["WorkShelf", "loot_mid"], ["Shop_Shelf", "loot_mid"],
	["ShopShelf", "loot_mid"], ["ShopFridge", "loot_mid"], ["Shelf", "loot_mid"], ["Crate_Open", "loot_low"], ["Crate", "loot_low"], ["Luggage", "loot_low"], ["Suitcase", "loot_low"],
	["MedicalBox", "loot_low"], ["Ammo_Box", "loot_low"], ["Briefcase", "loot_low"], ["CardboardBox", "loot_low"], ["Desk", "loot_mid"], ["SupplyPile", "loot_low"],
	["ShopCounter", "loot_mid"], ["ShopCheckout", "loot_mid"], ["Duffle_Bag", "loot_low"], ["Slatbox", "loot_low"],      # shops with no shelves had nothing to search (audit: Shop_Small_01 had 0)
]
# Loot tables are data (world/loot_tables.json): per room tag, gated by the building's tier (best item tier, empty chance, number of picks).
static var _data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world/loot_tables.json"))
var LOOT: Dictionary = _data["rooms"]
var TIERS: Dictionary = _data["tiers"]
const SPECIFIC := ["kitchen", "bedroom", "bathroom", "dining", "church", "medical", "shop", "living", "armory", "storage", "office"]   # tags a piece of furniture can vote for

var list: Array[Dictionary] = []                   # every container record
var doors: Array[Dictionary] = []                  # every door: {id, node, pos, state (closed|open|locked|broken), broken, pivot, hinge}; E opens/closes/breaks
var _near_door := -1
var _inv := {}                                     # id -> Inventory (made when first searched)
var main: Node
var _t := 0.0
var _near := -1                                    # id of the container the prompt is showing, or -1
var _prompting := false
var _busy := false                                 # a search animation is running

# Called once the interiors exist. `city` gives the bodies.
func build(interiors: Node, city: Node, main_node: Node) -> int:
	main = main_node
	for b: Dictionary in interiors.buildings:
		var holder := b["node"] as Node3D
		for g in holder.get_children():                       # the dressing group; its children are the furniture pieces
			if not (g is Node3D): continue
			var feats: Array = []                              # [pos, tag] of the furniture that says what a room is (not the containers themselves)
			for c in g.get_children():
				if c is Node3D and c.has_meta("room") and _hand(String(c.name)) == "" and SPECIFIC.has(c.get_meta("room") as String): feats.append([(c as Node3D).global_position, c.get_meta("room")])
			for c in g.get_children():
				if not (c is Node3D) or not c.has_meta("room"): continue
				var hand := _hand(String(c.name))
				if hand == "": continue
				var cp := (c as Node3D).global_position
				var tag := c.get_meta("room") as String
				if not SPECIFIC.has(tag) or tag == "storage" or tag == "office":       # a desk or a box in a kitchen is kitchen loot: the nearest identifying furniture decides
					var votes := {}
					for f: Array in feats:
						var fp := f[0] as Vector3
						if absf(fp.y - cp.y) < 2.0 and Vector2(fp.x - cp.x, fp.z - cp.z).length() < 4.5: votes[f[1]] = int(votes.get(f[1], 0)) + 1
					var bestv := 0
					for k: String in votes:
						if (votes[k] as int) > bestv: bestv = votes[k] as int; tag = k
				list.append({"id": list.size(), "kind": "furniture", "name": _label(String(c.name)), "pos": cp, "building": b["name"],
					"tag": tag, "tier": b["tier"], "hand": hand, "searched": false})
	for d in city.get_node("Buildings").get_children():
		if (String(d.name).begins_with("SM_Bld_Door") or String(d.name).contains("Diner_Door")) and d is Node3D:
			var barr := String(d.name).begins_with("SM_Bld_Door_Barricaded")
			var rec := {"id": doors.size(), "node": d, "pos": (d as Node3D).global_position, "broken": false, "state": "locked" if barr else "closed", "pivot": null, "sign": 0.0}
			doors.append(rec)
			if not barr: _make_hinge(rec)
	# Doors that are part of a building model (shops, warehouses, motel, garage...). Appended after the ones above so saved door ids stay.
	for d in city.get_node("Buildings").find_children("*", "MeshInstance3D", true, false):
		if not is_door(String(d.name)) or d.find_children("*", "CollisionObject3D", true, false).is_empty() or doors.any(func(r: Dictionary) -> bool: return r["node"] == d or (r["node"] as Node).is_ancestor_of(d) or (r["pivot"] != null and (r["pivot"] as Node).is_ancestor_of(d))): continue
		var rec2 := {"id": doors.size(), "node": d, "pos": (d as Node3D).global_position, "broken": false, "state": "closed", "pivot": null, "sign": 0.0}
		doors.append(rec2); _make_hinge(rec2)
	var bodies := city.get_node_or_null("DeadBodies")
	if bodies != null:
		for n in bodies.get_children():
			if n is Node3D: list.append({"id": list.size(), "kind": "body", "name": "body", "pos": (n as Node3D).global_position, "building": "", "tag": "body", "tier": "mid", "hand": "search_body", "searched": false})
	return list.size()

# A door leaf in the city model, by node name (not its glass, frame or opening, not vehicles' or furniture's doors).
static func is_door(n: String) -> bool:
	if not n.begins_with("SM_Bld_") or not n.contains("_Door"): return false
	for part in ["Glass", "Opening", "Frame", "ContainerBridge", "Bunker"]:
		if n.contains(part): return false
	return true

static func _hand(item: String) -> String:
	for k: Array in KINDS:
		if item.contains(k[0] as String): return k[1] as String
	return ""

static func _label(item: String) -> String:
	var s := item.trim_prefix("SM_Prop_").trim_prefix("SM_Bld_")
	var i := s.find(" ("); if i > 0: s = s.substr(0, i)
	var parts := s.split("_"); var out: PackedStringArray = []
	for p in parts:
		if p.is_valid_int(): continue
		out.append(p.to_lower())
	return " ".join(out)

# --- loot ------------------------------------------------------------------
func inventory_of(id: int) -> Inventory:
	if _inv.has(id): return _inv[id] as Inventory
	var c := list[id]
	var inv := Inventory.new(); inv.max_slots = 12; inv.max_weight = 0.0
	var rng := RandomNumberGenerator.new(); rng.seed = (id + 1) * 2654435761 + hash(str(c["name"]))      # near ids made near seeds, which gave identical contents
	rng.randi(); rng.randi()
	var table: Dictionary = (LOOT.get(c["tag"], LOOT["misc"]) as Dictionary).duplicate()
	var tier: Dictionary = TIERS.get(c["tier"], TIERS["low"])
	var tmax := tier["max_item_tier"] as int
	for k: String in table.keys():
		if not Items.TABLE.has(k) or (Items.TABLE[k]["tier"] as int) > tmax or (table[k] as float) <= 0.0: table.erase(k)
	var ammo_t: Resource = load("res://weapons/ammo.tres")            # ammo is scarce: weights from weapons/ammo.tres, none on zombie bodies
	for k: String in table.keys():
		if ammo_t.call("has_type", k):
			if c["tag"] == "body" and not (ammo_t.call("zombie_drop", k) as bool): table.erase(k)
			else: table[k] = (table[k] as float) * (ammo_t.call("spawn_weight", k) as float)
	if not table.is_empty() and rng.randf() > (tier["empty"] as float):
		for roll in rng.randi_range(int(tier["rolls"][0]), int(tier["rolls"][1])):
			var pick := _weighted(table, rng)
			var d: Dictionary = Items.TABLE[pick]
			inv.add(pick, rng.randi_range(1, mini(3, d["stack"] as int)) if (d["stack"] as int) > 1 else 1)
	_inv[id] = inv
	return inv

static func _weighted(table: Dictionary, rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for k: String in table: total += table[k] as float
	var r := rng.randf() * total
	for k: String in table:
		r -= table[k] as float
		if r <= 0.0: return k
	return table.keys()[0] as String

# Containers with no floor under them (furniture floating outside a building, or on missing geometry) cannot be searched.
# Needs the physics world to know the city: call a few frames after load. Ids stay as they are.
func prune_floating() -> int:
	var space := (get_parent() as Node3D).get_world_3d().direct_space_state
	var n := 0
	for c in list:
		var p := c["pos"] as Vector3
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.4, 0), p - Vector3(0, 3.0, 0), 1))
		if hit.is_empty(): c["disabled"] = true; n += 1
	return n

# Where to stand to search a container, and which way to face (for squad units walking there): a navmesh spot 0.9 m from the
# furniture on the open side. Needs the navmesh; cached. state_of: closed (never searched), searched, empty, disabled.
var _stand := {}
func stand_of(id: int) -> Dictionary:
	if _stand.has(id): return _stand[id]
	var c := list[id]; var p := c["pos"] as Vector3
	var nav: Node = main.get("level").get("nav")
	var best := p; var bd := 1e9
	for k in 8:
		var a := TAU * k / 8.0
		var q := p + Vector3(cos(a), 0.0, sin(a)) * 0.9
		var on: Vector3 = nav.call("snap", q) if nav.get("ready_to_use") else q
		var d := Vector2(on.x - q.x, on.z - q.z).length()
		if d < bd: bd = d; best = on
	var res := {"spot": best, "face": atan2(-(p.x - best.x), -(p.z - best.z))}
	if nav.get("ready_to_use"): _stand[id] = res
	return res

func state_of(id: int) -> String:
	var c := list[id]
	if c.get("disabled", false) as bool: return "disabled"
	if not (c["searched"] as bool): return "closed"
	return "empty" if inventory_of(id).slots.is_empty() else "searched"

# For the far simulation (docs/world-sim.md): contents as plain data, and a way to write them back.
func contents(id: int) -> Dictionary:
	var out := {}
	for sl: Dictionary in inventory_of(id).slots: out[sl["id"]] = int(out.get(sl["id"], 0)) + (sl["n"] as int)
	return out

func set_contents(id: int, items: Dictionary, searched: bool = true) -> void:
	var inv := inventory_of(id)
	while not inv.slots.is_empty(): inv.remove_at(0, inv.slots[0]["n"] as int)
	for k: String in items: inv.add(k, items[k] as int)
	list[id]["searched"] = searched

# --- finding and searching (player, squad) --------------------------------------
# Nearest container to `from` within `r` metres (flat) on the same floor; `unsearched_only` skips ones already opened.
func nearest(from: Vector3, r: float = REACH, unsearched_only: bool = false) -> int:
	var best := -1; var bd := r
	for c in list:
		if c.get("disabled", false) as bool: continue
		if unsearched_only and (c["searched"] as bool): continue
		var p := c["pos"] as Vector3
		if absf(p.y - from.y) > MAX_DY: continue
		var d := Vector2(p.x - from.x, p.z - from.z).length()
		if d < bd: bd = d; best = c["id"] as int
	return best

# Instant search for NPCs/squad (they play the action themselves): everything that fits moves into `into`. Returns how many items moved.
func search_now(id: int, into: Inventory) -> int:
	var inv := inventory_of(id); var moved := 0
	list[id]["searched"] = true
	while not inv.slots.is_empty():
		var s: Dictionary = inv.slots[0]; var n := s["n"] as int
		var left := into.add(s["id"] as String, n)
		var got := n - left
		inv.remove_at(0, got); moved += got
		if left > 0: break
	return moved

# --- doors (I6). A plain door hangs on a pivot at its hinge edge and swings 90 degrees: closed, open; its collider moves with
# it, so it blocks when shut and not when open, and the navmesh is baked again a moment after any change. A barricaded
# door is locked: it can only be broken (mesh and collider gone). Zombies/squad: door_state(id), open_door(id, from_pos),
# close_door(id), break_door(id), nearest_door(pos).
const SWING := PI * 0.5

func _make_hinge(d: Dictionary) -> void:
	var n := d["node"] as Node3D
	var box := AABB(); var first := true
	var meshes: Array = n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D: meshes.append(n)               # the door piece is itself the mesh in most cases
	for mi in meshes:
		var b := (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		if first: box = b; first = false
		else: box = box.merge(b)
	if first: return
	var along_x := box.size.x >= box.size.z                       # the wide direction of the leaf
	if maxf(box.size.x, box.size.z) > ROLLER_WIDTH: d["rise"] = box.size.y * 0.92      # warehouse and garage doors roll up instead of swinging
	var hinge := Vector3(box.position.x if along_x else box.get_center().x, box.position.y, box.get_center().z if along_x else box.position.z)
	var pv := Node3D.new(); pv.name = "Hinge_" + String(n.name)
	n.get_parent().add_child(pv); pv.global_position = hinge
	n.reparent(pv, true)
	d["pivot"] = pv; d["hinge"] = hinge; d["leaf_dir"] = Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
	d["pos"] = hinge + (d["leaf_dir"] as Vector3) * (box.size.x if along_x else box.size.z) * 0.5

func door_state(id: int) -> String: return doors[id]["state"] as String

func nearest_door(from: Vector3, r: float = REACH + 0.4) -> int:
	var best := -1; var bd := r
	for d in doors:
		if d["state"] == "broken": continue
		var p := d["pos"] as Vector3
		if absf(p.y - from.y) > MAX_DY: continue
		var dd := Vector2(p.x - from.x, p.z - from.z).length()
		if dd < bd: bd = dd; best = d["id"] as int
	return best

func _swing(d: Dictionary, target: float, instant: bool) -> void:
	var pv := d["pivot"] as Node3D
	if pv == null: return
	if d.has("rise"):
		var y := (d["hinge"] as Vector3).y + (0.0 if target == 0.0 else d["rise"] as float)
		var up := target != 0.0      # once up it is hidden: a rolled door is not seen, and the slab would poke out above low buildings
		if instant: pv.global_position.y = y; pv.visible = not up
		else:
			pv.visible = true
			var tw := create_tween(); tw.tween_property(pv, "global_position:y", y, 0.8)
			if up: tw.tween_callback(func() -> void: pv.visible = false)
	elif instant: pv.rotation.y = target
	else: create_tween().tween_property(pv, "rotation:y", target, 0.35)
	var nav: Node = main.get("level").get("nav") if main != null and main.get("level") != null else null
	if nav != null: nav.call("mark_dirty")

# Opens a closed door so that it swings away from `from_pos` (the one who opens it). Returns false for locked/broken/open doors.
func open_door(id: int, from_pos: Vector3, instant: bool = false) -> bool:
	var d := doors[id]
	if d["state"] != "closed" or d["pivot"] == null: return false
	var hinge := d["hinge"] as Vector3; var w := d["leaf_dir"] as Vector3
	var best := SWING; var bd := -1.0
	for sg in [SWING, -SWING]:                                    # the swing that puts the free end of the leaf further from the opener
		var end := hinge + w.rotated(Vector3.UP, sg)
		var dd := Vector2(end.x - from_pos.x, end.z - from_pos.z).length()
		if dd > bd: bd = dd; best = sg
	d["sign"] = best; d["state"] = "open"
	_swing(d, best, instant); return true

func close_door(id: int, instant: bool = false) -> bool:
	var d := doors[id]
	if d["state"] != "open": return false
	d["state"] = "closed"; _swing(d, 0.0, instant); return true

func break_door(id: int) -> void:
	var d := doors[id]
	if d["state"] == "broken": return
	d["state"] = "broken"; d["broken"] = true
	var n := d["node"] as Node3D
	n.visible = false
	for c in n.find_children("*", "CollisionObject3D", true, false):
		(c as CollisionObject3D).collision_layer = 0; (c as CollisionObject3D).collision_mask = 0
	var nav: Node = main.get("level").get("nav")
	if nav != null: nav.call("mark_dirty")

func door_prompt(id: int) -> String:
	match doors[id]["state"]:
		"closed": return "[E] Open the door"
		"open": return "[E] Close the door"
		"locked": return "[E] Break the barricaded door"
	return ""

func use_door(id: int, actor: Node) -> void:           # the player's version: the action first, then the change
	if _busy: return
	_busy = true
	var secs := Actions.play(actor, "open_door")
	await get_tree().create_timer(maxf(secs * 0.6, 0.4)).timeout
	match doors[id]["state"]:
		"closed": open_door(id, (actor as Node3D).global_position)
		"open": close_door(id)
		"locked": break_door(id)
	_busy = false

# Player: the loot action, then the panel.
func search(id: int, actor: Node) -> void:
	if _busy: return
	_busy = true
	var c := list[id]
	var secs := Actions.play(actor, c["hand"] as String)
	c["searched"] = true
	var ui := main.get("inv_ui") as Node
	if ui != null:
		if ui.has_method("search_container"): ui.call("search_container", String(c["name"]).capitalize(), inventory_of(id), maxf(secs * 0.75, 1.2))      # progress bar, then the panel; walking away cancels
		else: ui.call("open_container", String(c["name"]).capitalize(), inventory_of(id))
	await get_tree().create_timer(maxf(secs * 0.75, 1.2)).timeout
	_busy = false

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("interact") and (_near >= 0 or _near_door >= 0) and not _busy:
		var pl := main.get("player") as Node
		if pl == null: return
		if _near_door >= 0: use_door(_near_door, pl)
		else: search(_near, pl)
		get_viewport().set_input_as_handled()

func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0 or main == null: return
	_t = 0.15
	var pl := main.get("player") as Node3D
	var hud := main.get("hud_ui") as Node
	if pl == null or hud == null: return
	var ui := main.get("inv_ui") as Node
	var can := not (pl.get("dead") as bool) and not (main.get("rts") as bool) and not _busy and (ui == null or not (ui.call("is_open") as bool))
	_near = nearest(pl.global_position) if can else -1
	_near_door = nearest_door(pl.global_position) if can else -1
	if _near_door >= 0 and _near >= 0:          # both in reach: the closer one wins
		var pp := pl.global_position
		var dc := Vector2((list[_near]["pos"] as Vector3).x - pp.x, (list[_near]["pos"] as Vector3).z - pp.z).length()
		var dd := Vector2((doors[_near_door]["pos"] as Vector3).x - pp.x, (doors[_near_door]["pos"] as Vector3).z - pp.z).length()
		if dd < dc: _near = -1
		else: _near_door = -1
	if _near_door >= 0:
		hud.call("prompt", door_prompt(_near_door)); _prompting = true
	elif _near >= 0:
		var c := list[_near]
		var empty := (c["searched"] as bool) and inventory_of(_near).slots.is_empty()
		hud.call("prompt", "[E] Search %s%s" % [c["name"], " (empty)" if empty else (" (searched)" if c["searched"] else "")])
		_prompting = true
	elif _prompting:
		hud.call("prompt", ""); _prompting = false
