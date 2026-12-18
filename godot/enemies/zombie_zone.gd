extends StaticBody3D
# One hit area of a zombie (part of a zone such as "head" or "leg_l"). Rides on a bone.
# Shots land here, not on the walking capsule; the hit is passed on to the zombie with the zone name.
var zombie: Node
var zone: StringName
var bone: int = -1
var dead: bool:
	get: return zombie.get("dead") as bool

# Same call the weapon makes today (dmg, head); pos and dir are optional extras for reactions and gore.
func hit(dmg: float, _head: bool = false, pos: Vector3 = Vector3.INF, dir: Vector3 = Vector3.ZERO) -> void:
	zombie.call("hit_zone", zone, dmg, pos if pos != Vector3.INF else global_position, dir)
