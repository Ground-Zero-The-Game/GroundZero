extends Node
# World sim for zombies (docs/world-sim.md, S2/S3): zombies are DATA RECORDS first (sim/zombie_records.gd).
#  - Records live on the whole map and move by cheap math along the street lanes of world/zones.gd, zone by zone, on a slow tick
#    spread over frames (near zones twice a second, far zones every few seconds), inside a per-frame time budget.
#  - Records without an actor are drawn by sim/crowd_render.gd (one multimesh per zone): hundreds in view, no physics, no scripts.
#  - Records near the player/camera (sim_near metres, at most sim_near_max) are PROMOTED to real zombie actors (enemies/zombie.gd:
#    skeleton, AI, hit zones) and written back when they leave (DEMOTED, 1.3 x the distance: no flicker).
#  - Noise (Horde.noise) and gunshots reach the records: `noise(pos, radius)` sends records to the spot; `shoot(from, to, dmg)` hits
#    records on the line of fire, so the crowd can be shot without a body for each zombie.
# Off in headless runs (tests, CI) unless `force` is set; flat levels without a zone table get a synthetic street lattice.
const Records := preload("res://sim/zombie_records.gd")
const Render := preload("res://sim/crowd_render.gd")
const SignalGrid := preload("res://enemies/signal_grid.gd")
const Art := preload("res://core/art.gd")
const MIN := Vector2(-320.0, -320.0)
const ZONE := 64.0
const N := 10
const SPACING := 16.0                   # street node spacing of the synthetic lattice
var force: bool = false
var r := Records.new()
var render: Node3D
var now: float = 0.0
var seed_world: int = 20241220
var ticks: int = 0                      # zone ticks done (tests, F3)
var tick_ms: float = 0.0                # sim time spent last frame
var promoted: int = 0
var demoted: int = 0
var killed: int = 0
var _st: Resource
var _main: Node
var _zlist: Array[PackedInt32Array] = []      # zone id -> record ids
var _znext := PackedFloat32Array()
var _zcenter := PackedVector3Array()
var _zdraw := PackedByteArray()               # 1 = drawn right now (a chunk exists or should)
var _zdirty := PackedByteArray()
var _node_pos := PackedVector3Array()
var _node_links: Array[PackedInt32Array] = []
var _zone_nodes: Array[PackedInt32Array] = []
var _actors := {}                             # record id -> zombie actor node
var _cursor: int = 0
var _slow: float = 0.0
var _focus := Vector3.ZERO
var _keys: Array[String] = []
var _kinds: Array = []                       # the special zombie kinds from the stats (brute, screamer...)
var _ready_ok: bool = false
var _start := Vector3.INF                    # where the player began: the safe start area
var _t_start: float = 0.0
var _calm_until: float = 0.0
var _kill_times: Array[float] = []
var _recycle_t: float = 0.0
var recycled: int = 0                        # crowd zombies moved out of the bubble (tests, F3)
var recycle_min_dist: float = 1e9            # the closest any recycled zombie was placed to the player (tests: must stay >= 45 m)

static func of(host: Node) -> Node:
	var n := host.get_tree().get_first_node_in_group("zombie_sim")
	if n == null:
		n = (load("res://sim/zombie_sim.gd") as GDScript).new(); host.add_child(n)
	return n

func _init() -> void: add_to_group("zombie_sim")

func active() -> bool:
	return _ready_ok and (force or DisplayServer.get_name() != "headless") and (_st.get("sim_enabled") as bool)

# Eye-level visibility in the street fog (Atmosphere's fog_visibility meta); the hard fog end when it is not published.
func fog_vis() -> float:
	if _main.has_meta("fog_visibility"): return clampf(_main.get_meta("fog_visibility") as float, 20.0, 600.0)
	return fog_end()
func fog_end() -> float: return clampf(_main.get_meta("fog_end", 150.0) as float, 60.0, 600.0)

func _ready() -> void:
	_st = load("res://enemies/zombie.tres") as Resource
	_main = get_parent()
	_keys.assign(Render.crowd_keys())
	_kinds = (_st.get("mutants") as Dictionary).keys()
	_build_tables()
	render = Render.new(); add_child(render)
	render.h_min = _st.get("height_min") as float; render.h_max = _st.get("height_max") as float
	_generate()
	var dr: Variant = _main.get("data_reload")
	if dr != null: (dr as Object).connect("reloaded", _on_data_reloaded)
	await render.build_mesh(load("res://core/art.gd") as GDScript)          # chunks wait for the baked mesh
	_ready_ok = true

# ---- zone / street tables: from the level's world/zones.gd when it has one, else a synthetic lattice -------------------------
func zone_of(x: float, z: float) -> int:
	var ix := clampi(floori((x - MIN.x) / ZONE), 0, N - 1); var iz := clampi(floori((z - MIN.y) / ZONE), 0, N - 1)
	return iz * N + ix

