extends RefCounted
# Art keys -> scenes. Every model in the game is made here, so swapping art is a data change.
const P := "res://Assets/Synty/PolygonApocalypse/Prefabs/"
const KEYS := {
	"city": "res://Assets/Synty/PolygonApocalypse/Scenes/Demo_City.tscn",
	"city.dressing": "res://Assets/Synty/PolygonApocalypse/Scenes/Demo_Building_Interior_Dressing.tscn",   # Synty's hand-dressed interiors, one group per building type
	"chr.player": P + "Characters/SM_Chr_Soldier_Male_01.tscn",
	"chr.squad.0": "res://Assets/Synty/PolygonMilitary/Prefabs/Characters/SM_Chr_Soldier_Female_02.tscn",      # squad = Military pack people (same rig); the Apocalypse look-alikes stay under chr.apoc.*
	"chr.squad.1": "res://Assets/Synty/PolygonMilitary/Prefabs/Characters/SM_Chr_Soldier_Male_02.tscn",
	"chr.squad.2": "res://Assets/Synty/PolygonMilitary/Prefabs/Characters/SM_Chr_Contractor_Male_01.tscn",
	"chr.squad.3": "res://Assets/Synty/PolygonMilitary/Prefabs/Characters/SM_Chr_Contractor_Female_01.tscn",
	"chr.apoc.squad.0": P + "Characters/SM_Chr_Soldier_Female_01.tscn",
	"chr.apoc.squad.1": P + "Characters/SM_Chr_Sheriff_Male_01.tscn",
	"chr.apoc.squad.2": P + "Characters/SM_Chr_Hunter_Male_01.tscn",
	"chr.apoc.squad.3": P + "Characters/SM_Chr_Scout_Female_01.tscn",
	"chr.zombie.0": P + "Characters/SM_Chr_Zombie_Male_01.tscn",
	"chr.zombie.1": P + "Characters/SM_Chr_Zombie_Female_01.tscn",
	"chr.zombie.2": P + "Characters/SM_Chr_Zombie_Female_02.tscn",
	"chr.zombie.3": P + "Characters/SM_Chr_Zombie_Male_02.tscn",
	"gun.rifle": P + "Weapons/Guns/SM_Wep_AssaultRifle_01.tscn",
	"gun.pistol": P + "Weapons/Guns/SM_Wep_Pistol_01.tscn",
	"gun.shotgun": P + "Weapons/Guns/SM_Wep_Shotgun_01.tscn",
	"gun.smg": P + "Weapons/Guns/SM_Wep_SubMGun_01.tscn",
	"gun.revolver": P + "Weapons/Guns/SM_Wep_Revolver_01.tscn",
	"gun.bolt": "res://Assets/Synty/PolygonMilitary/Prefabs/Weapons/SM_Wep_Sniper_01.tscn",     # Military pack (see link_assets.sh)
	"gun.rifle.mil": "res://Assets/Synty/PolygonMilitary/Prefabs/Weapons/SM_Wep_Rifle_01.tscn",
	"gun.pistol.mil": "res://Assets/Synty/PolygonMilitary/Prefabs/Weapons/SM_Wep_Pistol_01.tscn",
	"gun.shotgun.mil": "res://Assets/Synty/PolygonMilitary/Prefabs/Weapons/SM_Wep_Shotgun_01.tscn",
	"melee.knife": P + "Weapons/Melee/SM_Wep_Melee_HuntingKnife_01.tscn",
	"melee.machete": P + "Weapons/Melee/SM_Wep_Melee_Machete_01.tscn",
	"melee.bat": P + "Weapons/Melee/SM_Wep_Bat_Wood_01.tscn",
	"melee.axe": P + "Weapons/Melee/SM_Wep_FireAxe_01.tscn",
	"melee.crowbar": P + "Weapons/Melee/SM_Wep_Crowbar_01.tscn",
	"melee.hammer": P + "Weapons/Melee/SM_Wep_Hammer_01.tscn",
	"melee.cleaver": P + "Weapons/Melee/SM_Wep_Butcher_01.tscn",
	"melee.baton": P + "Weapons/Melee/SM_Wep_Baton_01.tscn",
	"melee.bar": P + "Weapons/Melee/SM_Wep_Pipe_01.tscn",
	"melee.wrench": P + "Weapons/Melee/SM_Wep_PipeWrench_01.tscn",
	"att.suppressor": P + "Weapons/Modular/SM_Wep_Mod_Attach_Silencer_01.tscn",
}
# POLYGON Military soldiers and other people (same 50-bone rig as the Apocalypse characters, so every baked clip and the arm IK work on them).
# Key = "chr.mil." + the file name without "SM_Chr_", lower case: chr.mil.soldier_male_01, chr.mil.insurgent_female_02, chr.mil.soldier_male_01_alt_02 ...
const MIL := "res://Assets/Synty/PolygonMilitary/Prefabs/Characters/"
# Faction skins: which look each faction's people use (colour = the pack's own camo variants). Data only; pick with skin(faction, i).
const SKINS := {
	"player":     ["soldier_male_01", "soldier_female_01", "soldier_male_02", "soldier_female_02"],
	"army":       ["soldier_male_01", "soldier_female_01", "soldier_male_02", "soldier_female_02"],
	"army_desert": ["soldier_male_01_alt_01", "soldier_female_01_alt_01", "soldier_male_02_alt_01", "soldier_female_02_alt_01"],
	"army_dark":  ["soldier_male_01_alt_02", "soldier_female_01_alt_02", "soldier_male_02_alt_02", "soldier_female_02_alt_02"],
	"army_snow":  ["soldier_male_02_alt_03", "soldier_male_02_alt_04"],
	"insurgents": ["insurgent_male_01", "insurgent_male_02", "insurgent_male_03", "insurgent_female_01", "insurgent_male_04", "insurgent_female_02", "insurgent_male_05"],
	"contractors": ["contractor_male_01", "contractor_female_01", "contractor_male_02", "contractor_female_01"],
	"civilians":  ["civilian_male_01", "civilian_female_01", "civilian_male_02", "civilian_female_02"],
	"special":    ["leader_male_01", "ghillie_male_01", "pilot_male_01", "pilot_female_01", "bombsuit_male_01"],
}
const ANIMS := "res://animation/polygon_anims.res"

