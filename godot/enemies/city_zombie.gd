extends RefCounted
# City Zombies (Synty POLYGON City Zombies) on the Apocalypse zombie rig, so the baked animation library, the arm IK,
# the hit zones and every other zombie system work unchanged.
# The City FBX skeleton has the same body proportions (bone positions match) but Unreal-style bone names and bone axes.
# So: take the Apocalypse rig (bones only, no meshes), and re-skin the City mesh onto it by bone NAME with bind poses
# built from the rig's own rest pose. One shared mesh, skin and material per outfit: nothing is loaded per zombie.
# Art keys: chr.zombie.city.<file stem lower case without SK_Zombie_>, e.g. chr.zombie.city.businessman_male_01.
const DIR := "res://CityZombies/FBX/Characters/"
const TEX := "res://CityZombies/Textures/"
const RIG_KEY := "chr.zombie.0"            # the Apocalypse zombie whose skeleton is the rig
# The outfits that spawn in the mix (12 varied ones); any other file in DIR also works by its key.
const MIX := ["businessman_male_01", "paramedic_female_01", "riotcop_male_01", "hotdogsuit_male_01", "schoolgirl_female_01",
	"roadworker_male_01", "footballer_male_01", "tourist_male_01", "prisoner_male_01", "grandma_female_01", "police_male_01", "military_male_01"]
const TEXTURES := ["PolygonZombie_Texture_01_A.png"]   # the colour variants live in Textures/Alts (02-04); add them here to vary skin and clothes

static var _rig: PackedScene
static var _outfits := {}                  # stem -> {"mesh": Mesh, "skin": Skin}
static var _mats := {}                     # texture file -> StandardMaterial3D

# Unreal-style City bone name -> Polygon rig bone name.
static func rig_name(n: String) -> String:
	var map := {"Pelvis": "Hips", "spine_01": "Spine_01", "spine_02": "Spine_02", "spine_03": "Spine_03", "neck_01": "Neck",
		"head": "Head", "eyes": "Eyes", "eyebrows": "Eyebrows", "jaw": "Jaw"}
	if map.has(n): return map[n] as String
	var low := n.to_lower()
	var side := "_L" if low.ends_with("_l") else ("_R" if low.ends_with("_r") else "")
	var core := low.substr(0, low.length() - 2) if side != "" else low
	var parts := {"clavicle": "Clavicle", "upperarm": "Shoulder", "lowerarm": "Elbow", "hand": "Hand", "thigh": "UpperLeg",
		"calf": "LowerLeg", "foot": "Ankle", "ball": "Ball", "toes": "Toes"}
	if parts.has(core): return (parts[core] as String) + side
	for f: String in ["thumb", "indexfinger", "finger"]:                  # thumb_01_l -> Thumb_01_L, indexFinger_02_r -> IndexFinger_02_R
		if core.begins_with(f + "_"):
			return {"thumb": "Thumb", "indexfinger": "IndexFinger", "finger": "Finger"}[f] + core.substr(f.length()) + side
	return ""

# Every outfit in the pack (file stems after SK_Zombie_). A fixed list, not a directory listing: in an exported build the
# folder holds .remap files, not .fbx files, so listing it finds nothing (that made every City zombie invisible once).
const ALL := ["Bellboy_Male_01", "Biker_Male_01", "BioHazardSuit_Male_01", "Bride_Female_01", "BusinessShirt_Male_01", "Business_Female_01",
	"Businessman_Male_01", "Cheerleader_Female_01", "Clown_Male_01", "Coat_Female_01", "Daughter_Female_01", "Diver_Male_01",
	"FastfoodWorker_Male_01", "Father_Male_01", "Father_Male_02", "Firefighter_Male_01", "Footballer_Male_01", "GamerGirl_Female_01",
	"Gangster_Male_01", "Grandma_Female_01", "Grandpa_Male_01", "Hipster_Female_01", "Hipster_Male_01", "Hobo_Male_01", "Hoodie_Male_01",
	"HotDogSuit_Male_01", "Jacket_Female_01", "Jacket_Male_01", "Jock_Male_01", "Military_Male_01", "Mother_Female_01", "Mother_Female_02",
	"Paramedic_Female_01", "Patient_Female_01", "Police_Female_01", "Police_Male_01", "Prisoner_Male_01", "Punk_Female_01", "Punk_Male_01",
	"RiotCop_Male_01", "Roadworker_Male_01", "SchoolBoy_Male_01", "SchoolGirl_Female_01", "ShopKeeper_Female_01", "ShopKeeper_Male_01",
	"Son_Male_01", "SummerGirl_Female_01", "Tourist_Male_01", "Underwear_Female_01", "Underwear_Male_01"]

