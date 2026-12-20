extends Node
# Street population. Zombies are the main population of the world, so they stream in and out around the player:
# - spawns out of sight inside the fog (between pop_ring_min and pop_ring_share x fog end), never past the fog end;
# - density varies by area (a hash per pop_cell square), some zombies wander and some stand in groups;
# - removes street zombies that fell behind (beyond pop_despawn_share x fog end, not hunting, not near the player);
# - the total never passes pop_cap (the graphics preset sets it), one group per tick at most (about 3 per second).
# Everything it needs is data in zombie.tres. `horde(pos, count)` is the hook for hordes: a burst of wanderers at a point.
# Headless runs (tests, CI) leave it off unless `force` is set, so other checks are not disturbed.
var force: bool = false
var _t: float = 0.0
var _age: float = 0.0
var spawned: int = 0
var despawned: int = 0
var last_decision: String = ""        # for tests and the F3 overlay
var _st: Resource
var _pending: Array = []              # a group still to appear: [centre, remaining, wander chance]; at most 2 are built per tick (each costs a few ms)

static func of(host: Node) -> Node:
	var n := host.get_tree().get_first_node_in_group("population")
	if n == null:
		n = (load("res://enemies/population.gd") as GDScript).new(); host.add_child(n)
	return n

func _init() -> void: add_to_group("population")

func _ready() -> void:
	_st = load("res://enemies/zombie.tres") as Resource

func active() -> bool:
	return (force or DisplayServer.get_name() != "headless") and (_st.get("pop_enabled") as bool)

func fog_end() -> float:
	return clampf(get_parent().get_meta("fog_end", 150.0) as float, 60.0, 600.0)

# Density multiplier for the area around `p`: a stable hash per cell, so the same street is always as crowded.
func density_at(p: Vector3) -> float:
	var cell := float(_st.get("pop_cell"))
	var cx := int(floorf(p.x / cell)); var cz := int(floorf(p.z / cell))
	var h := float((cx * 73856093 ^ cz * 19349663) & 0xFFFF) / 65535.0
	var r := _st.get("pop_density") as Vector2
	return lerpf(r.x, r.y, h * h)                              # squared: most areas are thin, a few are packed

func alive_count() -> int:
	var n := 0
	for z in (get_parent().get("zombies") as Array):
		if is_instance_valid(z) and not (z.get("dead") as bool): n += 1
	return n

func _process(dt: float) -> void:
	_age += dt
	if _age < (_st.get("pop_start_delay") as float) or not active(): return
	_t -= dt
	if _t > 0.0: return
	_t = _st.get("pop_tick") as float
	var main := get_parent()
	var pl := main.get("player") as Node3D
	if pl == null or ((pl.get("dead") as bool) and not force): return          # nobody to populate for (tests force it on)
	_despawn(main, pl)
	if not _pending.is_empty(): _drip(main); return
	_spawn(main, pl)

func _despawn(main: Node, pl: Node3D) -> void:
	var limit := fog_end() * (_st.get("pop_despawn_share") as float)
	var pp := pl.global_position
	var removed := 0
	for z in (main.get("zombies") as Array):
		if removed >= 3: break
		if not is_instance_valid(z) or (z.get("dead") as bool) or not z.has_meta("pop"): continue
		var st := z.get("state") as StringName
		if st == &"chase" or st == &"attack": continue
		if (z as Node3D).global_position.distance_to(pp) > limit:
			(z as Node).queue_free(); removed += 1; despawned += 1

func _spawn(main: Node, pl: Node3D) -> void:
	var cap := _st.get("pop_cap") as int
	if alive_count() >= cap: last_decision = "cap"; return
	var fog := fog_end()
	var rmin := _st.get("pop_ring_min") as float
	var rmax := maxf(rmin + 10.0, fog * (_st.get("pop_ring_share") as float))
	var pp := pl.global_position
	var a := randf() * TAU
	var r := sqrt(randf_range(rmin * rmin, rmax * rmax))
	var c := pp + Vector3(cos(a) * r, 0.0, sin(a) * r)
	var cam := get_viewport().get_camera_3d()
	if cam != null and r < fog * 0.6 and cam.is_position_in_frustum(c + Vector3(0, 1.0, 0)): last_decision = "in view"; return   # never pop in where it is seen
	var d := density_at(c)
	if randf() > d: last_decision = "thin"; return                                # thin areas fill slowly
	var near := 0
	for z in (main.get("zombies") as Array):
		if is_instance_valid(z) and not (z.get("dead") as bool) and (z as Node3D).global_position.distance_squared_to(c) < 625.0: near += 1
	if float(near) >= float(_st.get("pop_local_max")) * d: last_decision = "full"; return
	var group := randf() < (_st.get("pop_group_chance") as float)
	var gs := _st.get("pop_group_size") as Vector2i
	var n := randi_range(gs.x, gs.y) if group else 1
	n = mini(n, cap - alive_count())
	_pending.append([c, n, 0.0 if group else (_st.get("pop_wander_chance") as float)])
	_drip(main)

func _drip(main: Node) -> void:
	var q := _pending[0] as Array
	var k := mini(2, q[1] as int)
	var made := spawn_at(q[0] as Vector3, k, q[2] as float)
	q[1] = (q[1] as int) - k
	if made == 0 or (q[1] as int) <= 0 or alive_count() >= (_st.get("pop_cap") as int): _pending.pop_front()

# Spawn `n` zombies around `c` (within 8 m) on street spots. wander: the chance each one wanders (else it stands). Returns how many appeared.
func spawn_at(c: Vector3, n: int, wander: float) -> int:
	var main := get_parent()
	var zs := main.get("zombies") as Array
	var before := {}
	for z in zs: before[(z as Object).get_instance_id()] = true
	var made := main.call("spawn_zombies", n, c, 0.0, 8.0) as int
	for z in zs:
		if before.has((z as Object).get_instance_id()): continue
		(z as Node).set_meta("pop", true)
		if randf() < wander: z.call("_wander")
	spawned += made
	last_decision = "spawned %d" % made
	return made

# Hook for hordes: a burst of wandering zombies at a point (out of sight is the caller's job).
func horde(pos: Vector3, count: int) -> int:
	var made := 0
	while made < count:
		var m := spawn_at(pos, mini(count - made, 6), 1.0)
		if m == 0: break
		made += m
	return made
