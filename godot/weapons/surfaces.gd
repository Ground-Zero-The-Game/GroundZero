extends RefCounted
# What a bullet hit, and what flies off it. The surface is worked out from the names of the hit body
# and its parents (Synty prefabs are named by what they are); the recipes below are plain data.
const KEYWORDS := [      # first match wins
	["flesh", ["deadbody", "corpse"]],
	["dirt", ["dirt", "grass", "beach", "sand", "mud", "hedge", "bush", "plant"]],
	["cloth", ["tent", "tarp", "sunshade", "mattress", "sofa", "couch", "bag"]],
	["wood", ["tree", "wood", "crate", "pallet", "plank", "barricade", "door", "log", "house", "bench", "table", "shelter"]],
	["metal", ["veh", "car", "truck", "container", "fence", "pylon", "tower", "tank", "barrel", "dumpster", "sign", "pole", "crane",
		"walkway", "pipe", "metal", "gaspump", "billboard", "trailer", "generator", "gate", "quarantine", "industrial"]],
]
const DEFAULT := "concrete"
# sparks: count; chips: [mesh, count, size, colour]; dust: [size, colour] (size 0 = none); hole: mark size in metres
const RECIPES := {
	"concrete": {"sparks": 2, "chips": ["FX_Shard_Rock_Small_01", 4, 0.4, Color(0.55, 0.53, 0.5)], "dust": [0.55, Color(0.78, 0.76, 0.72)], "hole": 0.05},
	"metal": {"sparks": 9, "chips": ["", 0, 0.0, Color.BLACK], "dust": [0.2, Color(0.5, 0.5, 0.5)], "hole": 0.03, "glint": true},
	"wood": {"sparks": 0, "chips": ["FX_WoodChip_01", 6, 0.12, Color(0.62, 0.47, 0.28)], "dust": [0.3, Color(0.72, 0.62, 0.48)], "hole": 0.035},
	"dirt": {"sparks": 0, "chips": ["FX_Shard_Rock_Small_01", 3, 0.25, Color(0.33, 0.26, 0.18)], "dust": [0.75, Color(0.55, 0.45, 0.33)], "hole": 0.0},
	"cloth": {"sparks": 0, "chips": ["", 0, 0.0, Color.BLACK], "dust": [0.3, Color(0.8, 0.8, 0.78)], "hole": 0.03},
	"flesh": {"sparks": 0, "chips": ["SM_GoreChunk_01", 5, 0.45, Color(0.45, 0.03, 0.03)], "dust": [0.0, Color.BLACK], "hole": 0.0},
}
static var _seen := {}

static func kind(collider: Object) -> String:
	if collider == null: return DEFAULT
	if collider.has_method("hit"): return "flesh"
	var id := collider.get_instance_id()
	if _seen.has(id): return _seen[id]
	var k := DEFAULT
	var n := collider as Node
	if n != null:
		if n is CollisionObject3D and ((n as CollisionObject3D).collision_layer & 16) != 0: k = "dirt"   # the fallback ground
		else:
			var names := ""
			for up in 3:
				if n == null: break
				names += str(n.name).to_lower() + " "; n = n.get_parent()
			k = from_name(names)
	if _seen.size() > 4000: _seen.clear()
	_seen[id] = k
	return k

static func from_name(names: String) -> String:
	for row: Array in KEYWORDS:
		for w: String in row[1]:
			if names.contains(w): return row[0]
	return DEFAULT
