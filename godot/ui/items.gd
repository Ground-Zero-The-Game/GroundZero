extends RefCounted
# Item table STUB for the UI (backlog E1 replaces it). Data only: the economy thread fills/replaces `TABLE`
# or points `def()` at its own database; the inventory UI only ever calls Items.def(id) and Items.tip(id).
# Fields: capacity (worn packs: {"slots": extra slots, "weight": extra kg}), ammo (weapon items: the ammo item id its box counts as), gun (weapon items: the weapons/*.tres the player holds when it is equipped), name, desc, cat (category), weight (kg per unit), stack (max per slot), equip (slot name or "": weapon/head/body/back), tier (0..4 rarity).
const TABLE := {
	"water": {"name": "Bottle of water", "desc": "Clean enough to drink.", "cat": "food", "weight": 0.5, "stack": 6, "equip": "", "tier": 0},
	"beans": {"name": "Canned beans", "desc": "Dented, still sealed.", "cat": "food", "weight": 0.4, "stack": 8, "equip": "", "tier": 0},
	"bandage": {"name": "Bandage", "desc": "Stops bleeding.", "cat": "meds", "weight": 0.1, "stack": 10, "equip": "", "tier": 0},
	"painkillers": {"name": "Painkillers", "desc": "Dulls the pain for a while.", "cat": "meds", "weight": 0.1, "stack": 10, "equip": "", "tier": 1},
	"sandbag": {"name": "Sandbag", "desc": "Filled and ready to stack.", "cat": "material", "weight": 0.3, "stack": 40, "equip": "", "tier": 0},
	"scrap": {"name": "Scrap metal", "desc": "Currency for crafting and trade.", "cat": "material", "weight": 0.8, "stack": 20, "equip": "", "tier": 0},
	"ammo_762": {"name": "7.62 ammo", "desc": "Rifle rounds, box of 30.", "cat": "ammo", "weight": 0.6, "stack": 10, "equip": "", "tier": 1},
	"rifle": {"name": "Assault rifle", "desc": "Old-world service rifle.", "cat": "weapon", "weight": 3.6, "stack": 1, "equip": "gun", "tier": 2, "gun": "res://weapons/rifle.tres", "ammo": "ammo_762"},
	"pistol": {"name": "Pistol", "desc": "Light sidearm.", "cat": "weapon", "weight": 1.0, "stack": 1, "equip": "sidearm", "tier": 1, "gun": "res://weapons/pistol.tres", "ammo": "ammo_pistol"},
	"shotgun": {"name": "Shotgun", "desc": "Close range, loud.", "cat": "weapon", "weight": 3.2, "stack": 1, "equip": "gun", "tier": 2, "gun": "res://weapons/shotgun.tres", "ammo": "ammo_shotgun"},
	"bat": {"name": "Baseball bat", "desc": "Quiet. Heavy swing.", "cat": "weapon", "weight": 1.0, "stack": 1, "equip": "melee", "tier": 0, "gun": "res://weapons/bat.tres"},
	"smg": {"name": "SMG", "desc": "Fast and thirsty.", "cat": "weapon", "weight": 2.8, "stack": 1, "equip": "gun", "tier": 2, "gun": "res://weapons/smg.tres", "ammo": "ammo_pistol"},
	"bolt_rifle": {"name": "Bolt rifle", "desc": "Slow, long reach.", "cat": "weapon", "weight": 4.2, "stack": 1, "equip": "gun", "tier": 3, "gun": "res://weapons/bolt_rifle.tres", "ammo": "ammo_762"},
	"revolver": {"name": "Revolver", "desc": "Six heavy rounds.", "cat": "weapon", "weight": 1.2, "stack": 1, "equip": "sidearm", "tier": 1, "gun": "res://weapons/revolver.tres", "ammo": "ammo_pistol"},
	"knife": {"name": "Hunting knife", "desc": "Quiet. Short reach.", "cat": "weapon", "weight": 0.3, "stack": 1, "equip": "melee", "tier": 0, "gun": "res://weapons/knife.tres"},
	"machete": {"name": "Machete", "desc": "Quiet. Chops.", "cat": "weapon", "weight": 0.8, "stack": 1, "equip": "melee", "tier": 0, "gun": "res://weapons/machete.tres"},
	"axe": {"name": "Fire axe", "desc": "Quiet. Cleaves two.", "cat": "weapon", "weight": 2.6, "stack": 1, "equip": "melee", "tier": 1, "gun": "res://weapons/axe.tres"},
	"crowbar": {"name": "Crowbar", "desc": "Quiet. Reliable.", "cat": "weapon", "weight": 1.4, "stack": 1, "equip": "melee", "tier": 0, "gun": "res://weapons/crowbar.tres"},
	"hammer": {"name": "Claw hammer", "desc": "Quiet. Light.", "cat": "weapon", "weight": 0.9, "stack": 1, "equip": "melee", "tier": 0, "gun": "res://weapons/hammer.tres"},
	"cleaver": {"name": "Cleaver", "desc": "Quiet. Chops.", "cat": "weapon", "weight": 0.7, "stack": 1, "equip": "melee", "tier": 0, "gun": "res://weapons/cleaver.tres"},
	"baton": {"name": "Baton", "desc": "Quiet. Quick.", "cat": "weapon", "weight": 0.6, "stack": 1, "equip": "melee", "tier": 0, "gun": "res://weapons/baton.tres"},
	"bar": {"name": "Metal bar", "desc": "Quiet. Heavy.", "cat": "weapon", "weight": 2.0, "stack": 1, "equip": "melee", "tier": 0, "gun": "res://weapons/bar.tres"},
	"wrench": {"name": "Pipe wrench", "desc": "Quiet. Heavy.", "cat": "weapon", "weight": 1.6, "stack": 1, "equip": "melee", "tier": 0, "gun": "res://weapons/wrench.tres"},
	"jacket": {"name": "Work jacket", "desc": "Worn canvas. Keeps the cold out.", "cat": "gear", "weight": 1.0, "stack": 1, "equip": "outfit", "tier": 0, "icon": "armor"},
	"cargo_pants": {"name": "Cargo pants", "desc": "Plenty of pockets.", "cat": "gear", "weight": 0.8, "stack": 1, "equip": "pants", "tier": 0, "icon": "armor"},
	"boots": {"name": "Combat boots", "desc": "Good soles for broken glass.", "cat": "gear", "weight": 1.1, "stack": 1, "equip": "boots", "tier": 1},
	"riot_helmet": {"name": "Riot helmet", "desc": "Heavy, visor down.", "cat": "gear", "weight": 1.8, "stack": 1, "equip": "head", "tier": 3, "icon": "helmet"},
	"gasmask": {"name": "Gas mask", "desc": "Filters smoke and spores.", "cat": "gear", "weight": 0.9, "stack": 1, "equip": "head", "tier": 2},
	"riot_armour": {"name": "Riot armour", "desc": "Plates for shoulders and thighs.", "cat": "gear", "weight": 6.0, "stack": 1, "equip": "armor", "tier": 3, "icon": "vest"},
	"big_backpack": {"name": "Large backpack", "desc": "Carries a lot, weighs a lot.", "cat": "gear", "weight": 1.8, "stack": 1, "equip": "back", "tier": 2, "icon": "backpack", "capacity": {"slots": 16, "weight": 25.0}},
	"sheriff_outfit": {"name": "Sheriff's outfit", "desc": "Hat-less, still commanding.", "cat": "gear", "weight": 1.2, "stack": 1, "equip": "outfit", "tier": 1, "icon": "armor"},
	"wanderer_coat": {"name": "Wanderer's coat", "desc": "Long coat, lived in.", "cat": "gear", "weight": 1.5, "stack": 1, "equip": "outfit", "tier": 1, "icon": "armor"},
	"biker_outfit": {"name": "Biker leathers", "desc": "Scuffed leather and denim.", "cat": "gear", "weight": 1.6, "stack": 1, "equip": "outfit", "tier": 1, "icon": "armor"},
	"helmet": {"name": "Combat helmet", "desc": "Takes a hit to the head.", "cat": "gear", "weight": 1.4, "stack": 1, "equip": "head", "tier": 2},
	"vest": {"name": "Plate carrier", "desc": "Soft armour with pouches.", "cat": "gear", "weight": 4.5, "stack": 1, "equip": "armor", "tier": 3},
	"backpack": {"name": "Hiking backpack", "desc": "Carries more.", "cat": "gear", "weight": 1.2, "stack": 1, "equip": "back", "tier": 1, "capacity": {"slots": 8, "weight": 12.0}},
	"ammo_pistol": {"name": "9mm ammo", "desc": "Pistol rounds, box of 15.", "cat": "ammo", "weight": 0.3, "stack": 10, "equip": "", "tier": 1},
	"ammo_shotgun": {"name": "Shotgun shells", "desc": "12 gauge, box of 8.", "cat": "ammo", "weight": 0.5, "stack": 10, "equip": "", "tier": 1},
	"flashlight": {"name": "Flashlight", "desc": "Needs batteries.", "cat": "tool", "weight": 0.4, "stack": 1, "equip": "", "tier": 1},
	"key": {"name": "Key", "desc": "Opens something nearby.", "cat": "tool", "weight": 0.05, "stack": 5, "equip": "", "tier": 2},
	"nails": {"name": "Nails", "desc": "For boarding up windows.", "cat": "material", "weight": 0.2, "stack": 20, "equip": "", "tier": 0},
	"radio": {"name": "Hand radio", "desc": "Needs batteries.", "cat": "tool", "weight": 0.7, "stack": 1, "equip": "", "tier": 1},
}
const TIER_COLORS := [Color(0.8, 0.78, 0.7), Color(0.55, 0.8, 0.45), Color(0.4, 0.65, 0.95), Color(0.75, 0.5, 0.95), Color(0.95, 0.66, 0.26)]
const SLOTS := ["head", "armor", "outfit", "pants", "boots", "back", "gun", "melee", "sidearm"]      # ui/gear_slots.gd lays them out

# Icon file id for an item (ui/art/icons/<id>.png): its own id unless the entry has an "icon" field.
static func icon_id(id: String) -> String: return def(id).get("icon", id) as String

static func def(id: String) -> Dictionary:
	return TABLE.get(id, {"name": id, "desc": "Unknown item.", "cat": "?", "weight": 0.0, "stack": 1, "equip": "", "tier": 0}) as Dictionary

static func tip(id: String, count: int = 1) -> String:
	var d := def(id)
	return "%s\n%s\n%s   %.1f kg each%s" % [d["name"], d["desc"], (d["cat"] as String).capitalize(), d["weight"] as float, ("   x%d = %.1f kg" % [count, (d["weight"] as float) * count]) if count > 1 else ""]

static func color_of(id: String) -> Color:
	return TIER_COLORS[clampi(def(id)["tier"] as int, 0, 4)] as Color
