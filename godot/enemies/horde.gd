extends Node
# Horde manager: one node that looks after ALL zombies so no zombie ever scans the others.
# Every `tick` seconds it (1) ranks the zombies by distance to the player and hands each its tier (animation rate,
# shadow, whether it is a solid body), (2) puts them in a spatial grid and works out each zombie's crowd push
# (so a pile spreads out instead of stacking), (3) answers alerts (a zombie spotting prey, a gunshot) in one pass.
# Work per tick is about O(n log n) for the sort plus O(n) for the grid; zombies themselves only read their results.
const CELL := 3.0
const SignalGrid := preload("res://enemies/signal_grid.gd")
const BodyGrid := preload("res://sim/body_grid.gd")
var body_grid = BodyGrid.new()            # the shared body grid (squad/player can add themselves and ask push_at)
var force_scoped: bool = false          # tests: act as if the player looked through a scope
var sep_ms: float = 0.0                  # time the separation step took last tick (smoke budget)
var _sep_tick: int = 0
const PUSH_R := 1.0
var tick: float = 0.2
var _t: float = 0.0
var _alerts: Array = []                # queued [pos: Vector3, radius: float]
var _wired: Object = null              # the weapon whose shots we listen for
var _table: Resource
var _noise_n: int = 0
var _noise_t: float = 0.0
var noises_per_s: float = 0.0          # for the F3 overlay
var population := {"speed": 1.0, "size": 1.0, "strength": 1.0, "sight": 1.0, "hearing": 1.0, "night": 1.0}   # the mean of each gene (can drift later)
var mutants_alive: int = 0
var force_mutant: String = ""          # tests and spawners: the next zombie is this mutant kind
# Light and night. darkness is 0 (day) .. 1 (night): the level's darkness() if it has one, else set_darkness().
var _dark: float = 0.0
var _lights := {}                      # id -> {"pos": Vector3, "radius": m, "strength": 0..1, "lure": bool, "node": Node3D or null}
var _light_id: int = 0
var _recent: Array = []                # recent noises: [pos, time]
var _pop: Node
var _sim: Node
var stat_n: int = 0
var stat_ms: float = 0.0               # cost of the last tick, for F3

static func of(host: Node) -> Node:
	var h := host.get_tree().get_first_node_in_group("horde")
	if h == null:
		h = (load("res://enemies/horde.gd") as GDScript).new(); host.add_child(h)
	return h

func _init() -> void: add_to_group("horde")

# Genes for a new zombie: each gene is a bell curve around the population mean, kept inside the caps; now and then
# a mutant (a fixed gene set, capped number alive). `force` makes a given mutant kind (tests). Returns a Dictionary.
var no_roll: bool = false                       # set by the sim while it promotes a record: that record is not a random special
func roll_genes(st: Resource, force: String = "") -> Dictionary:
	var caps := st.get("gene_caps") as Dictionary
	var g := {}
	for k: String in caps:
		var c := caps[k] as Vector2
		g[k] = clampf(randfn(population.get(k, 1.0) as float, st.get("gene_spread") as float), c.x, c.y)
	g["mutant"] = &""
	g["size"] = 1.0                                                       # no random size: regular zombies differ only by a pick inside the height range
	g["height"] = randf_range(st.get("height_min") as float, st.get("height_max") as float)
	var kinds := (st.get("mutants") as Dictionary).keys()
	var mut := force
	if mut == "" and force_mutant != "": mut = force_mutant; force_mutant = ""
	if mut == "" and not no_roll and not kinds.is_empty() and mutants_alive < (st.get("mutant_max_alive") as int) and randf() < (st.get("mutant_chance") as float):
		mut = kinds[randi() % kinds.size()]
	if mut != "":
		var m := (st.get("mutants") as Dictionary)[mut] as Dictionary
		for k: String in caps:
			var c := caps[k] as Vector2
			g[k] = clampf(m[k] as float, c.x, c.y)
		g["mutant"] = StringName(mut); g["tint"] = m["tint"]; g["runner"] = m["runner"]
		mutants_alive += 1
	return g

func set_darkness(v: float) -> void: _dark = clampf(v, 0.0, 1.0)
func darkness() -> float:
	var lv: Variant = get_parent().get("level")
	if lv != null and (lv as Object).has_method("darkness"): return clampf((lv as Object).call("darkness") as float, 0.0, 1.0)
	return _dark

# Base lights, fires and flashlights register here (no raycasts): lit places are seen from further at night.
# `follow` is an optional node the light rides on (a flashlight on the player). Returns an id for remove_light.
func add_light(pos: Vector3, radius: float, strength: float = 1.0, lure: bool = false, follow: Node3D = null) -> int:
	_light_id += 1
	_lights[_light_id] = {"pos": pos, "radius": radius, "strength": strength, "lure": lure, "node": follow}
	return _light_id
func remove_light(id: int) -> void: _lights.erase(id)
func light_count() -> int: return _lights.size()