func _build_tables() -> void:
	_zlist.clear(); _zone_nodes.clear()
	for i in N * N:
		_zlist.append(PackedInt32Array()); _zone_nodes.append(PackedInt32Array())
	_znext.resize(N * N); _zdraw.resize(N * N); _zdirty.resize(N * N); _zcenter.resize(N * N)
	var lv: Object = _main.get("level")
	var zt: Variant = lv.get("zones") if lv != null else null
	if zt != null:
		for i in N * N: _zcenter[i] = ((zt as Object).get("zones") as Array)[i]["center"] as Vector3
		for sn: Dictionary in ((zt as Object).get("street_nodes") as Array):
			_node_pos.append(sn["pos"] as Vector3); _node_links.append(PackedInt32Array(sn["links"] as Array))
			_zone_nodes[zone_of((sn["pos"] as Vector3).x, (sn["pos"] as Vector3).z)].append(sn["id"] as int)
		for i in N * N: _zdensity.append(((zt as Object).get("zones") as Array)[i]["density"] as float)
	else:
		var nx := int(ZONE * N / SPACING)
		for iz in nx:
			for ix in nx:
				var p := Vector3(MIN.x + (ix + 0.5) * SPACING, 0.0, MIN.y + (iz + 0.5) * SPACING)
				var id := _node_pos.size()
				_node_pos.append(p)
				var l := PackedInt32Array()
				if ix > 0: l.append(id - 1)
				if ix < nx - 1: l.append(id + 1)
				if iz > 0: l.append(id - nx)
				if iz < nx - 1: l.append(id + nx)
				_node_links.append(l)
				_zone_nodes[zone_of(p.x, p.z)].append(id)
		for i in N * N:
			_zcenter[i] = Vector3(MIN.x + (i % N + 0.5) * ZONE, 0.0, MIN.y + (i / N + 0.5) * ZONE)
			_zdensity.append(0.25 + 0.75 * float(((i * 73856093) ^ (i * 19349663)) & 0xFFFF) / 65535.0)
var _zdensity: Array[float] = []

# Throw the records away and make them again (a different density, a new level, or the scale measurements).
func regenerate(per_zone: int = -1) -> void:
	if per_zone >= 0: _st.set("sim_per_zone", per_zone)
	for zid in _zlist.size(): _zlist[zid].resize(0)
	r = Records.new()
	_generate()

# Data hot reload (F4): zombie.tres changed on disk, so re-read what this system cached; a new crowd size makes the records again.
var _gen_per_zone: int = -1
var _gen_chance: float = -1.0
func _on_data_reloaded(paths: Array) -> void:
	for p: String in paths:
		if not p.ends_with("zombie.tres"): continue
		_st = load("res://enemies/zombie.tres") as Resource
		render.h_min = _st.get("height_min") as float; render.h_max = _st.get("height_max") as float
		if (_st.get("sim_per_zone") as int) != _gen_per_zone or not is_equal_approx(_st.get("mutant_chance") as float, _gen_chance): regenerate()
		return

func _generate() -> void:
	_gen_per_zone = _st.get("sim_per_zone") as int; _gen_chance = _st.get("mutant_chance") as float
	var per := _st.get("sim_per_zone") as int
	var hp := _st.get("max_hp") as float
	var idle_share := _st.get("sim_idle_share") as float
	for zid in N * N:
		var nodes := _zone_nodes[zid]
		if nodes.is_empty(): continue
		var rng := RandomNumberGenerator.new(); rng.seed = seed_world ^ (zid * 7919)
		var n := roundi(float(per) * _zdensity[zid])
		var last_v := -1
		for i in n:
			var nid := nodes[rng.randi() % nodes.size()]
			var p := _node_pos[nid]
			var vv := rng.randi() % _keys.size()
			if i > 0 and vv == last_v: vv = (vv + 1 + rng.randi() % (_keys.size() - 1)) % _keys.size()       # no two neighbours in the list share a look
			last_v = vv
			var id := r.add(p.x + rng.randf_range(-3.0, 3.0), p.y, p.z + rng.randf_range(-3.0, 3.0), zid, nid, vv, hp, rng.randi() | 1)
			r.t_next[id] = rng.randf_range(0.0, 3.0)
			if rng.randf() < (_st.get("mutant_chance") as float) and not _kinds.is_empty():
				r.special[id] = 1 + rng.randi() % _kinds.size()
				r.hp[id] = hp * float(((_st.get("mutants") as Dictionary)[_kinds[r.special[id] - 1]] as Dictionary).get("hp", 1.0))
			r.height[id] = rng.randf_range(_st.get("height_min") as float, _st.get("height_max") as float)
			r.mode[id] = Records.IDLE if rng.randf() < idle_share else Records.WANDER
			_zlist[zid].append(id)
		_znext[zid] = rng.randf_range(0.0, 2.0)
		_zdirty[zid] = 1
	_make_roaming_hordes()

# ---- hordes (the snowball) -----------------------------------------------------------------------------------------------------
# One record per horde: {id, kind ("zombie"; a pack of dogs would set its own), members: PackedInt32Array, x, z, node, tx, tz, state "roam"|"chase", lost: seconds without the player in range}.
# Updated every 0.5 s (never per zombie per frame): the members just get a target (the horde's wander point, or the player).
var hordes := {}
var _horde_id: int = 0
var _horde_t: float = 0.0
var horde_joined: int = 0                    # total zombies that joined a surge (tests, F3)
signal horde_locked(id: int, size: int)

func horde_count() -> int: return hordes.size()
func horde_size(id: int) -> int: return (hordes[id]["members"] as PackedInt32Array).size() if hordes.has(id) else 0

