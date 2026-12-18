extends Node3D
# Furnished interiors (I1). Synty ships a hand-dressed furniture layout for each building type
# (Demo_Building_Interior_Dressing, art key "city.dressing"). For every city building that has one, the
# furniture is copied in at the building's own transform, solid (the props carry their colliders), drawn
# as MultiMeshes (world/batch.gd), and switched off when the player is far away, so interiors cost
# nothing from a distance (farther on High, nearer on Low). Every piece is tagged with a room type,
# and pieces are grouped into rooms: `rooms` is the data the loot system (I2) reads.
const Art := preload("res://core/art.gd")
const Batch := preload("res://world/batch.gd")
const RANGE := [40.0, 60.0, 90.0]          # draw interiors within this many metres of the player: Low, Medium, High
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
		_collect(String(b.name), key, g, holder)
		Batch.run(holder, holder)
	d.free()
	return buildings.size()

func _collect(bname: String, key: String, g: Node3D, holder: Node3D) -> void:
	var lo := Vector3(1e9, 1e9, 1e9); var hi := -lo
	var cells := {}
	for c in g.get_children():
		if not (c is Node3D): continue
		var p := (c as Node3D).global_position
		lo = lo.min(p); hi = hi.max(p)
		var tag := tag_of(String(c.name))
		c.set_meta("room", tag)
		var ck := "%s|%d|%d|%d" % [tag, floori(p.x / ROOM_CELL), floori(p.z / ROOM_CELL), floori(p.y / 3.0)]
		if not cells.has(ck): cells[ck] = {"tag": tag, "sum": Vector3.ZERO, "lo": Vector3(1e9, 1e9, 1e9), "hi": Vector3(-1e9, -1e9, -1e9), "items": [] as Array[String]}
		var cd: Dictionary = cells[ck]
		cd["sum"] = (cd["sum"] as Vector3) + p; cd["lo"] = (cd["lo"] as Vector3).min(p); cd["hi"] = (cd["hi"] as Vector3).max(p); (cd["items"] as Array[String]).append(String(c.name))
	if lo.x > 1e8: return
	var center := (lo + hi) * 0.5
	buildings.append({"name": bname, "kind": kind_of(key), "center": center, "radius": maxf((hi - lo).x, (hi - lo).z) * 0.5 + 6.0, "node": holder})
	for ck in cells:
		var cd: Dictionary = cells[ck]; var n := (cd["items"] as Array).size()
		rooms.append({"building": bname, "kind": kind_of(key), "tag": cd["tag"], "center": (cd["sum"] as Vector3) / n,
			"radius": maxf(((cd["hi"] as Vector3) - (cd["lo"] as Vector3)).length() * 0.5, 1.5), "items": cd["items"]})

# The room whose furniture is nearest to `p` within `within` metres, or {} (for loot tables).
func room_at(p: Vector3, within: float = 5.0) -> Dictionary:
	var best := {}; var bd := within
	for r in rooms:
		var d := (r["center"] as Vector3).distance_to(p) - (r["radius"] as float) * 0.5
		if d < bd: bd = d; best = r
	return best

func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0 or main == null: return
	_t = 0.5
	var pl := main.get("player") as Node3D
	if pl == null: return
	var pm := main.get("pause_menu") as Node
	if pm != null and pm.get("quality") != null: quality = clampi(pm.get("quality") as int, 0, 2)
	var p := pl.global_position; var rng := RANGE[quality] as float
	for b in buildings:
		var c := b["center"] as Vector3
		(b["node"] as Node3D).visible = Vector2(c.x - p.x, c.z - p.z).length() < rng + (b["radius"] as float)