# How lit a point is: 0 (dark) .. 1 (fully lit).
func light_at(p: Vector3) -> float:
	var best := 0.0
	for id: int in _lights:
		var l := _lights[id] as Dictionary
		var node: Variant = l["node"]
		var lp := (node as Node3D).global_position if (node != null and is_instance_valid(node)) else (l["pos"] as Vector3)
		var d := lp.distance_to(p)
		var r := l["radius"] as float
		if d < r: best = maxf(best, (l["strength"] as float) * (1.0 - d / r))
	return best

# A noise or a sighting at `at` that carries `radius` metres. Near-duplicates in the same tick are merged.
func alert(at: Vector3, radius: float) -> void:
	for a: Array in _alerts:
		if (a[0] as Vector3).distance_squared_to(at) < 16.0 and (a[1] as float) >= radius: return
	_alerts.append([at, radius])
	if _sim != null: _sim.call("noise", at, radius)                         # records far from any actor hear it too

# Every living enemy's position (RTS dots): the zombie actors and the crowd records around the squad/player.
func positions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for z in get_parent().get("zombies"):
		if is_instance_valid(z) and not (z.get("dead") as bool): out.append((z as Node3D).global_position)
	if _sim != null:
		var focus: Variant = _sim.get("_focus")
		out.append_array(_sim.call("record_points", focus if focus != null else Vector3.ZERO, 260.0) as Array[Vector3])
	return out

func _on_shot(from: Vector3, to: Vector3, hit: Dictionary) -> void:
	if _sim != null and (hit.is_empty() or not (hit.get("collider") as Object).has_method("hit")):      # the bullet went on: it may hit a crowd record on its line
		var dmg := 1.0
		var stats: Variant = _wired.get("stats") if _wired != null else null
		if stats != null: dmg = (stats as Object).get("damage") as float
		_sim.call("shoot", from, to, dmg)
	noise("shot_suppressed" if (_wired != null and (_wired.get("suppressed") as bool)) else "shot", from)

# The one way sound reaches zombies: a noise `id` (see sound_table.tres) at `pos`, optionally from a `source` (its noise_mult scales it). Merged with others in the same tick.
func noise(id: String, pos: Vector3, source: Object = null) -> void:
	if _table == null: _table = load("res://enemies/sound_table.tres") as Resource
	var l := _table.call("loudness", id) as float
	if source != null and is_instance_valid(source):                    # stealth stance: a sneaking source is quieter (noise_mult on squad / RTS units)
		var nm: Variant = source.get("noise_mult")
		if nm != null: l *= clampf(nm as float, 0.05, 3.0)
	if l <= 0.0: return
	SignalGrid.deposit(pos, l, (load("res://enemies/zombie.tres") as Resource).get("signal_halflife") as float)     # the signal map (Behaviour)
	_noise_n += 1
	_recent.append([pos, Time.get_ticks_msec() * 0.001])
	if _recent.size() > 24: _recent.pop_front()
	alert(pos, l)

# Spawn `count` zombies over several frames instead of one: each costs a few ms to build, so 50 at once is a freeze.
# At least one per frame, then as many as fit in `spawn_budget_ms`. Returns nothing; watch main.zombies.
var spawn_budget_ms: float = 2.5
var _spawn_q: Array = []               # [remaining, around, rmin, rmax]
func spawn_over_frames(count: int, around: Vector3, rmin: float, rmax: float) -> void:
	_spawn_q.append([count, around, rmin, rmax, 0])
var _spot_q: Array[Vector3] = []
func queue_spots(spots: Array) -> void: for s in spots: _spot_q.append(s as Vector3)
func spawning() -> int:
	var n := _spot_q.size()
	for q: Array in _spawn_q: n += q[0] as int
	return n