# Gathers up to n loose records within 40 m of `center` into a new roaming horde. Returns its id (0 if nobody was near).
func make_horde(center: Vector3, n: int, kind: String = "zombie") -> int:
	var picks: Array = []
	for zid in N * N:
		var c := _zcenter[zid]
		if Vector2(c.x - center.x, c.z - center.z).length() > 40.0 + ZONE * 0.75: continue
		for id in _zlist[zid]:
			if r.horde[id] != 0 or r.actor[id] != 0 or r.alive[id] == 0: continue
			var d := Vector2(r.x[id] - center.x, r.z[id] - center.z).length()
			if d < 40.0: picks.append([d, id])
	if picks.size() < 3: return 0
	picks.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as float) < (b[0] as float))
	_horde_id += 1
	var mem := PackedInt32Array()
	for e: Array in picks.slice(0, n): mem.append(e[1] as int); r.horde[e[1] as int] = _horde_id
	var nid := _nearest_node(center.x, center.z, zone_of(center.x, center.z))
	hordes[_horde_id] = {"id": _horde_id, "members": mem, "x": center.x, "z": center.z, "node": nid, "tx": center.x, "tz": center.z, "state": "roam", "lost": 0.0, "kind": kind}
	return _horde_id

# A horde made on demand (the debug horde, a scripted event): one record per spot, all members of one roaming horde. Only the nearest become real
# zombies (promotion, the actor cap), the rest are numbers drawn from the crowd MultiMesh: 150 of them cost the same as 40. Returns how many were made.
func add_horde(spots: Array) -> int:
	if spots.size() < 3: return 0
	var rng := RandomNumberGenerator.new(); rng.randomize()
	var hp := _st.get("max_hp") as float
	_horde_id += 1
	var mem := PackedInt32Array(); var cx := 0.0; var cz := 0.0
	for sp: Vector3 in spots:
		var zid := zone_of(sp.x, sp.z)
		var nid := _nearest_node(sp.x, sp.z, zid)
		var id := r.add(sp.x, sp.y, sp.z, zid, nid, rng.randi() % _keys.size(), hp, rng.randi() | 1)
		r.height[id] = rng.randf_range(_st.get("height_min") as float, _st.get("height_max") as float)
		r.mode[id] = Records.HORDE; r.horde[id] = _horde_id; r.t_next[id] = now + 60.0
		_zlist[zid].append(id); _zdirty[zid] = 1; mem.append(id); cx += sp.x; cz += sp.z
	var center := Vector3(cx / spots.size(), 0.0, cz / spots.size())
	hordes[_horde_id] = {"id": _horde_id, "members": mem, "x": center.x, "z": center.z, "node": _nearest_node(center.x, center.z, zone_of(center.x, center.z)), "tx": center.x, "tz": center.z, "state": "roam", "lost": 0.0, "kind": "zombie"}
	return mem.size()

func _make_roaming_hordes() -> void:
	hordes.clear(); _horde_id = 0
	var rng := RandomNumberGenerator.new(); rng.seed = seed_world ^ 0x484f
	var want := _st.get("horde_count") as int
	var sz := _st.get("horde_start") as Vector2i
	var tries := 0
	while hordes.size() < want and tries < want * 12:
		tries += 1
		var zid := rng.randi() % (N * N)
		var nodes := _zone_nodes[zid]
		if nodes.is_empty(): continue
		var p := _node_pos[nodes[rng.randi() % nodes.size()]]
		make_horde(p, rng.randi_range(sz.x, sz.y))

func disband_horde(id: int) -> void:
	if not hordes.has(id): return
	for rid: int in (hordes[id]["members"] as PackedInt32Array):
		if r.alive[rid] != 0 and r.horde[rid] == id: r.horde[rid] = 0; r.mode[rid] = Records.WANDER; r.t_next[rid] = 0.0
	hordes.erase(id)

func lock_horde(id: int, pl: Node3D) -> void:
	if not hordes.has(id): return
	var h: Dictionary = hordes[id]
	h["state"] = "chase"; h["lost"] = 0.0
	var w := _st.get("horde_surge_window") as float
	for rid: int in (h["members"] as PackedInt32Array):
		r.go_at[rid] = now + r.rnd(rid) * w                 # one surge: everybody starts within a short window, each at its own gait
	horde_locked.emit(id, (h["members"] as PackedInt32Array).size())
	var hud: Variant = _main.get("hud_ui")
	if hud != null and (hud as Object).has_method("toast"): (hud as Object).call("toast", "A horde has locked on to you (%d)" % (h["members"] as PackedInt32Array).size(), 3.0)

