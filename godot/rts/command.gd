extends RefCounted
# RTS orders as plain data (a Dictionary), so every kind of order, from move to "clear this building",
# is one more row here and one more case in unit.gd. Nothing else knows what an order does.
#   { type: StringName, pos: Vector3, tgt: Node3D (or null), queued: bool }
const MOVE := &"move"            # walk to pos (formation spot), nothing else
const STOP := &"stop"            # drop the current order, stand and shoot what is in range
const HOLD := &"hold"            # stand where you are and shoot what comes into range
const ATTACK := &"attack"        # tgt: walk until in range and in sight, then shoot it until it is dead
const ATTACK_MOVE := &"attack_move"   # walk to pos, stopping to shoot whatever is in sight on the way
# Planned (O1-O4 in docs/backlog.md): &"clear_building", &"loot", &"barricade".

# face: where to turn on arrival (zero: leave as is). cover: the spot is cover, so crouch there.
static func move(pos: Vector3, queued: bool = false, face: Vector3 = Vector3.ZERO, cover: bool = false) -> Dictionary:
	return {"type": MOVE, "pos": pos, "tgt": null, "queued": queued, "face": face, "cover": cover}

static func hold() -> Dictionary:
	return {"type": HOLD, "pos": Vector3.ZERO, "tgt": null, "queued": false}

static func attack(target: Node3D, queued: bool = false) -> Dictionary:
	return {"type": ATTACK, "pos": target.global_position, "tgt": target, "queued": queued}

static func attack_move(pos: Vector3, queued: bool = false) -> Dictionary:
	return {"type": ATTACK_MOVE, "pos": pos, "tgt": null, "queued": queued}

static func stop() -> Dictionary:
	return {"type": STOP, "pos": Vector3.ZERO, "tgt": null, "queued": false}

const PATROL := &"patrol"        # pts: waypoints, walked in a loop; stops to shoot what it sees, then carries on
const AMBUSH := &"ambush"        # hold fire and stay put until an enemy comes within `range`, then the whole group opens fire
const TAKEDOWN := &"takedown"    # tgt: sneak up and kill it quietly (from behind = at once; from the front = a noisy struggle)
const SEQUENCE := &"sequence"    # building work (O1-O4): visit `pts` in turn and do `actions` at each: "clear", "loot", "hammer"
const WORK := &"work"            # play a work clip (animation/actions.gd key) in place, then done
const FORMATIONS := [&"line", &"column", &"wedge", &"circle"]

static func patrol(points: Array[Vector3], queued: bool = false) -> Dictionary:
	return {"type": PATROL, "pos": points[0], "pts": points, "i": 0, "tgt": null, "queued": queued}

static func sequence(building: String, pts: Array[Vector3], actions: Array[String]) -> Dictionary:
	return {"type": SEQUENCE, "pos": pts[0] if not pts.is_empty() else Vector3.ZERO, "tgt": null, "queued": false, "building": building, "pts": pts, "actions": actions, "i": 0}

static func work(action: String) -> Dictionary:
	return {"type": WORK, "pos": Vector3.ZERO, "tgt": null, "queued": false, "action": action}

static func takedown(target: Node3D) -> Dictionary:
	return {"type": TAKEDOWN, "pos": target.global_position, "tgt": target, "queued": false}

static func ambush(group: int, trigger_range: float) -> Dictionary:
	return {"type": AMBUSH, "pos": Vector3.ZERO, "tgt": null, "queued": false, "group": group, "range": trigger_range}

# Formation spread: `n` spots around `centre`, facing `facing` (a flat direction). `kind` is one of FORMATIONS.
# Pure data in, positions out; unit.gd snaps each to the street mesh.
static func formation(centre: Vector3, n: int, facing: Vector3 = Vector3.FORWARD, spacing: float = 1.8, kind: StringName = &"box") -> Array[Vector3]:
	var out: Array[Vector3] = []
	if n <= 0: return out
	var f := Vector3(facing.x, 0.0, facing.z)
	f = Vector3(0, 0, -1) if f.length() < 0.01 else f.normalized()
	var r := Vector3(-f.z, 0.0, f.x)                     # to the right of facing
	match kind:
		&"line":                                         # abreast, all facing forward
			for i in n: out.append(centre + r * ((i - (n - 1) * 0.5) * spacing))
		&"column":                                       # one behind another
			for i in n: out.append(centre - f * ((i - (n - 1) * 0.5) * spacing))
		&"wedge":                                        # a V: leader in front, the rest back and out
			for i in n:
				var side := 0.0 if i == 0 else (1.0 if i % 2 == 1 else -1.0)
				var rank := ceili(i / 2.0)
				out.append(centre + r * (side * rank * spacing * 0.8) - f * (rank * spacing * 0.8 - (n - 1) * 0.25 * spacing))
		&"circle":
			var rad := maxf(spacing, n * spacing / TAU)
			for i in n:
				var a := TAU * i / n
				out.append(centre + r * (sin(a) * rad) + f * (cos(a) * rad))
		_:                                               # box: rows and columns
			var cols := ceili(sqrt(float(n)))
			var rows := ceili(float(n) / cols)
			for i in n:
				var c := i % cols; var rw := i / cols
				var in_row := mini(cols, n - rw * cols)           # a short last row stays centred
				out.append(centre + r * ((c - (in_row - 1) * 0.5) * spacing) - f * ((rw - (rows - 1) * 0.5) * spacing))
	return out

# The green ring shown under a selected unit (squad member or the player).
static func make_ring() -> MeshInstance3D:
	var r := MeshInstance3D.new()
	var t := TorusMesh.new(); t.inner_radius = 0.55; t.outer_radius = 0.68; t.rings = 24; t.ring_segments = 4
	r.mesh = t; r.scale = Vector3(1, 0.15, 1); r.position.y = 0.06
	var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.albedo_color = Color(0.25, 0.9, 0.35)
	r.material_override = mat; r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; r.visible = false
	return r