func _process(dt: float) -> void:
	if not _spot_q.is_empty():                                              # queued spots: at least one per frame, then as many as the budget allows
		var t1 := Time.get_ticks_usec()
		while not _spot_q.is_empty():
			get_parent().call("spawn_zombie_at", _spot_q.pop_front())
			if (Time.get_ticks_usec() - t1) / 1000.0 > spawn_budget_ms: break
	if not _spawn_q.is_empty():
		var t0 := Time.get_ticks_usec()
		while not _spawn_q.is_empty():
			var q := _spawn_q[0] as Array
			var made := get_parent().call("spawn_zombies", 1, q[1], q[2], q[3]) as int
			if made > 0: q[0] = (q[0] as int) - 1
			if made > 0 and q.size() > 4: q[4] = 0
			if made == 0: q[4] = (q[4] as int) + 1
			if (q[0] as int) <= 0 or (q[4] as int) >= 8: _spawn_q.pop_front()   # done, or 8 failures in a row: no free spot, drop the rest
			if (Time.get_ticks_usec() - t0) / 1000.0 > spawn_budget_ms: break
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
	if _sim == null: _sim = (load("res://sim/zombie_sim.gd") as GDScript).call("of", main) as Node        # the world sim of zombie records
	if _pop == null: _pop = (load("res://enemies/population.gd") as GDScript).call("of", main) as Node      # the street population starts with the horde manager
	var mc := 0
	for z: Node3D in live: if (z.get("genes") as Dictionary).get("mutant", &"") != &"": mc += 1
	mutants_alive = mc
	var pp := pl.global_position
	var cam := get_viewport().get_camera_3d()             # the ACTIVE camera (RTS or player): in_view below is about what it sees
	var rts := (main.get("rts") as bool)                   # RTS view: everything is small on screen, so every zombie takes the cheap tier (slow animation, no shadow) but is still drawn
	var refs: Array = []                                                  # places that keep zombies awake besides the player (beyond the fog from ALL of them a zombie sleeps)
	if rts and cam != null:
		var fwd := -cam.global_basis.z
		refs.append(cam.global_position + fwd * (cam.global_position.y / maxf(-fwd.y, 0.05)) if fwd.y < -0.05 else cam.global_position)   # where the RTS camera looks at the ground
	for u in (main.get("squad") as Array):
		if is_instance_valid(u) and not (u.get("dead") as bool): refs.append((u as Node3D).global_position)
	var keyed: Array = []                                                 # [distance squared, zombie], nearest first after the sort
	keyed.resize(live.size())
	for k in live.size():
		var d2 := live[k].global_position.distance_squared_to(pp)
		if rts: for q in refs: d2 = minf(d2, live[k].global_position.distance_squared_to(q as Vector3))      # RTS: the nearest of player / squad / camera focus gets the budget
		keyed[k] = [d2, live[k]]
	keyed.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as float) < (b[0] as float))
	var scoped := force_scoped or (cam != null and cam.fov < 55.0 and not rts)            # looking through a scope (ADS narrows the view): whatever is in the view stays collided at any range
	main.set_meta("scoped_view", scoped)
	body_grid.clear()
	var dm := PackedFloat32Array(); dm.resize(keyed.size())
	for rank in keyed.size():
		var z := keyed[rank][1] as Node3D
		var p := z.global_position
		var in_view := cam == null or cam.is_position_in_frustum(p + Vector3(0, 1.0, 0))
		var dmin := sqrt(keyed[rank][0] as float)                         # how close the nearest thing that matters is: the player, the RTS view, any squad member
		for q in refs: dmin = minf(dmin, p.distance_to(q as Vector3))
		z.call("apply_tier", rank, dmin if rts else sqrt(keyed[rank][0] as float), in_view, dmin)     # RTS: tier by distance to the nearest of squad / where the camera looks, so what the player watches is smooth (the 5-8 Hz tier is for far ones only)
		dm[rank] = dmin
		body_grid.add(z)
	# Soft separation from the shared grid (docs/design-body-collision.md): full every tick within the clear fog radius, every 3rd tick
	# (staggered) out to twice that, none beyond (far zombies are not collided at all).
	var t_sep := Time.get_ticks_usec()
	_sep_tick += 1
	var clear_r := float(main.get_meta("fog_clear_m", 30.0))
	for rank in keyed.size():
		var z := keyed[rank][1] as Node3D
		var dd := dm[rank]
		if scoped and cam.is_position_in_frustum(z.global_position + Vector3(0, 1.0, 0)): z.set("crowd_push", body_grid.push_at(z.global_position, z, PUSH_R))
		elif (dd < clear_r and (rank + _sep_tick) % 2 == 0) or (dd >= clear_r and dd < clear_r * 2.0 and (rank + _sep_tick) % 3 == 0): z.set("crowd_push", body_grid.push_at(z.global_position, z, PUSH_R))      # near: every other tick (0.4 s) per zombie, staggered; mid: every 3rd
		elif dd >= clear_r * 2.0: z.set("crowd_push", Vector3.ZERO)
	var plr := main.get("player") as Node
	if plr != null and plr.has_method("push_out") and not (plr.get("dead") as bool):      # the player is a body too: zombies press on him softly, he never gets trapped (player.gd caps the push)
		var bp: Vector3 = plr.call("body_pos")
		plr.call("push_out", body_grid.push_at(bp, plr as Node3D, 0.7) * 1.2)      # contact only (two 0.35 m radii): a zombie at melee range 0.8-1.0 m must not keep shoving the player
	sep_ms = (Time.get_ticks_usec() - t_sep) / 1000.0
	var d := darkness()                                                   # lit and noisy places lure zombies at night
	if d > 0.3 and not _lights.is_empty() and not live.is_empty():
		var st := load("res://enemies/zombie.tres") as Resource
		var now := Time.get_ticks_msec() * 0.001
		for id: int in _lights:
			var l := _lights[id] as Dictionary
			if not (l["lure"] as bool): continue
			var noisy := false
			for r: Array in _recent: if now - (r[1] as float) < 20.0 and (r[0] as Vector3).distance_to(l["pos"] as Vector3) < 15.0: noisy = true
			if noisy and randf() < (st.get("light_lure_chance") as float) * d: alert(l["pos"] as Vector3, st.get("light_lure_radius") as float)
	if not _alerts.is_empty():                                            # alerts: one pass over the zombies for all queued
		for z: Node3D in live:
			for a: Array in _alerts: z.call("hear", a[0], a[1])
		_alerts.clear()
