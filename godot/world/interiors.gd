extends Node3D
# Furnished interiors (I1). Synty ships a hand-dressed furniture layout for each building type
# (Demo_Building_Interior_Dressing, art key "city.dressing"). For every city building that has one, the
# furniture is copied in at the building's own transform, solid (the props carry their colliders), drawn
# as MultiMeshes (world/batch.gd), and switched off when the player is far away, so interiors cost
# nothing from a distance (farther on High, nearer on Low). Every piece is tagged with a room type,
# and pieces are grouped into rooms: `rooms` is the data the loot system (I2) reads.
const Art := preload("res://core/art.gd")
const Batch := preload("res://world/batch.gd")
const RANGE := [10.0, 14.0, 25.0]          # draw interiors within this many metres of the player (plus the building radius): Low, Medium, High
const ROOM_CELL := 6.0                     # furniture of the same type within this grid cell makes one room
# First match wins: [room tag, name fragments of the furniture].
const TAGS := [
	["church", ["Church", "Crucifix", "Cross", "Altar"]],
	["bathroom", ["Bathroom", "Bathtub", "Toilet", "Shower"]],
	["medical", ["Medical", "Hospital", "Gurney", "WheelChair", "IVStand", "HealthKit"]],
	["kitchen", ["Kitchen", "Oven", "Fridge", "Freezer", "Pan", "Cupboard", "WaterCooler", "Microwave"]],
	["bedroom", ["Bed", "Dresser", "BabyCot", "Wardrobe", "Curtain"]],
	["shop", ["Shop", "Checkout", "Counter", "Mannequin", "ShoppingCart", "Till"]],
	["dining", ["Cafe", "Diner", "Dining", "Stool", "Booth", "BeerCup", "Keg"]],
	["living", ["Couch", "Chair_Soft", "CoffeeTable", "Television", "Rug", "Piano", "Gramophone", "Radio", "Bookshelf", "Lamp"]],
	["workshop", ["WorkShelf", "Anvil", "Generator", "Drill", "CarBattery", "Pallet", "Slatbox", "Chemical", "Barrel", "Tyre", "Tire", "Toolbox", "Ladder", "Pipe"]],
	["office", ["Desk", "Papers", "Seat", "PowerBoxes", "Computer", "Blackboard", "Fan"]],
	["storage", ["CardboardBox", "Crate", "SupplyPile", "Luggage", "Shelf", "Shelves"]],
]
const DEFAULT_TAG := "misc"

var rooms: Array[Dictionary] = []          # {building, tag, center (world), radius, items: Array[String]}
var buildings: Array[Dictionary] = []      # {name, kind, center, radius, node}
var quality: int = 2                       # 0 Low .. 2 High, read from the pause menu
var _t: float = 0.0
var main: Node

# Loot tier of a building kind (I2 scales its tables by this): warehouses and industrial halls hold the good stuff.
const TIER := {"warehouse": "high", "industrial": "high", "autorepair": "mid", "market": "mid", "commercial": "mid", "highrise": "mid", "church": "low"}
const ARMORY_ITEMS := ["Ammo", "Briefcase", "Flaregun", "MedicalBox", "Weapon", "Gun", "Rifle", "Mission"]
const WAREHOUSE_KINDS := ["warehouse", "industrial"]

static func tier_of(kind: String) -> String: return TIER.get(kind, "low") as String

# Room tag of one piece of furniture; in warehouses and industrial halls, supplies become "warehouse"
# rooms and ammo/medical/briefcase pieces an "armory" (high-tier loot).
static func tag_in(item: String, kind: String) -> String:
	var t := tag_of(item)
	if kind in WAREHOUSE_KINDS:
		for f: String in ARMORY_ITEMS:
			if item.contains(f): return "armory"
		if t == "storage" or t == "workshop" or t == DEFAULT_TAG: return "warehouse"
	return t

static func tag_of(item: String) -> String:
	for row: Array in TAGS:
		for frag: String in row[1]:
			if item.contains(frag): return row[0] as String
	return DEFAULT_TAG

# Building prefab name -> its kind, for tables of what a building holds (I2 loot tiers).
static func kind_of(bld: String) -> String:
	for k: String in ["House", "Apartment", "Motel", "Church", "Cafe", "Diner", "Market", "Shop", "Commercial", "AutoRepair", "Industrial", "Warehouse", "HighRise", "Lighthouse"]:
		if bld.contains("_" + k): return k.to_lower()
	return "other"

