extends Node
# Horde manager: one node that looks after ALL zombies so no zombie ever scans the others.
# Every `tick` seconds it (1) ranks the zombies by distance to the player and hands each its tier (animation rate,
# shadow, whether it is a solid body), (2) puts them in a spatial grid and works out each zombie's crowd push
# (so a pile spreads out instead of stacking), (3) answers alerts (a zombie spotting prey, a gunshot) in one pass.
# Work per tick is about O(n log n) for the sort plus O(n) for the grid; zombies themselves only read their results.
const CELL := 3.0
const PUSH_R := 1.0
var tick: float = 0.2
var _t: float = 0.0
var _alerts: Array = []                # queued [pos: Vector3, radius: float]
var _wired: Object = null              # the weapon whose shots we listen for
var _table: Resource
var _noise_n: int = 0
var _noise_t: float = 0.0
var noises_per_s: float = 0.0          # for the F3 overlay
var stat_n: int = 0
var stat_ms: float = 0.0               # cost of the last tick, for F3

static func of(host: Node) -> Node:
	var h := host.get_tree().get_first_node_in_group("horde")
	if h == null:
		h = (load("res://enemies/horde.gd") as GDScript).new(); host.add_child(h)
	return h

func _init() -> void: add_to_group("horde")

# A noise or a sighting at `at` that carries `radius` metres. Near-duplicates in the same tick are merged.
func alert(at: Vector3, radius: float) -> void:
	for a: Array in _alerts:
		if (a[0] as Vector3).distance_squared_to(at) < 16.0 and (a[1] as float) >= radius: return
	_alerts.append([at, radius])

func _on_shot(from: Vector3, _to: Vector3, _hit: Dictionary) -> void:
	noise("shot_suppressed" if (_wired != null and (_wired.get("suppressed") as bool)) else "shot", from)

# The one way sound reaches zombies: a noise `id` (see sound_table.tres) at `pos`. Merged with others in the same tick.
func noise(id: String, pos: Vector3) -> void:
	if _table == null: _table = load("res://enemies/sound_table.tres") as Resource
	var l := _table.call("loudness", id) as float
	if l <= 0.0: return
	_noise_n += 1
	alert(pos, l)

func _process(dt: float) -> void:
	_noise_t += dt
	if _noise_t >= 1.0: noises_per_s = _noise_n / _noise_t; _noise_n = 0; _noise_t = 0.0
	_t -= dt
	if _t > 0.0: return
	_t = tick
	var t0 := Time.get_ticks_usec()
	_run()
	stat_ms = (Time.get_ticks_usec() - t0) / 1000.0

func _run() -> void:
	var main := get_parent()
	var pl := main.get("player") as Node3D
	var all := main.get("zombies") as Array
	if pl == null: return
	var w: Variant = pl.get("weapon")                                     # one listener for every gunshot
	if w is Object and w != _wired and (w as Object).has_signal("fired"):
		_wired = w as Object; (w as Object).connect("fired", _on_shot)
	var live: Array[Node3D] = []
	var i := all.size() - 1
	while i >= 0:                                                         # drop freed zombies from the shared list
		var z: Object = all[i] as Object
		if z == null or not is_instance_valid(z): all.remove_at(i)
		elif not (z.get("dead") as bool): live.append(z as Node3D)
		i -= 1
	stat_n = live.size()
	var pp := pl.global_position
	var cam := get_viewport().get_camera_3d()
	var keyed: Array = []                                                 # [distance squared, zombie], nearest first after the sort
	keyed.resize(live.size())
	for k in live.size(): keyed[k] = [live[k].global_position.distance_squared_to(pp), live[k]]
	keyed.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as float) < (b[0] as float))
	var grid := {}
	for rank in keyed.size():
		var z := keyed[rank][1] as Node3D
		var p := z.global_position
		var in_view := cam == null or cam.is_position_in_frustum(p + Vector3(0, 1.0, 0))
		z.call("apply_tier", rank, sqrt(keyed[rank][0] as float), in_view)
		var key := Vector2i(int(floorf(p.x / CELL)), int(floorf(p.z / CELL)))
		if grid.has(key): (grid[key] as Array).append(z)
		else: grid[key] = [z]
	for z: Node3D in live:                                                # crowd push from neighbours within PUSH_R (own and the 8 surrounding cells)
		var p := z.global_position
		var c := Vector2i(int(floorf(p.x / CELL)), int(floorf(p.z / CELL)))
		var push := Vector3.ZERO
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var cell: Variant = grid.get(Vector2i(c.x + dx, c.y + dz))
				if cell == null: continue
				for n: Node3D in (cell as Array):
					if n == z: continue
					var d := p - n.global_position; d.y = 0.0
					var d2 := d.length_squared()
					if d2 < PUSH_R * PUSH_R: push += d / maxf(d2, 0.04)
		z.set("crowd_push", push.limit_length(1.5))
	if not _alerts.is_empty():                                            # alerts: one pass over the zombies for all queued
		for z: Node3D in live:
			for a: Array in _alerts: z.call("hear", a[0], a[1])
		_alerts.clear()