func _hordes_tick(dt: float, pl: Node3D) -> void:
	if hordes.is_empty(): return
	var pp := pl.global_position
	var dead := bool(pl.get("dead"))
	var sense := _st.get("horde_sense") as float
	var pick := _st.get("horde_pickup") as float
	var cap := _st.get("horde_max") as int
	var rm := _st.get("horde_roam_speed") as float
	var gone: Array = []
	for id: int in hordes.keys():
		var h: Dictionary = hordes[id]
		var mem := h["members"] as PackedInt32Array
		var keep := PackedInt32Array(); var cx := 0.0; var cz := 0.0
		for rid in mem:
			if r.alive[rid] != 0 and r.horde[rid] == id: keep.append(rid); cx += r.x[rid]; cz += r.z[rid]
		if keep.size() < 3: gone.append(id); continue
		h["members"] = keep; mem = keep
		cx /= float(keep.size()); cz /= float(keep.size())
		var dp := Vector2(cx - pp.x, cz - pp.z).length()
		if h["state"] == "roam":
			var tx := h["tx"] as float; var tz := h["tz"] as float
			if Vector2(tx - h["x"], tz - h["z"]).length() < 3.0 or Vector2(tx - cx, tz - cz).length() < 6.0:      # arrived: pick the next lane
				var nid := h["node"] as int
				var links: PackedInt32Array = _node_links[nid] if nid >= 0 and nid < _node_links.size() else PackedInt32Array()
				if not links.is_empty():
					var nn := links[randi() % links.size()]
					var loud: Vector3 = SignalGrid.strongest(Vector3(h["x"] as float, 0.0, h["z"] as float), 200.0, _st.get("signal_min") as float, _st.get("signal_halflife") as float)
					if loud != Vector3.INF:                                       # the loudest recent noise within 200 m draws a roaming horde: take the linked lane that ends nearest to it (no flanking)
						var bd := 1e18
						for ln in links:
							var dd := Vector2(_node_pos[ln].x - loud.x, _node_pos[ln].z - loud.z).length_squared()
							if dd < bd: bd = dd; nn = ln
					h["node"] = nn; h["tx"] = _node_pos[nn].x; h["tz"] = _node_pos[nn].z
			var lx := h["x"] as float; var lz := h["z"] as float
			var ddx := (h["tx"] as float) - lx; var ddz := (h["tz"] as float) - lz
			var dl := maxf(sqrt(ddx * ddx + ddz * ddz), 0.01)
			var stp := minf(rm * dt, dl)
			h["x"] = lx + ddx / dl * stp; h["z"] = lz + ddz / dl * stp
			for rid in mem:
				r.mode[rid] = Records.HORDE; r.tx[rid] = (h["x"] as float) + (r.rnd(rid) - 0.5) * 12.0; r.tz[rid] = (h["z"] as float) + (r.rnd(rid) - 0.5) * 12.0; r.t_next[rid] = now + 60.0
				_znext[r.zone[rid]] = minf(_znext[r.zone[rid]], now + 0.5)
			if not dead and (_st.get("horde_lock_enabled") as bool) and not is_calm() and dp < sense and Vector2(cx - _start.x, cz - _start.z).length() > (_st.get("sim_safe_start") as float): lock_horde(id, pl)
		else:
			h["x"] = cx; h["z"] = cz
			for rid in mem:
				r.mode[rid] = Records.CHASE; r.tx[rid] = pp.x + (r.rnd(rid) - 0.5) * 10.0; r.tz[rid] = pp.z + (r.rnd(rid) - 0.5) * 10.0; r.t_next[rid] = now + 60.0
				_znext[r.zone[rid]] = minf(_znext[r.zone[rid]], now + 0.5)
			# the snowball: any loose crowd zombie near the path (centroid -> player) joins and takes the target
			if mem.size() < cap:
				var steps := clampi(int(dp / 20.0), 1, 12)
				for k in steps + 1:
					var f := float(k) / float(steps)
					var sx := cx + (pp.x - cx) * f; var sz := cz + (pp.z - cz) * f
					if k > 0 and Vector2(sx - pp.x, sz - pp.z).length() < 50.0: break               # near the player the surge is already there
					var z0 := zone_of(sx, sz)
					for dz in [-1, 0, 1]:
						for dx in [-1, 0, 1]:
							var zz: int = z0 + dz * N + dx
							if zz < 0 or zz >= N * N: continue
							for rid in _zlist[zz]:
								if r.horde[rid] != 0 or r.actor[rid] != 0 or r.alive[rid] == 0 or mem.size() >= cap: continue
								if Vector2(r.x[rid] - sx, r.z[rid] - sz).length() < pick:
									r.horde[rid] = id; mem.append(rid); horde_joined += 1
									r.go_at[rid] = now + r.rnd(rid) * (_st.get("horde_surge_window") as float)
				h["members"] = mem
			if dead or dp > sense * 2.5:
				h["lost"] = (h["lost"] as float) + dt
				if (h["lost"] as float) > (_st.get("horde_lose_s") as float): gone.append(id)
			else: h["lost"] = 0.0
	for id in gone: disband_horde(id)

# ---- breathing room ----------------------------------------------------------------------------------------------------------
# Crowd zombies (records, with or without an actor) are never allowed to crowd the player: within sim_cap_radius of him there are at most
# sim_cap_near (sim_cap_calm in a calm spell), and none within sim_safe_start of where he began. The excess is moved to a street spot at
# least sim_recycle_min away (beyond the fog), so they walk in from the distance instead of appearing next to him.
func is_calm() -> bool: return now < _calm_until or (now - _t_start) < (_st.get("sim_start_calm_s") as float)

func note_kill() -> void:
	_kill_times.append(now)
	var w := _st.get("sim_calm_window") as float
	while not _kill_times.is_empty() and now - _kill_times[0] > w: _kill_times.pop_front()
	if _kill_times.size() >= (_st.get("sim_calm_kills") as int): _calm_until = now + (_st.get("sim_calm_s") as float); _kill_times.clear()

