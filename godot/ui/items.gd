extends RefCounted
# Item table STUB for the UI (backlog E1 replaces it). Data only: the economy thread fills/replaces `TABLE`
# or points `def()` at its own database; the inventory UI only ever calls Items.def(id) and Items.tip(id).
# Fields: ammo (weapon items: the ammo item id its box counts as), gun (weapon items: the weapons/*.tres the player holds when it is equipped), name, desc, cat (category), weight (kg per unit), stack (max per slot), equip (slot name or "": weapon/head/body/back), tier (0..4 rarity).
const TABLE := {
	"water": {"name": "Bottle of water", "desc": "Clean enough to drink.", "cat": "food", "weight": 0.5, "stack": 6, "equip": "", "tier": 0},
	"beans": {"name": "Canned beans", "desc": "Dented, still sealed.", "cat": "food", "weight": 0.4, "stack": 8, "equip": "", "tier": 0},
	"bandage": {"name": "Bandage", "desc": "Stops bleeding.", "cat": "meds", "weight": 0.1, "stack": 10, "equip": "", "tier": 0},
	"painkillers": {"name": "Painkillers", "desc": "Dulls the pain for a while.", "cat": "meds", "weight": 0.1, "stack": 10, "equip": "", "tier": 1},
	"scrap": {"name": "Scrap metal", "desc": "Currency for crafting and trade.", "cat": "material", "weight": 0.8, "stack": 20, "equip": "", "tier": 0},
	"ammo_762": {"name": "7.62 ammo", "desc": "Rifle rounds, box of 30.", "cat": "ammo", "weight": 0.6, "stack": 10, "equip": "", "tier": 1},
	"rifle": {"name": "Assault rifle", "desc": "Old-world service rifle.", "cat": "weapon", "weight": 3.6, "stack": 1, "equip": "weapon", "tier": 2, "gun": "res://weapons/rifle.tres", "ammo": "ammo_762"},
	"pistol": {"name": "Pistol", "desc": "Light sidearm.", "cat": "weapon", "weight": 1.0, "stack": 1, "equip": "weapon", "tier": 1, "gun": "res://weapons/pistol.tres", "ammo": "ammo_pistol"},
	"shotgun": {"name": "Shotgun", "desc": "Close range, loud.", "cat": "weapon", "weight": 3.2, "stack": 1, "equip": "weapon", "tier": 2, "gun": "res://weapons/shotgun.tres", "ammo": "ammo_shotgun"},
	"bat": {"name": "Baseball bat", "desc": "Quiet. Heavy swing.", "cat": "weapon", "weight": 1.0, "stack": 1, "equip": "weapon", "tier": 0},
	"helmet": {"name": "Combat helmet", "desc": "Takes a hit to the head.", "cat": "gear", "weight": 1.4, "stack": 1, "equip": "head", "tier": 2},
	"vest": {"name": "Plate carrier", "desc": "Soft armour with pouches.", "cat": "gear", "weight": 4.5, "stack": 1, "equip": "body", "tier": 3},
	"backpack": {"name": "Hiking backpack", "desc": "Carries more.", "cat": "gear", "weight": 1.2, "stack": 1, "equip": "back", "tier": 1},
	"ammo_pistol": {"name": "9mm ammo", "desc": "Pistol rounds, box of 15.", "cat": "ammo", "weight": 0.3, "stack": 10, "equip": "", "tier": 1},
	"ammo_shotgun": {"name": "Shotgun shells", "desc": "12 gauge, box of 8.", "cat": "ammo", "weight": 0.5, "stack": 10, "equip": "", "tier": 1},
	"flashlight": {"name": "Flashlight", "desc": "Needs batteries.", "cat": "tool", "weight": 0.4, "stack": 1, "equip": "", "tier": 1},
	"key": {"name": "Key", "desc": "Opens something nearby.", "cat": "tool", "weight": 0.05, "stack": 5, "equip": "", "tier": 2},
	"nails": {"name": "Nails", "desc": "For boarding up windows.", "cat": "material", "weight": 0.2, "stack": 20, "equip": "", "tier": 0},
	"radio": {"name": "Hand radio", "desc": "Needs batteries.", "cat": "tool", "weight": 0.7, "stack": 1, "equip": "", "tier": 1},
}
const TIER_COLORS := [Color(0.8, 0.78, 0.7), Color(0.55, 0.8, 0.45), Color(0.4, 0.65, 0.95), Color(0.75, 0.5, 0.95), Color(0.95, 0.66, 0.26)]
const SLOTS := ["weapon", "head", "body", "back"]

# Icon file id for an item (ui/art/icons/<id>.png): its own id unless the entry has an "icon" field.
static func icon_id(id: String) -> String: return def(id).get("icon", id) as String

static func def(id: String) -> Dictionary:
	return TABLE.get(id, {"name": id, "desc": "Unknown item.", "cat": "?", "weight": 0.0, "stack": 1, "equip": "", "tier": 0}) as Dictionary

static func tip(id: String, count: int = 1) -> String:
	var d := def(id)
	return "%s\n%s\n%s   %.1f kg each%s" % [d["name"], d["desc"], (d["cat"] as String).capitalize(), d["weight"] as float, ("   x%d = %.1f kg" % [count, (d["weight"] as float) * count]) if count > 1 else ""]

static func color_of(id: String) -> Color:
	return TIER_COLORS[clampi(def(id)["tier"] as int, 0, 4)] as Color