func build(city: Node, main_node: Node) -> int:
	main = main_node
	var d := (Art.scene("city.dressing")).instantiate()
	var groups := {}
	for g in d.get_children():
		if String(g.name).begins_with("Interior_Dressing_"): groups[String(g.name).trim_prefix("Interior_Dressing_")] = g
	for b in city.get_node("Buildings").get_children():
		var key := String(b.name); var i := key.find(" (")
		if i > 0: key = key.substr(0, i)
		if not groups.has(key) or not (b is Node3D): continue
		var holder := Node3D.new(); holder.name = "Interior_" + String(b.name); add_child(holder)
		var g := (groups[key] as Node).duplicate() as Node3D
		holder.add_child(g); g.global_transform = (b as Node3D).global_transform      # holder stays at the origin: the multimeshes use world transforms
		for shell in g.get_children():                                                 # the dressing scene carries a second copy of the building itself: it is drawn by the city's own node already (and the RTS roof fade needs exactly one)
			if String(shell.name).begins_with("SM_Bld_") and not String(shell.name).contains("Door"): shell.queue_free()
		_collect(String(b.name), key, g, holder)
		Batch.run(holder, holder)
		for gi in holder.find_children("*", "GeometryInstance3D", true, false):      # furniture indoors needs no shadow of its own: it halves the cost of a lit interior
			(gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	d.free()
	return buildings.size()

func _collect(bname: String, key: String, g: Node3D, holder: Node3D) -> void:
	if kind_of(key) in WAREHOUSE_KINDS: _stock_armory(g, key)
	var lo := Vector3(1e9, 1e9, 1e9); var hi := -lo
	var cells := {}
	for c in g.get_children():
		if not (c is Node3D): continue
		var p := (c as Node3D).global_position
		lo = lo.min(p); hi = hi.max(p)
		var tag := tag_in(String(c.name), kind_of(key))
		c.set_meta("room", tag)
		var ck := "%s|%d|%d|%d" % [tag, floori(p.x / ROOM_CELL), floori(p.z / ROOM_CELL), floori(p.y / 3.0)]
		if not cells.has(ck): cells[ck] = {"tag": tag, "sum": Vector3.ZERO, "lo": Vector3(1e9, 1e9, 1e9), "hi": Vector3(-1e9, -1e9, -1e9), "items": [] as Array[String]}
		var cd: Dictionary = cells[ck]
		cd["sum"] = (cd["sum"] as Vector3) + p; cd["lo"] = (cd["lo"] as Vector3).min(p); cd["hi"] = (cd["hi"] as Vector3).max(p); (cd["items"] as Array[String]).append(String(c.name))
	if lo.x > 1e8: return
	var center := (lo + hi) * 0.5
	buildings.append({"name": bname, "kind": kind_of(key), "tier": tier_of(kind_of(key)), "center": center, "radius": maxf((hi - lo).x, (hi - lo).z) * 0.5 + 6.0, "node": holder})
	for ck in cells:
		var cd: Dictionary = cells[ck]; var n := (cd["items"] as Array).size()
		rooms.append({"building": bname, "kind": kind_of(key), "tier": tier_of(kind_of(key)), "tag": cd["tag"], "center": (cd["sum"] as Vector3) / n,
			"radius": maxf(((cd["hi"] as Vector3) - (cd["lo"] as Vector3)).length() * 0.5, 1.5), "items": cd["items"]})

# Warehouses and industrial halls get an armory corner: ammo boxes, medical boxes and briefcases set beside
# some of their existing crates and shelves (the Synty dressing has none), tagged "armory" like the rest.
const ARMORY_PROPS := ["SM_Prop_Ammo_Box_01", "SM_Prop_Ammo_Box_Open_01", "SM_Prop_Ammo_Box_Belt_01", "SM_Prop_MedicalBox_01", "SM_Prop_Briefcase_Flaregun_01"]
func _stock_armory(g: Node3D, key: String) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = hash(key) + g.get_child_count()
	var hosts: Array[Node3D] = []
	for c in g.get_children():
		if c is Node3D and tag_in(String(c.name), "warehouse") == "warehouse": hosts.append(c as Node3D)
	var n := mini(8, hosts.size())
	for i in n:
		var h := hosts[rng.randi() % hosts.size()]
		var path := "res://Assets/Synty/PolygonApocalypse/Prefabs/Props/" + (ARMORY_PROPS[rng.randi() % ARMORY_PROPS.size()] as String) + ".tscn"
		if not ResourceLoader.exists(path): continue
		var a := rng.randf() * TAU
		var node := (load(path) as PackedScene).instantiate() as Node3D
		g.add_child(node); node.global_position = h.global_position + Vector3(cos(a), 0.0, sin(a)) * 1.0; node.rotation.y = rng.randf() * TAU
		node.set_meta("room", "armory")

# The room whose furniture is nearest to `p` within `within` metres, or {} (for loot tables).
func room_at(p: Vector3, within: float = 5.0) -> Dictionary:
	var best := {}; var bd := within
	for r in rooms:
		var d := (r["center"] as Vector3).distance_to(p) - (r["radius"] as float) * 0.5
		if d < bd: bd = d; best = r
	return best

# Pre-warm: for the first 90 frames after the build every interior stays visible, so each furniture material and
# MultiMesh variant is drawn (and its pipeline compiled) once behind the load screen, not the first time the player
# walks up to a building. Then the distance rule takes over.
const PREWARM_FRAMES := 90
var _frames := 0

func _process(dt: float) -> void:
	_frames += 1
	if _frames < PREWARM_FRAMES: return
	_t -= dt
	if _t > 0.0 or main == null: return
	_t = 0.5
	var pl := main.get("player") as Node3D
	if pl == null: return
	var pm := main.get("pause_menu") as Node
	if pm != null and pm.get("quality") != null: quality = clampi(pm.get("quality") as int, 0, 2)
	var p := pl.global_position; var rng := RANGE[quality] as float
	var flips := 0
	for b in buildings:                           # at most a few buildings switch per tick, so no frame pays for a whole street at once
		var c := b["center"] as Vector3
		var want := Vector2(c.x - p.x, c.z - p.z).length() < rng + (b["radius"] as float)
		var nd := b["node"] as Node3D
		if nd.visible != want and flips < 4: nd.visible = want; flips += 1
