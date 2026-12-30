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
# Look pools (data): MIX is the default pool, grounded civilians and workers only (user, Dec 21: "I like realism").
# Comic or odd looks never spawn in the default pool: ZONE_POOLS lists them by name, for map zones that ask for them (sparingly).
# Any other file in DIR also works by its key. An outfit in no pool still builds (tests, props, scripted spawns).
const MIX := ["businessman_male_01", "business_female_01", "businessshirt_male_01", "paramedic_female_01", "riotcop_male_01", "police_male_01", "police_female_01",
	"military_male_01", "firefighter_male_01", "roadworker_male_01", "prisoner_male_01", "patient_female_01", "hobo_male_01", "hoodie_male_01",
	"jacket_male_01", "jacket_female_01", "coat_female_01", "father_male_01", "father_male_02", "mother_female_01",
	"shopkeeper_male_01", "shopkeeper_female_01", "tourist_male_01", "biker_male_01", "gangster_male_01",
	"schoolgirl_female_01", "schoolboy_male_01"]
# Outfits whose colours sit in the skin-tone range (QA, Steam shot 1: they read as nude at 1600 px). Kept out of the default pool; a map zone may name them.
const SKIN_TONE_OUTFITS := ["grandma_female_01", "grandpa_male_01", "mother_female_02"]
const ZONE_POOLS := {"elders": ["grandma_female_01", "grandpa_male_01", "mother_female_02"], "oddballs": ["footballer_male_01", "jock_male_01", "cheerleader_female_01", "clown_male_01", "hotdogsuit_male_01", "bride_female_01",
	"bellboy_male_01", "gamergirl_female_01", "fastfoodworker_male_01", "summergirl_female_01", "diver_male_01", "biohazardsuit_male_01",
	"underwear_male_01", "underwear_female_01", "punk_male_01", "punk_female_01", "hipster_male_01", "hipster_female_01"]}
static func pool(name: String = "") -> Array:                           # the look pool of a map zone ("" or unknown = the default grounded pool)
	return ZONE_POOLS[name] if ZONE_POOLS.has(name) else MIX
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

static func _outfit(stem: String, sk: Skeleton3D, path: String = "") -> Dictionary:
	if _outfits.has(stem): return _outfits[stem] as Dictionary
	if path == "": path = _file(stem)
	if path == "" or not ResourceLoader.exists(path): return {}
	var src := (load(path) as PackedScene).instantiate()
	var smi := src.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var ssk := src.find_child("Skeleton3D", true, false) as Skeleton3D
	var skin := Skin.new()
	for i in smi.skin.get_bind_count():
		var bi := smi.skin.get_bind_bone(i)
		var bn := smi.skin.get_bind_name(i)
		if bn == "" and bi >= 0: bn = ssk.get_bone_name(bi)
		var b := ssk.find_bone(bn)
		var rn := rig_name(bn)
		while rn == "" and b >= 0:                                          # an extra bone (belly, tiara...) follows its nearest mapped parent
			b = ssk.get_bone_parent(b)
			if b >= 0: rn = rig_name(ssk.get_bone_name(b))
		var idx := sk.find_bone(rn)
		if idx < 0: idx = sk.find_bone("Hips")                              # an unmapped (IK helper) bone carries no weights: park it on the hips
		skin.add_named_bind(sk.get_bone_name(idx), sk.get_bone_global_rest(idx).affine_inverse())
	var hb := ssk.find_bone("head")
	var d := {"mesh": smi.mesh, "skin": skin, "head": ssk.get_bone_global_rest(hb).origin if hb >= 0 else Vector3.ZERO}   # where this mesh's own head sits (bind pose)
	_outfits[stem] = d
	src.free()
	return d

static func _material(file: String, dir: String = TEX) -> StandardMaterial3D:
	if _mats.has(dir + file): return _mats[dir + file] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(dir + file) as Texture2D
	m.roughness = 0.9; m.metallic = 0.0
	_mats[dir + file] = m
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

# --- Boss zombies (Synty POLYGON Boss Zombies): same rig names as the City pack, so the same re-skin. Art keys chr.zombie.boss.<name>.
const BOSS_DIR := "res://BossZombies/FBX/Chr/"
const BOSS_TEX := "res://BossZombies/Textures/"
const BOSSES := {"brute": "Brute", "blobber": "Blobber", "slobber": "Slobber", "wretch": "Wretch"}
# One hair/hat piece per boss (a static mesh in bind-pose space, fixed to the head bone).
const BOSS_ATTACH := {"brute": ["SM_Chr_Attach_Brute_Hair_01", "SM_Chr_Attach_Brute_Bandana_01"], "blobber": ["SM_Chr_Attach_Blobber_Hair_01", "SM_Chr_Attach_Blobber_Tiara_01"],
	"slobber": ["SM_Chr_Attach_Slobber_Hair_01"]}          # the Wretch has no hair piece: its mesh is crouched, the rig head is not (the hair floated)
static var _attach := {}

static func build_boss(art: GDScript, name: String) -> Node3D:
	var root := _rig_scene(art).instantiate() as Node3D
	var sk := root.find_child("Skeleton3D", true, false) as Skeleton3D
	if not BOSSES.has(name):
		root.free(); return art.call("visual", RIG_KEY) as Node3D
	var o := _outfit("boss." + name, sk, BOSS_DIR + "SK_Chr_ZombieBoss_" + (BOSSES[name] as String) + "_01.fbx")
	if o.is_empty():
		push_error("Boss zombie %s did not load; using a plain zombie" % name)
		root.free(); return art.call("visual", RIG_KEY) as Node3D
	var mi := MeshInstance3D.new(); mi.name = "Boss_" + name
	mi.mesh = o["mesh"] as Mesh; mi.skin = o["skin"] as Skin
	mi.material_override = _material("PolygonZombieBoss_Texture_01_A.png", BOSS_TEX)
	sk.add_child(mi); mi.skeleton = NodePath("..")
	var head := sk.find_bone("Head")
	var list := BOSS_ATTACH.get(name, []) as Array
	if not list.is_empty() and head >= 0:                                      # hair / hat: rides on the head bone
		var piece := list[randi() % list.size()] as String
		if not _attach.has(piece):
			var path := "res://BossZombies/FBX/" + piece + ".fbx"
			var m: Mesh = null
			if ResourceLoader.exists(path):
				var src := (load(path) as PackedScene).instantiate()
				var f := src.find_children("*", "MeshInstance3D", true, false)
				if not f.is_empty(): m = (f[0] as MeshInstance3D).mesh
				src.free()
			_attach[piece] = m
		var am := _attach[piece] as Mesh
		if am != null:
			var at := BoneAttachment3D.new(); sk.add_child(at); at.bone_idx = head
			var hm := MeshInstance3D.new(); hm.mesh = am; hm.material_override = mi.material_override
			var hr := sk.get_bone_global_rest(head)                                  # the piece is authored around ITS head pivot with model axes:
			hm.transform = Transform3D(hr.basis.inverse(), hr.basis.inverse() * ((o["head"] as Vector3) - hr.origin))   # undo the bone axes and move to where this boss's head is
			at.add_child(hm)
	return root
