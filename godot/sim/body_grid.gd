extends RefCounted
# Shared spatial hash of moving bodies (design: docs/design-body-collision.md). Rebuilt once per horde tick; anyone can ask
# "who is near this spot" or "which way do I get pushed" at O(neighbours) cost. Zombies use it for soft separation; the squad and the
# player can use `push_at` the same way (they add themselves with `add`).
const CELL := 2.0
var _cells := {}
var count: int = 0

func clear() -> void:
	_cells.clear(); count = 0

func add(n: Node3D) -> void:
	var p := n.global_position
	var key := Vector2i(int(floorf(p.x / CELL)), int(floorf(p.z / CELL)))
	var c: Variant = _cells.get(key)
	if c == null: _cells[key] = [n]
	else: (c as Array).append(n)
	count += 1

# Push away from every body within `r` metres of `p` (not `me`): stronger the closer, capped at `cap`.
func push_at(p: Vector3, me: Node3D = null, r: float = 0.9, cap: float = 1.5) -> Vector3:
	var push := Vector3.ZERO
	var cx := int(floorf(p.x / CELL)); var cz := int(floorf(p.z / CELL))
	var r2 := r * r
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var cell: Variant = _cells.get(Vector2i(cx + dx, cz + dz))
			if cell == null: continue
			for nv: Variant in (cell as Array):                      # untyped: a body freed since the grid was rebuilt must not error on assignment
				if not is_instance_valid(nv) or nv == me: continue
				var n := nv as Node3D
				var d := p - n.global_position; d.y = 0.0
				var d2 := d.length_squared()
				if d2 < r2: push += d / maxf(d2, 0.04)
	return push.limit_length(cap)

# Bodies within `r` of `p` (cheap neighbour query: for melee, avoidance, tests).
func near(p: Vector3, r: float) -> Array:
	var out: Array = []
	var cx := int(floorf(p.x / CELL)); var cz := int(floorf(p.z / CELL))
	var span := int(ceilf(r / CELL))
	for dx in range(-span, span + 1):
		for dz in range(-span, span + 1):
			var cell: Variant = _cells.get(Vector2i(cx + dx, cz + dz))
			if cell == null: continue
			for nv: Variant in (cell as Array):
				if not is_instance_valid(nv): continue
				var n := nv as Node3D
				if Vector2(n.global_position.x - p.x, n.global_position.z - p.z).length() <= r: out.append(n)
	return out
