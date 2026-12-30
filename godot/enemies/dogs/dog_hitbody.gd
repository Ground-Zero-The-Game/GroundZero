extends StaticBody3D
# What shots hit (layer 2): passes the hit to the dog.
var dog: Node
func hit(dmg: float, _head: bool = false, _pos: Vector3 = Vector3.INF, _dir: Vector3 = Vector3.ZERO) -> void:
	if dog != null: dog.call("hurt", dmg)