func _recycle(initial: bool) -> void:
	var pl := _main.get("player") as Node3D
	if pl == null: return
	var pp := pl.global_position
	var radius := _st.get("sim_cap_radius") as float
	var cap := (_st.get("sim_cap_calm") as int) if is_calm() else (_st.get("sim_cap_near") as int)
	var safe := _st.get("sim_safe_start") as float
	var calm := is_calm()
	var minnear := _st.get("sim_min_near") as float
	var near_ids: Array = []
	for zid in N * N:
		var c := _zcenter[zid]
		if Vector2(c.x - pp.x, c.z - pp.z).length() > maxf(radius, safe) + ZONE * 0.75 + 70.0: continue
		for id in _zlist[zid]:
			if r.alive[id] == 0: continue
			if r.horde[id] != 0 and hordes.has(r.horde[id]) and hordes[r.horde[id]]["state"] == "chase": continue          # a surge that locked on is allowed to arrive (the actor cap and attacker slots limit what reaches him)
			var d := Vector2(r.x[id] - pp.x, r.z[id] - pp.z).length()
			var ds := Vector2(r.x[id] - _start.x, r.z[id] - _start.z).length() if _start != Vector3.INF else 1e9
			if ds < safe and (now - _t_start) < 600.0: near_ids.append([-1.0, id])        # in the safe start area: always moved out (for the first ten minutes)
			elif calm and d < minnear: near_ids.append([-1.0, id])                       # calm: nobody within sim_min_near
			elif d < radius: near_ids.append([d, id])
	var inside := 0
	for e: Array in near_ids: if (e[0] as float) >= 0.0: inside += 1
	var excess := inside - cap
	near_ids.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as float) > (b[0] as float))      # the safe-area ones first (-1 sorts last: handle separately), then the farthest of the bubble
	var move: Array = []
	for e: Array in near_ids: if (e[0] as float) < 0.0: move.append(e[1])
	for e: Array in near_ids:
		if excess <= 0: break
		if (e[0] as float) >= 0.0: move.append(e[1]); excess -= 1
	var rng := RandomNumberGenerator.new(); rng.seed = int(now * 1000.0) ^ move.size()
	var far := maxf(_st.get("sim_recycle_min") as float, fog_end() * 1.05)
	for id: int in move:
		if r.actor[id] != 0: continue                                       # a real zombie is demoted first (it leaves with the bubble), not teleported
		_relocate(id, pp, far, rng)

func _relocate(id: int, pp: Vector3, far: float, rng: RandomNumberGenerator) -> void:
	for t in 24:
		var zid := rng.randi() % (N * N)
		var nodes := _zone_nodes[zid]
		if nodes.is_empty(): continue
		var nid := nodes[rng.randi() % nodes.size()]
		var p := _node_pos[nid]
		var d := Vector2(p.x - pp.x, p.z - pp.z).length()
		if d < far or d > far + 260.0: continue
		if _start != Vector3.INF and Vector2(p.x - _start.x, p.z - _start.z).length() < (_st.get("sim_safe_start") as float): continue
		_remove_from_zone(id); r.horde[id] = 0
		r.x[id] = p.x; r.y[id] = p.y; r.z[id] = p.z; r.zone[id] = zid; r.node[id] = nid; r.mode[id] = Records.WANDER; r.vx[id] = 0.0; r.vz[id] = 0.0; r.t_next[id] = 0.0
		_zlist[zid].append(id); _zdirty[zid] = 1
		recycled += 1; recycle_min_dist = minf(recycle_min_dist, d)
		return
	r.hp[id] = 0.0
	_remove_from_zone(id); r.kill(id)                                       # nowhere far enough (tiny levels): the crowd just thins

# ---- per frame ------------------------------------------------------------------------------------------------------------
func _process(dt: float) -> void:
	if not active(): return
	now += dt
	var pl := _main.get("player") as Node3D
	if pl != null:
		if _start == Vector3.INF: _start = pl.global_position; _t_start = now; _recycle(true)
		elif now - _t_start < 30.0 and Vector2(pl.global_position.x - _start.x, pl.global_position.z - _start.z).length() > 25.0:
			_start = pl.global_position; _t_start = now; _recycle(true)            # the player was moved right after the start (a region start, a teleport): the quiet start follows him
		_horde_t -= dt
		if _horde_t <= 0.0: _horde_t = 0.5; _hordes_tick(0.5, pl)
		_recycle_t -= dt
		if _recycle_t <= 0.0: _recycle_t = 1.0; _recycle(false)
	var t0 := Time.get_ticks_usec()
	var budget := (_st.get("sim_budget_ms") as float) * 1000.0
	_slow -= dt
	if _slow <= 0.0:
		_slow = 0.25
		_focus_update()
		_draw_set()
		_demote_promote()
	var tn := _st.get("sim_tick_near") as float; var tf := _st.get("sim_tick_far") as float
	var zc := N * N
	for k in zc:
		var zid := (_cursor + k) % zc
		if _zdirty[zid] != 0 and _zdraw[zid] != 0:
			_zdirty[zid] = 0; render.update_zone(zid, _zlist[zid], r, now, _zcenter[zid])
		if now >= _znext[zid]:
			_tick_zone(zid, tn if _zdraw[zid] != 0 else tf)
			_znext[zid] = now + (tn if _zdraw[zid] != 0 else tf) * (0.9 + float(zid % 7) * 0.03)
		if Time.get_ticks_usec() - t0 > budget: _cursor = (zid + 1) % zc; break
	tick_ms = (Time.get_ticks_usec() - t0) / 1000.0

