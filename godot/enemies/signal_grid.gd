extends RefCounted
# The signal map, first step of brain step 4 (docs/zombie-brain.md): a coarse grid of how loud each 50 m cell has been lately. Every noise deposits
# its loudness in its cell and fades by half every `halflife` seconds (computed when read, nothing per frame). Idle zombies drift toward the
# strongest cell near them, so gunfire draws the neighbourhood long after it stops. No flanking (the user's rule): they just walk toward it.
const CELL := 50.0
static var _cells := {}           # Vector2i -> [value, time it was written, where the loudest noise was]

static func _now() -> float: return Time.get_ticks_msec() * 0.001
static func key(p: Vector3) -> Vector2i: return Vector2i(floori(p.x / CELL), floori(p.z / CELL))
static func clear() -> void: _cells.clear()

static func value(k: Vector2i, halflife: float, now: float = -1.0) -> float:
	var c: Variant = _cells.get(k)
	if c == null: return 0.0
	var t := now if now >= 0.0 else _now()
	return (c[0] as float) * pow(0.5, (t - (c[1] as float)) / maxf(halflife, 0.1))

# A noise also spills `spread` of its loudness into the four cells round its own (brain doc: a signal spreads and fades), each still pointing at
# where it really happened, so a shot by a cell's edge is known on both sides.
static func deposit(p: Vector3, loud: float, halflife: float, spread: float = 0.35) -> void:
	var k := key(p)
	_add(k, loud, p, halflife)
	if spread > 0.0:
		for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]: _add(k + o, loud * spread, p, halflife)

static func _add(k: Vector2i, loud: float, p: Vector3, halflife: float) -> void:
	var was := value(k, halflife)
	var at := p if loud >= was or not _cells.has(k) else _cells[k][2] as Vector3        # the cell points at its louder source
	_cells[k] = [minf(was + loud, 400.0), _now(), at]

# The loudest spot within `reach` metres of `from` that still counts `least`, or Vector3.INF.
static func strongest(from: Vector3, reach: float, least: float, halflife: float) -> Vector3:
	var best := Vector3.INF; var bv := least
	var r := ceili(reach / CELL); var o := key(from)
	for x in range(o.x - r, o.x + r + 1):
		for y in range(o.y - r, o.y + r + 1):
			var k := Vector2i(x, y)
			var v := value(k, halflife)
			if v >= bv and (_cells[k][2] as Vector3).distance_to(from) <= reach: bv = v; best = _cells[k][2] as Vector3
	return best