static func scene(key: String) -> PackedScene:
	if key.begins_with("chr.mil."): return load(mil_path(key)) as PackedScene
	return load(KEYS[key]) as PackedScene

static func mil_path(key: String) -> String:
	var stem := key.trim_prefix("chr.mil.")
	for alt in ["_alt_0"]:
		var i := stem.find(alt)
		if i >= 0: return MIL + "Alt_Soldiers/SM_Chr_" + _cap(stem) + ".tscn"
	return MIL + "SM_Chr_" + _cap(stem) + ".tscn"

# "soldier_male_01_alt_02" -> "Soldier_Male_01_Alt_02"
static func _cap(stem: String) -> String:
	var out := []
	for part in stem.split("_"): out.append((part as String).capitalize())
	return "_".join(out)

# The art key for person i of a faction look (wraps round).
static func skin(faction: String, i: int) -> String:
	var list: Array = SKINS.get(faction, SKINS["army"])
	return "chr.mil." + (list[i % list.size()] as String)

# A model to look at only: the Synty prefabs ship with their own physics bodies, which must not
# collide with the actor that carries them (that was the "flying sideways" bug).
static func visual(key: String) -> Node3D:
	if key.begins_with("chr.zombie.boss."):                     # Boss Zombies pack (enemies/city_zombie.gd build_boss)
		return (load("res://enemies/city_zombie.gd") as GDScript).call("build_boss", load("res://core/art.gd"), key.trim_prefix("chr.zombie.boss.")) as Node3D
	if key.begins_with("chr.zombie.city."):                     # City Zombies pack on the Apocalypse zombie rig (enemies/city_zombie.gd)
		return (load("res://enemies/city_zombie.gd") as GDScript).call("build", load("res://core/art.gd"), key.trim_prefix("chr.zombie.city.")) as Node3D
	var n := scene(key).instantiate() as Node3D
	_strip_physics(n)
	if key.begins_with("chr.mil.") or key.begins_with("chr.squad."): _fix_mil_rig(n.find_child("Skeleton3D", true, false) as Skeleton3D)
	return n

# The Military pack hangs Spine_01 off Root instead of Hips (the Apocalypse rig has it under Hips), so the spine would not
# follow the hips in any clip. Re-parent it under Hips keeping the exact same bind pose; everything else already matches.
static func _fix_mil_rig(sk: Skeleton3D) -> void:
	if sk == null: return
	var spine := sk.find_bone("Spine_01"); var hips := sk.find_bone("Hips")
	if spine < 0 or hips < 0 or sk.get_bone_parent(spine) == hips: return
	var g := sk.get_bone_global_rest(spine)
	sk.set_bone_parent(spine, hips)
	sk.set_bone_rest(spine, sk.get_bone_global_rest(hips).affine_inverse() * g)
	sk.reset_bone_poses()

static func _strip_physics(n: Node) -> void:
	if n is CollisionObject3D:
		(n as CollisionObject3D).collision_layer = 0
		(n as CollisionObject3D).collision_mask = 0
	for c in n.get_children():
		if c is CollisionShape3D or c is CollisionPolygon3D:
			n.remove_child(c); c.queue_free()
		else:
			_strip_physics(c)

# A random zombie look for spawning: the City Zombies outfits of the zone's pool (city_zombie.gd pool(name)), equal
# chance each, but never one of the last few picks, so neighbours spawned together do not share an outfit.
static var _recent_looks: Array[String] = []
const RECENT_LOOKS := 6
static func random_zombie_key(pool_name: String = "") -> String:
	var mix: Array = (load("res://enemies/city_zombie.gd") as GDScript).call("pool", pool_name)
	var key := ""
	for t in 10:
		var i := 4 + randi() % mix.size()                      # City Zombies only: the four Apocalypse zombies (chr.zombie.0-3) are pale, bare bodies (they read as unclothed); the keys stay valid for old saves
		key = "chr.zombie.%d" % i if i < 4 else "chr.zombie.city." + (mix[i - 4] as String)
		if not _recent_looks.has(key): break
	_recent_looks.append(key)
	if _recent_looks.size() > RECENT_LOOKS: _recent_looks.pop_front()
	return key