func _focus_update() -> void:
	var cam := get_viewport().get_camera_3d()
	if (_main.get("rts") as bool) and cam != null:
		var f := -cam.global_basis.z
		_focus = cam.global_position + f * (cam.global_position.y / maxf(-f.y, 0.05)) if f.y < -0.05 else cam.global_position
	else:
		var pl := _main.get("player") as Node3D
		if pl != null: _focus = pl.global_position

# Which zones are drawn now: within fog end x share + half a zone of the focus. Chunks of zones that left are freed.
func _draw_set() -> void:
	var rng := minf(fog_end(), fog_vis() * 1.5) * (_st.get("sim_draw_share") as float) + ZONE * 0.7      # silhouettes fade by 0.6x the visibility: nothing past 1.5x is seen
	render.draw_range = rng
	render.focus = _focus; render.cull_range = minf(fog_end() * 1.1 + 8.0, rng)       # per record: nothing is written beyond the fog (a whole 64 m zone used to be drawn)
	for zid in N * N:
		var c := _zcenter[zid]
		var near := Vector2(c.x - _focus.x, c.z - _focus.z).length() < rng
		if near and _zdraw[zid] == 0: _zdraw[zid] = 1; _zdirty[zid] = 1
		elif not near and _zdraw[zid] != 0:
			_zdraw[zid] = 0
			if render.has_chunk(zid): render.drop_zone(zid)

# ---- the zone tick: cheap math on records ------------------------------------------------------------------------------------
func _tick_zone(zid: int, dt: float) -> void:
	ticks += 1
	var ids := _zlist[zid]
	var moved := false
	var leave: Array = []                                  # records that crossed into another zone: [id, new zone]
	var i := 0
	while i < ids.size():
		var id := ids[i]; i += 1
		if r.actor[id] != 0 or r.alive[id] == 0: continue
		var m := r.mode[id]
		if m == Records.IDLE:
			if now >= r.t_next[id]:                       # now and then an idle zombie starts wandering (deterministic from its own seed)
				r.t_next[id] = now + 30.0 + r.rnd(id) * 90.0
				if r.rnd(id) < 0.15: r.mode[id] = Records.WANDER
			continue
		var px := r.x[id]; var pz := r.z[id]
		var dx := r.tx[id] - px; var dz := r.tz[id] - pz
		var dist := sqrt(dx * dx + dz * dz)
		if r.horde[id] != 0 and dist < 1.5:
			r.vx[id] = 0.0; r.vz[id] = 0.0; continue            # a horde member at its spot waits for the next horde update
		if dist < 1.5 or now >= r.t_next[id]:
			if m == Records.WANDER or dist < 1.5:
				if m != Records.WANDER:                  # a noise/horde walker arrived: back to wandering from the nearest lane
					r.mode[id] = Records.WANDER; r.node[id] = _nearest_node(px, pz, zid)
				var nid := r.node[id]
				var links: PackedInt32Array = _node_links[nid] if nid >= 0 and nid < _node_links.size() else PackedInt32Array()
				if links.is_empty(): r.mode[id] = Records.IDLE; r.vx[id] = 0.0; r.vz[id] = 0.0; continue
				var nn := links[int(r.rnd(id) * links.size()) % links.size()]
				r.node[id] = nn
				r.tx[id] = _node_pos[nn].x + (r.rnd(id) - 0.5) * 4.0; r.tz[id] = _node_pos[nn].z + (r.rnd(id) - 0.5) * 4.0
				r.t_next[id] = now + 6.0 + r.rnd(id) * 20.0
				dx = r.tx[id] - px; dz = r.tz[id] - pz; dist = sqrt(dx * dx + dz * dz)
		if dist < 0.01: continue
		if (m == Records.CHASE or m == Records.HORDE) and now < r.go_at[id]:      # heard it, not reacted yet
			r.vx[id] = 0.0; r.vz[id] = 0.0; continue
		var sp := _chase_speed(id) if (m == Records.CHASE or m == Records.HORDE) else 0.6 + 0.5 * float(r.seed_[id] & 7) / 7.0
		var step := minf(sp * dt, dist)
		r.x[id] = px + dx / dist * step; r.z[id] = pz + dz / dist * step
		r.vx[id] = dx / dist * sp; r.vz[id] = dz / dist * sp
		r.yaw[id] = fposmod(atan2(dx, dz), TAU)
		moved = true
		var nz := zone_of(r.x[id], r.z[id])
		if nz != zid: leave.append([id, nz])
	for l: Array in leave:
		var id := l[0] as int
		var idx := _zlist[zid].find(id)
		if idx >= 0: _zlist[zid].remove_at(idx)
		r.zone[id] = l[1] as int; _zlist[l[1] as int].append(id); _zdirty[l[1] as int] = 1
	if moved or _zdirty[zid] != 0: _zdirty[zid] = 1

