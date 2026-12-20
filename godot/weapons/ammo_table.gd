extends Resource
# Ammo as the scarce resource (backlog E-ammo). One row per ammo type; every number lives in weapons/ammo.tres.
#   rounds      rounds in one box (the inventory item `id` is one box)
#   start       boxes in the player's starting kit
#   weight      how likely it is in loot, as a multiplier on the loot tables' own numbers (world/containers.gd)
#   value       trade value of a box in scrap (ammo is the currency: economy/markets read this)
#   zombie_drop false: zombie bodies carry none (the "body" loot table drops it)
@export var rows: Dictionary = {}
@export var loot_scale: float = 1.0          # one knob for all ammo: multiplies every row's weight

static var _t: Resource

static func table() -> Resource:
	if _t == null: _t = load("res://weapons/ammo.tres")
	return _t

func has_type(id: String) -> bool: return rows.has(id)
func rounds(id: String) -> int: return (rows.get(id, {}) as Dictionary).get("rounds", 0) as int
func value(id: String) -> float: return (rows.get(id, {}) as Dictionary).get("value", 0.0) as float
func spawn_weight(id: String) -> float: return (rows.get(id, {}) as Dictionary).get("weight", 1.0) as float * loot_scale
func zombie_drop(id: String) -> bool: return (rows.get(id, {}) as Dictionary).get("zombie_drop", false) as bool

# [[item id, boxes], ...] for the starting inventory (types with start 0 are left out).
func start_kit() -> Array:
	var kit: Array = []
	for id: String in rows.keys():
		var n := (rows[id] as Dictionary).get("start", 0) as int
		if n > 0: kit.append([id, n])
	return kit