static func stems() -> PackedStringArray:
	var out := PackedStringArray()
	for n: String in ALL: out.append(n.to_lower())
	return out

static func _file(stem: String) -> String:
	for n: String in ALL:
		if n.to_lower() == stem:
			var path := DIR + "SK_Zombie_" + n + ".fbx"
			return path if ResourceLoader.exists(path) else ""             # exists() follows the export remap
	return ""

# The Apocalypse zombie without any mesh: just the rig (skeleton, nothing to draw).
static func _rig_scene(art: GDScript) -> PackedScene:
	if _rig != null: return _rig
	var v := art.call("visual", RIG_KEY) as Node3D
	for mi in v.find_children("*", "MeshInstance3D", true, false):
		mi.get_parent().remove_child(mi); mi.free()
	_pack_owner(v, v)
	_rig = PackedScene.new(); _rig.pack(v); v.free()
	return _rig

static func _pack_owner(n: Node, root: Node) -> void:
	for c in n.get_children():
		c.owner = root; _pack_owner(c, root)

static func _outfit(stem: String, sk: Skeleton3D) -> Dictionary:
	if _outfits.has(stem): return _outfits[stem] as Dictionary
	var path := _file(stem)
	if path == "": return {}
	var src := (load(path) as PackedScene).instantiate()
	var smi := src.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var ssk := src.find_child("Skeleton3D", true, false) as Skeleton3D
	var skin := Skin.new()
	for i in smi.skin.get_bind_count():
		var bn := smi.skin.get_bind_name(i)
		if bn == "": bn = ssk.get_bone_name(smi.skin.get_bind_bone(i))
		var rn := rig_name(bn)
		var idx := sk.find_bone(rn)
		if idx < 0: idx = sk.find_bone("Hips")                              # an unmapped (IK helper) bone carries no weights: park it on the hips
		skin.add_named_bind(sk.get_bone_name(idx), sk.get_bone_global_rest(idx).affine_inverse())
	var d := {"mesh": smi.mesh, "skin": skin}
	_outfits[stem] = d
	src.free()
	return d

static func _material(file: String) -> StandardMaterial3D:
	if _mats.has(file): return _mats[file] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(TEX + file) as Texture2D
	m.roughness = 0.9; m.metallic = 0.0
	_mats[file] = m
	return m

# A visual for `stem` shaped like any Apocalypse zombie visual: Node3D > ... > Skeleton3D > MeshInstance3D.
static func build(art: GDScript, stem: String) -> Node3D:
	var root := _rig_scene(art).instantiate() as Node3D
	var sk := root.find_child("Skeleton3D", true, false) as Skeleton3D
	var o := _outfit(stem, sk)
	if o.is_empty():                                                          # the outfit did not load: never spawn a zombie with no body
		push_error("City zombie %s did not load; using a plain zombie" % stem)
		root.free()
		return art.call("visual", RIG_KEY) as Node3D
	var mi := MeshInstance3D.new(); mi.name = "City_" + stem
	mi.mesh = o["mesh"] as Mesh; mi.skin = o["skin"] as Skin
	mi.material_override = _material(TEXTURES[0])
	sk.add_child(mi); mi.skeleton = NodePath("..")
	return root