# Each record has its own gait (from its seed, so it never changes): shamblers 0.8-1.5 m/s, about one in eight a runner at 2.6-3.4 m/s.
func _chase_speed(id: int) -> float:
	var sd := r.seed_[id]
	var g := float((sd >> 3) & 15) / 15.0
	if ((sd >> 8) & 7) == 0: return 2.6 + 0.8 * g
	return 0.8 + 0.7 * g

func _nearest_node(x: float, z: float, zid: int) -> int:
	var best := -1; var bd := 1e18
	for nid in _zone_nodes[zid]:
		var d := Vector2(_node_pos[nid].x - x, _node_pos[nid].z - z).length_squared()
		if d < bd: bd = d; best = nid
	return best

# ---- promotion and demotion ------------------------------------------------------------------------------------------------
func _demote_promote() -> void:
	var near := _st.get("sim_near") as float
	var out := near * (_st.get("sim_demote_factor") as float)
	var f2 := Vector2(_focus.x, _focus.z)
	for id: int in _actors.keys():
		var a: Variant = _actors[id]
		if a == null or not is_instance_valid(a):
			_actors.erase(id); if r.alive[id] != 0: r.actor[id] = 0
			continue
		var z := a as Node3D
		if z.get("dead") as bool:
			_actors.erase(id); r.kill(id); killed += 1; note_kill(); _remove_from_zone(id); continue
		var p := z.global_position
		if Vector2(p.x, p.z).distance_to(f2) > out:                       # left the active area: write back and free the node
			r.x[id] = p.x; r.z[id] = p.z; r.y[id] = p.y; r.hp[id] = z.get("hp") as float; r.actor[id] = 0
			r.mode[id] = Records.WANDER; r.node[id] = _nearest_node(p.x, p.z, zone_of(p.x, p.z)); r.t_next[id] = 0.0
			r.vx[id] = 0.0; r.vz[id] = 0.0
			var nzz := zone_of(p.x, p.z)
			if nzz != r.zone[id]:
				_remove_from_zone(id); r.zone[id] = nzz; _zlist[nzz].append(id)
			_zdirty[r.zone[id]] = 1
			(z as Node).queue_free(); _actors.erase(id); demoted += 1
	var cap := (_st.get("sim_near_max") as int) - _actors.size()
	if cap <= 0: return
	var cands: Array = []
	var calm_now := is_calm()
	var minn := _st.get("sim_min_near") as float
	for zid in N * N:
		var c := _zcenter[zid]
		if Vector2(c.x - f2.x, c.z - f2.y).length() > near + ZONE * 0.75: continue
		for id in _zlist[zid]:
			if r.actor[id] != 0 or r.alive[id] == 0: continue
			var d := Vector2(r.x[id] - f2.x, r.z[id] - f2.y).length()
			if d < near and not (calm_now and d < minn): cands.append([d, id])
	cands.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as float) < (b[0] as float))
	var made := 0
	for c: Array in cands:
		if made >= mini(cap, 2): break                                   # two nodes per tick: a zombie actor costs a few ms to build
		_promote(c[1] as int); made += 1

func _promote(id: int) -> void:
	var z := (load("res://enemies/zombie.gd") as GDScript).new() as CharacterBody3D
	_main.add_child(z)
	z.global_position = Vector3(r.x[id], r.y[id] + 0.2, r.z[id])
	var H := (load("res://enemies/horde.gd") as GDScript).call("of", _main) as Node
	H.set("no_roll", r.special[id] == 0)                                   # the record decides what it is: a regular one never rolls a special, a special always is one
	if r.special[id] > 0: H.set("force_mutant", _kinds[r.special[id] - 1])
	z.set_meta("height", r.height[id])     # the same height the crowd draws it at
	z.call("setup", _main, _st, _key_for(id))
	H.set("no_roll", false)
	z.set("hp", r.hp[id])
	z.rotation.y = r.yaw[id] + PI
	var zs := _main.get("zombies") as Array
	zs.append(z); z.tree_exiting.connect(func() -> void: zs.erase(z))
	if r.mode[id] == Records.WANDER and r.rnd(id) < 0.7: z.call("_wander")
	elif r.mode[id] == Records.CHASE:
		z.set("goal", Vector3(r.tx[id], r.y[id], r.tz[id])); z.set("state", &"search")
	z.set_meta("rec", id)
	r.actor[id] = z.get_instance_id(); _actors[id] = z
	_zdirty[r.zone[id]] = 1
	promoted += 1

# The look a record has when it becomes a real zombie: the crowd's own key, or, inside a map zone with a look pool (enemies/look_zones.gd), a
# look from that pool chosen by the record's seed (so it is the same every time it is promoted).
func _key_for(id: int) -> String:
	var pool := (load("res://enemies/look_zones.gd") as GDScript).call("pool_at", _main, Vector3(r.x[id], 0.0, r.z[id])) as String
	if pool == "": return _keys[r.variant[id]]
	var stems := (load("res://enemies/city_zombie.gd") as GDScript).call("pool", pool) as Array
	if stems.is_empty(): return _keys[r.variant[id]]
	return "chr.zombie.city." + (stems[(r.seed_[id] & 0x7fffffff) % stems.size()] as String)

