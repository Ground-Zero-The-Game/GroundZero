extends RefCounted
# Art keys -> scenes. Every model in the game is made here, so swapping art is a data change.
const P := "res://Assets/Synty/PolygonApocalypse/Prefabs/"
const KEYS := {
	"city": "res://Assets/Synty/PolygonApocalypse/Scenes/Demo_City.tscn",
	"city.dressing": "res://Assets/Synty/PolygonApocalypse/Scenes/Demo_Building_Interior_Dressing.tscn",   # Synty's hand-dressed interiors, one group per building type
	"chr.player": P + "Characters/SM_Chr_Soldier_Male_01.tscn",
	"chr.squad.0": P + "Characters/SM_Chr_Soldier_Female_01.tscn",
	"chr.squad.1": P + "Characters/SM_Chr_Sheriff_Male_01.tscn",
	"chr.squad.2": P + "Characters/SM_Chr_Hunter_Male_01.tscn",
	"chr.squad.3": P + "Characters/SM_Chr_Scout_Female_01.tscn",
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
	"att.suppressor": P + "Weapons/Modular/SM_Wep_Mod_Attach_Silencer_01.tscn",
}
const ANIMS := "res://animation/polygon_anims.res"

static func scene(key: String) -> PackedScene:
	return load(KEYS[key]) as PackedScene

# A model to look at only: the Synty prefabs ship with their own physics bodies, which must not
# collide with the actor that carries them (that was the "flying sideways" bug).
static func visual(key: String) -> Node3D:
	if key.begins_with("chr.zombie.city."):                     # City Zombies pack on the Apocalypse zombie rig (enemies/city_zombie.gd)
		return (load("res://enemies/city_zombie.gd") as GDScript).call("build", load("res://core/art.gd"), key.trim_prefix("chr.zombie.city.")) as Node3D
	var n := scene(key).instantiate() as Node3D
	_strip_physics(n)
	return n

static func _strip_physics(n: Node) -> void:
	if n is CollisionObject3D:
		(n as CollisionObject3D).collision_layer = 0
		(n as CollisionObject3D).collision_mask = 0
	for c in n.get_children():
		if c is CollisionShape3D or c is CollisionPolygon3D:
			n.remove_child(c); c.queue_free()
		else:
			_strip_physics(c)

# A random zombie look for spawning: the 4 Apocalypse zombies and the 12 City Zombies outfits, equal chance each.
static func random_zombie_key() -> String:
	var mix: Array = (load("res://enemies/city_zombie.gd") as GDScript).get("MIX")
	var i := randi() % (4 + mix.size())
	return "chr.zombie.%d" % i if i < 4 else "chr.zombie.city." + (mix[i - 4] as String)
