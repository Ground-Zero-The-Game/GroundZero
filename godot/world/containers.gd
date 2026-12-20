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
const MAX_DY := 1.6           # and at most this far above/below (another floor does not count)
# Furniture name fragment -> the loot action's hand height (Actions.T). First match wins; no match = not a container.
const KINDS := [
	["Freezer", "loot_low"], ["Fridge", "loot_mid"], ["Dresser", "loot_low"], ["Drawer", "loot_low"], ["KitchenCabinet", "loot_mid"], ["Cupboard", "loot_mid"],
	["Cabinet", "loot_mid"], ["Locker", "loot_high"], ["Bookshelf", "loot_high"], ["Medical_Shelf", "loot_high"], ["WorkShelf", "loot_mid"], ["Shop_Shelf", "loot_mid"],
	["ShopShelf", "loot_mid"], ["ShopFridge", "loot_mid"], ["Shelf", "loot_mid"], ["Crate_Open", "loot_low"], ["Crate", "loot_low"], ["Luggage", "loot_low"], ["Suitcase", "loot_low"],
	["MedicalBox", "loot_low"], ["Ammo_Box", "loot_low"], ["Briefcase", "loot_low"], ["CardboardBox", "loot_low"], ["Desk", "loot_mid"], ["SupplyPile", "loot_low"],
]
# Loot by room tag: item id -> weight. Item tiers (ui/items.gd) are filtered by the building tier: low 0-1, mid 0-2, high 0-3.
const LOOT := {
	"kitchen": {"water": 5, "beans": 6, "scrap": 1}, "dining": {"water": 4, "beans": 3},
	"bedroom": {"bandage": 3, "painkillers": 2, "backpack": 0.4, "bat": 0.4, "scrap": 1}, "living": {"radio": 0.5, "scrap": 2, "bandage": 1},
	"bathroom": {"bandage": 5, "painkillers": 4}, "medical": {"bandage": 6, "painkillers": 5, "water": 1},
	"shop": {"water": 4, "beans": 4, "scrap": 2, "bandage": 1}, "office": {"radio": 0.6, "scrap": 3, "bandage": 1, "water": 1},
	"workshop": {"scrap": 6, "bat": 0.6, "ammo_762": 1}, "warehouse": {"scrap": 5, "ammo_762": 2, "beans": 2, "water": 2, "helmet": 0.5},
	"storage": {"scrap": 3, "beans": 2, "water": 2, "bandage": 1}, "church": {"bandage": 2, "water": 1},
	"armory": {"ammo_762": 6, "pistol": 1, "rifle": 0.6, "shotgun": 0.6, "vest": 0.5, "helmet": 0.6, "bandage": 1}, "misc": {"scrap": 3, "beans": 1, "water": 1},
	"body": {"bandage": 2, "ammo_762": 1.5, "scrap": 2, "water": 1, "painkillers": 1},
}
const TIER_MAX := {"low": 1, "mid": 2, "high": 3}
const EMPTY_CHANCE := 0.22

var list: Array[Dictionary] = []                   # every container record
var doors: Array[Dictionary] = []                  # barricaded doors: {id, node, pos, broken}; E breaks one open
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
			for c in g.get_children():
				if not (c is Node3D) or not c.has_meta("room"): continue
				var hand := _hand(String(c.name))
				if hand == "": continue
				list.append({"id": list.size(), "kind": "furniture", "name": _label(String(c.name)), "pos": (c as Node3D).global_position, "building": b["name"],
					"tag": c.get_meta("room"), "tier": b["tier"], "hand": hand, "searched": false})
	for d in city.get_node("Buildings").get_children():
		if String(d.name).begins_with("SM_Bld_Door_Barricaded") and d is Node3D:
			doors.append({"id": doors.size(), "node": d, "pos": (d as Node3D).global_position, "broken": false})
	var bodies := city.get_node_or_null("DeadBodies")
	if bodies != null:
		for n in bodies.get_children():
			if n is Node3D: list.append({"id": list.size(), "kind": "body", "name": "body", "pos": (n as Node3D).global_position, "building": "", "tag": "body", "tier": "mid", "hand": "search_body", "searched": false})
	return list.size()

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
	var rng := RandomNumberGenerator.new(); rng.seed = hash("%d|%s" % [id, c["name"]])
	var table: Dictionary = (LOOT.get(c["tag"], LOOT["misc"]) as Dictionary).duplicate()
	var tmax := TIER_MAX.get(c["tier"], 1) as int
	for k: String in table.keys():
		if not Items.TABLE.has(k) or (Items.TABLE[k]["tier"] as int) > tmax or (table[k] as float) <= 0.0: table.erase(k)
	var ammo_t: Resource = load("res://weapons/ammo.tres")            # ammo is scarce: weights from weapons/ammo.tres, none on zombie bodies
	for k: String in table.keys():
		if ammo_t.call("has_type", k):
			if c["tag"] == "body" and not (ammo_t.call("zombie_drop", k) as bool): table.erase(k)
			else: table[k] = (table[k] as float) * (ammo_t.call("spawn_weight", k) as float)
	if not table.is_empty() and rng.randf() > EMPTY_CHANCE:
		for roll in rng.randi_range(1, 3):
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

# --- barricaded doors: breaking one removes its mesh and collider and asks the navmesh to bake again ---
func nearest_door(from: Vector3, r: float = REACH + 0.4) -> int:
	var best := -1; var bd := r
	for d in doors:
		if d["broken"] as bool: continue
		var p := d["pos"] as Vector3
		if absf(p.y - from.y) > MAX_DY: continue
		var dd := Vector2(p.x - from.x, p.z - from.z).length()
		if dd < bd: bd = dd; best = d["id"] as int
	return best

func break_door(id: int) -> void:
	var d := doors[id]
	if d["broken"] as bool: return
	d["broken"] = true
	var n := d["node"] as Node3D
	n.visible = false
	for c in n.find_children("*", "CollisionObject3D", true, false):
		(c as CollisionObject3D).collision_layer = 0; (c as CollisionObject3D).collision_mask = 0
	var nav: Node = main.get("level").get("nav")
	if nav != null: nav.call("mark_dirty")

func break_with(id: int, actor: Node) -> void:        # the player's version: the action first
	if _busy: return
	_busy = true
	var secs := Actions.play(actor, "open_door")
	await get_tree().create_timer(maxf(secs * 0.8, 0.5)).timeout
	break_door(id); _busy = false

# Player: the loot action, then the panel.
func search(id: int, actor: Node) -> void:
	if _busy: return
	_busy = true
	var c := list[id]
	var secs := Actions.play(actor, c["hand"] as String)
	await get_tree().create_timer(maxf(secs * 0.55, 0.3)).timeout
	c["searched"] = true
	_busy = false
	var ui := main.get("inv_ui") as Node
	if ui != null: ui.call("open_container", String(c["name"]).capitalize(), inventory_of(id))

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("interact") and (_near >= 0 or _near_door >= 0) and not _busy:
		var pl := main.get("player") as Node
		if pl == null: return
		if _near_door >= 0: break_with(_near_door, pl)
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
		hud.call("prompt", "[E] Break the barricaded door"); _prompting = true
	elif _near >= 0:
		var c := list[_near]
		var empty := (c["searched"] as bool) and inventory_of(_near).slots.is_empty()
		hud.call("prompt", "[E] Search %s%s" % [c["name"], " (empty)" if empty else (" (searched)" if c["searched"] else "")])
		_prompting = true
	elif _prompting:
		hud.call("prompt", ""); _prompting = false