func _remove_from_zone(id: int) -> void:
	var zid := r.zone[id]
	var idx := _zlist[zid].find(id)
	if idx >= 0: _zlist[zid].remove_at(idx)
	_zdirty[zid] = 1

# ---- the outside world reaches the records -----------------------------------------------------------------------------------
# A noise: records within `radius` (and without an actor: actors hear it themselves) walk to the spot.
func noise(pos: Vector3, radius: float) -> int:
	if not active(): return 0
	var hit := 0
	var inside := 0                                                             # how many records are in earshot (to thin the response)
	for zid in N * N:
		var c := _zcenter[zid]
		if Vector2(c.x - pos.x, c.z - pos.z).length() > radius + ZONE * 0.75: continue
		for id in _zlist[zid]:
			if r.actor[id] == 0 and Vector2(r.x[id] - pos.x, r.z[id] - pos.z).length() <= radius: inside += 1
	var keep := minf(1.0, float(_st.get("sim_noise_max") as int) / maxf(float(inside), 1.0))
	for zid in N * N:
		var c := _zcenter[zid]
		if Vector2(c.x - pos.x, c.z - pos.z).length() > radius + ZONE * 0.75: continue
		for id in _zlist[zid]:
			if r.actor[id] != 0: continue
			var d := Vector2(r.x[id] - pos.x, r.z[id] - pos.z).length()
			if d > radius or d < 3.0: continue
			if r.rnd(id) > keep: continue                                       # a noise rouses only so many (sim_noise_max): the whole street never converges on one shot
			r.mode[id] = Records.CHASE; r.tx[id] = pos.x + (r.rnd(id) - 0.5) * 24.0; r.tz[id] = pos.z + (r.rnd(id) - 0.5) * 24.0     # a scatter around the spot, not one point
			r.go_at[id] = now + r.rnd(id) * (1.0 + 6.0 * d / maxf(radius, 1.0))                                                      # farther ones react later: they arrive over time
			r.t_next[id] = now + 60.0
			hit += 1
		if hit > 0: _znext[zid] = minf(_znext[zid], now + 0.2)                  # react on the next frames, not after the slow tick
	return hit

# A bullet from `from` to `to` hits the first record on its line (a body 0.6 m wide, 1.8 m tall). Returns true if one was hit.
func shoot(from: Vector3, to: Vector3, damage: float) -> bool:
	if not active(): return false
	var seg := to - from; var len2 := Vector2(seg.x, seg.z).length_squared()
	if len2 < 0.01: return false
	var best := -1; var bt := 2.0
	var steps := ceili(sqrt(len2) / (ZONE * 0.5))
	var seen := {}
	for s in steps + 1:
		var p := from + seg * (float(s) / float(maxi(steps, 1)))
		var zid := zone_of(p.x, p.z)
		for dz in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				var zz: int = zid + dz * N + dx
				if zz < 0 or zz >= N * N or seen.has(zz): continue
				seen[zz] = true
				for id in _zlist[zz]:
					if r.actor[id] != 0: continue
					var rx := r.x[id] - from.x; var rz := r.z[id] - from.z
					var t := clampf((rx * seg.x + rz * seg.z) / len2, 0.0, 1.0)
					var ex := from.x + seg.x * t - r.x[id]; var ez := from.z + seg.z * t - r.z[id]
					if ex * ex + ez * ez > 0.36: continue
					var yy := from.y + seg.y * t
					if yy < r.y[id] - 0.1 or yy > r.y[id] + 1.9: continue
					if t < bt: bt = t; best = id
	if best < 0: return false
	if from.distance_to(Vector3(r.x[best], from.y, r.z[best])) < 150.0 and _actors.size() < (_st.get("sim_near_max") as int) + 16:
		_promote(best)                                                    # hit near enough to matter: it becomes a real zombie that flinches, bleeds and dies properly
		var z := _actors.get(best) as Node
		if z != null and is_instance_valid(z):
			z.call("take_hit", damage, seg.normalized(), 0.0, null, Vector3(r.x[best], r.y[best] + 1.4, r.z[best]))
			return true
	r.hp[best] -= damage
	if r.hp[best] <= 0.0:
		_remove_from_zone(best); r.kill(best); killed += 1; note_kill()
	else:
		r.mode[best] = Records.CHASE; r.tx[best] = from.x; r.tz[best] = from.z; r.t_next[best] = now + 60.0
	return true

# Where the crowd is (for the RTS dots): every record with no actor within `radius` of `center` (actors are listed by the horde).
func record_points(center: Vector3, radius: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if not active(): return out
	var r2 := radius * radius
	for zid in N * N:
		var c := _zcenter[zid]
		if Vector2(c.x - center.x, c.z - center.z).length() > radius + ZONE: continue
		for id in _zlist[zid]:
			if r.actor[id] != 0 or r.alive[id] == 0: continue
			if Vector2(r.x[id] - center.x, r.z[id] - center.z).length_squared() < r2: out.append(Vector3(r.x[id], r.y[id], r.z[id]))
	return out

func records_alive() -> int: return r.count
func crowd_drawn() -> int: return render.drawn if render != null else 0       # crowd zombies drawn right now (no actor): the HUD adds them to its count
func actor_count() -> int: return _actors.size()
func chunk_count() -> int: return render.chunk_count()
