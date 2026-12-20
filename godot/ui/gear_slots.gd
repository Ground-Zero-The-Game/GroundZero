extends RefCounted
# Gear screen data: slot ids (same as Items.SLOTS), their labels, the faint icon shown when empty, and which side of the figure they sit on.
# One file to change when slots are added. Items name their slot in ui/items.gd ("equip": "<slot id>").
const SLOTS := {
	"head": {"label": "Helmet", "ghost": "helmet", "side": "left"},
	"armor": {"label": "Armour", "ghost": "vest", "side": "left"},
	"outfit": {"label": "Outfit", "ghost": "armor", "side": "left"},
	"pants": {"label": "Pants", "ghost": "armor", "side": "left"},
	"boots": {"label": "Boots", "ghost": "boots", "side": "left"},
	"back": {"label": "Backpack", "ghost": "backpack", "side": "right"},
	"gun": {"label": "Gun", "ghost": "cls_rifle", "side": "right"},
	"melee": {"label": "Melee", "ghost": "cls_melee", "side": "right"},
	"sidearm": {"label": "Sidearm", "ghost": "cls_pistol", "side": "right"},
}
const LEFT := ["head", "armor", "outfit", "pants", "boots"]
const RIGHT := ["back", "gun", "melee", "sidearm"]
