extends RefCounted
# RTS orders as plain data (a Dictionary), so every kind of order, from move to "clear this building",
# is one more row here and one more case in unit.gd. Nothing else knows what an order does.
#   { type: StringName, pos: Vector3, tgt: Node3D (or null), queued: bool }
const MOVE := &"move"            # walk to pos (formation spot), nothing else
const STOP := &"stop"            # drop the current order, stand and shoot what is in range
# Planned (O1-O4 in docs/backlog.md): &"attack", &"attack_move", &"hold", &"clear_building", &"loot", &"barricade".

static func move(pos: Vector3, queued: bool = false) -> Dictionary:
	return {"type": MOVE, "pos": pos, "tgt": null, "queued": queued}

static func stop() -> Dictionary:
	return {"type": STOP, "pos": Vector3.ZERO, "tgt": null, "queued": false}

# Formation spread: `n` spots in a block centred on `centre`, rows facing `facing` (a flat direction).
# Pure data in, positions out; unit.gd snaps each to the street mesh.
static func formation(centre: Vector3, n: int, facing: Vector3 = Vector3.FORWARD, spacing: float = 1.8) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if n <= 0: return out
	var f := Vector3(facing.x, 0.0, facing.z)
	f = Vector3(0, 0, -1) if f.length() < 0.01 else f.normalized()
	var r := Vector3(-f.z, 0.0, f.x)                     # to the right of facing
	var cols := ceili(sqrt(float(n)))
	var rows := ceili(float(n) / cols)
	for i in n:
		var c := i % cols; var rw := i / cols
		var in_row := mini(cols, n - rw * cols)           # a short last row stays centred
		out.append(centre + r * ((c - (in_row - 1) * 0.5) * spacing) - f * ((rw - (rows - 1) * 0.5) * spacing))
	return out
