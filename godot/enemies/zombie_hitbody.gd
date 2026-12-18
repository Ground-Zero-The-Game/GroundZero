extends StaticBody3D
# The one body a zombie offers to shots (layer 2): a fat capsule around the whole zombie, so a head hunched
# out in front is still caught. It only forwards the hit: the zombie finds which limb the bullet really went through.
var zombie: Node
var dead: bool:
	get: return zombie.get("dead") as bool

func hit(dmg: float, head: bool = false, pos: Vector3 = Vector3.INF, dir: Vector3 = Vector3.ZERO) -> void:
	zombie.call("hit", dmg, head, pos, dir)
