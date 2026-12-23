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

static func deposit(p: Vector3, loud: float, halflife: float) -> void:
	var k := key(p)
	_cells[k] = [minf(value(k, halflife) + loud, 400.0), _now(), p]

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
