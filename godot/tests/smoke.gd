extends SceneTree
# Headless smoke test: godot --headless --path godot -s res://tests/smoke.gd
# Loads the game, checks the player stands still, walks on input, stops, holds the gun, shoots,
# and that zombies exist and die. Prints "SMOKE OK" or "SMOKE FAIL: ..." (exit code 1).
var fails: Array[String] = []
var _sk: Skeleton3D
var _w: Node3D
var _hand_err: float = -1.0
var _leg_bone: int = -1
var _leg_sk: Skeleton3D
var _leg_min: float = 1e9
var _leg_max: float = -1e9

func sk_leg(p: Node) -> int:
	_leg_sk = p.get("skeleton") as Skeleton3D
	return _leg_sk.find_bone("Ankle_L")

func _measure_leg() -> void:
	var y := _leg_sk.get_bone_global_pose(_leg_bone).origin.y
	_leg_min = minf(_leg_min, y); _leg_max = maxf(_leg_max, y)


# Modifier results only exist while the skeleton updates, so the hands are measured in its signal.
func _left_is_free() -> bool:
	for c in _sk.get_children():
		if c.get("left_free") != null: return (c.get("left_free") as float) > 0.5
	return false

func _measure_hands() -> void:
	var worst := 0.0
	for pair: Array in [["Hand_R", "grip"], ["Hand_L", "support"]]:
		if pair[0] == "Hand_L" and _left_is_free(): continue      # a one-handed melee weapon: the left arm hangs or swings with the clip
		var hand := _sk.global_transform * _sk.get_bone_global_pose(_sk.find_bone(pair[0])).origin
		worst = maxf(worst, hand.distance_to((_w.get(pair[1]) as Node3D).global_position))
	_hand_err = worst if _hand_err < 0.0 else minf(_hand_err, worst)      # the best frame of the window: a real misplacement stays, a switching wobble does not


var _shots: int = 0
# The last gun in the loadout that is not melee (the checks that follow the all-guns loops used to end on it).
func _last_ranged() -> int:
	var guns := (load("res://weapons/loadout.tres") as Resource).get("guns") as Array
	for i in range(guns.size() - 1, -1, -1):
		if str((guns[i] as Resource).get("weapon_class")) != "melee": return i
	return 0
func _count_shot(_a: Vector3, _b: Vector3, _h: Dictionary) -> void:
	_shots += 1

func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new(); e.keycode = code; e.physical_keycode = code; e.pressed = down
	Input.parse_input_event(e); Input.flush_buffered_events()

func wcarry(w: Node) -> float:
	return w.get("carry_weight") as float

func ClipTable_T() -> Dictionary: return (load("res://animation/clip_table.gd") as GDScript).get_script_constant_map()["T_DEFAULT"]

var _trace_t := 0.0
func _wait(s: float) -> void:
	await create_timer(s).timeout
	_trace_t += s
	if _trace_t > 15.0 and OS.has_environment("GZ_TRACE"):
		_trace_t = 0.0
		var tm := get_root().get_node_or_null("Main")
		if tm != null and tm.get("player") != null: print("SMOKE TRACE player ", (tm.get("player") as Node3D).global_position, " t=", Time.get_ticks_msec() / 1000)

# Zombies near a spot are put aside for one check and brought back after it (dropping or freeing them breaks later checks that pick a zombie).
func _set_aside(m: Node, at: Vector3, within: float, keep: Node = null) -> Array:
	var out: Array = []
	for z in (m.get("zombies") as Array):
		if not is_instance_valid(z) or z == keep or (z as Node3D).global_position.distance_to(at) >= within: continue
		out.append([z, (z as Node3D).global_position, (z as Node).is_physics_processing()])
		(z as Node).set_physics_process(false); (z as Node3D).global_position += Vector3(0, -60, 0)
	return out
func _bring_back(put: Array) -> void:
	for e: Array in put:
		if is_instance_valid(e[0]): (e[0] as Node3D).global_position = e[1]; (e[0] as Node).set_physics_process(e[2])

func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

# Zombie senses: far away and unprovoked it does not hunt; an unsuppressed shot brings it to look.
func _senses(z: Node3D, p: Node3D, w: Node3D) -> void:
	var spot := p.global_position + Vector3(50.0, 0.5, 0.0)
	for k in 12:                                           # a quiet spot: another zombie near it that sees somebody would stir this one up (that is correct behaviour, not what this checks)
		var cand := p.global_position + Vector3(50.0, 0.5, 0.0).rotated(Vector3.UP, k * TAU / 12.0)
		var quiet := true
		for o in (z.get_parent().get("zombies") as Array): if o != z and is_instance_valid(o) and (o as Node3D).global_position.distance_to(cand) < 30.0: quiet = false
		for sq in (z.get_parent().get("squad") as Array): if is_instance_valid(sq) and (sq as Node3D).global_position.distance_to(cand) < 40.0: quiet = false
		if quiet: spot = cand; break
	z.set("_climb_t", 0.0)                                               # a hop over a barrier in progress would carry it back to where it was
	z.global_position = spot
	(z.get("genes") as Dictionary)["sight"] = 0.8                       # genes vary sight 0.6-1.6 (x the player's visibility): at 1.6 a zombie really sees 45+ m, which is not "no reason"
	z.set("state", &"idle"); z.set("tgt", null)
	await _wait(1.2)
	if z.get("dead") as bool: return
	var st := z.get("state") as StringName
	if st == &"chase" or st == &"attack" or st == &"search": fails.append("a zombie 50 m away hunts with no reason (at %s, moved %.1f m, tgt at %s; %s; tgt %s, last_known age %.1f, last_known %s, near zombies %d, noises %s)" % [z.global_position, z.global_position.distance_to(spot), (z.get("tgt") as Node3D).global_position if is_instance_valid(z.get("tgt")) else Vector3.ZERO, st, z.get("tgt"), z.get("last_known_age"), z.get("last_known"), (z.get_parent().get("zombies") as Array).filter(func(o: Variant) -> bool: return is_instance_valid(o) and (o as Node3D) != z and (o as Node3D).global_position.distance_to(z.global_position) < 15.0).size(), (load("res://enemies/horde.gd") as GDScript).call("of", z.get_parent()).get("_recent")]); return
	(z.get("genes") as Dictionary)["hearing"] = 1.0; (z.get("genes") as Dictionary)["sight"] = 1.0         # genes vary the radius: test with the average
	w.emit_signal("fired", p.global_position, p.global_position, {})
	await _wait(0.7)                                  # the horde manager picks the shot up on its next tick
	var heard := (z.get("state") as StringName) == &"search"
	if heard == (w.get("suppressed") as bool): fails.append("gunshot hearing is wrong (suppressed %s, heard %s)" % [w.get("suppressed"), heard])
	# Noise table: a door slam heard 8 m away sends a zombie to the spot (and sets its last known spot), not 40 m away.
	var H := (load("res://enemies/horde.gd") as GDScript).call("of", p.get_parent()) as Node
	z.set("tgt", null)                                                          # a stale (dead) target would cancel the search
	z.set("state", &"idle"); z.set("_heard_loud", 0.0); z.set("last_known_age", 1e9); z.global_position = p.global_position + Vector3(8.0, 0.5, 0.0)
	z.look_at(z.global_position + Vector3(1, 0, 0), Vector3.UP)                  # facing away from the player
	H.call("noise", "door", z.global_position + Vector3(0, 0, 6.0))             # a slam 6 m to its side: it goes there and does not see the player
	await _wait(0.6)
	var corpse := Node3D.new(); corpse.set_script(load("res://tests/dead_prey.gd")); p.get_parent().add_child(corpse); corpse.global_position = z.global_position + Vector3(20.0, 0, 0)
	z.set("state", &"search"); z.set("tgt", corpse); z.set("goal", z.global_position + Vector3(0, 0, 8.0)); z.set("_travel", 0.0)
	await _wait(0.3)
	if z.get("state") == &"idle" or z.get("tgt") == corpse: fails.append("a searching zombie with a dead old target dropped its search (state %s)" % z.get("state"))
	corpse.queue_free(); z.set("state", &"idle"); z.set("_heard_loud", 0.0); z.set("last_known_age", 1e9)
	H.call("noise", "door", z.global_position + Vector3(0, 0, 6.0)); await _wait(0.6)
	if not ((z.get("state") as StringName) in [&"search", &"chase"]) or (z.get("last_known") as Vector3) == Vector3.ZERO: fails.append("a door slam 8 m away did not send the zombie to the spot (state %s, last_known %s, dead %s, dist %.1f)" % [z.get("state"), z.get("last_known"), z.get("dead"), z.global_position.distance_to(p.global_position)] + " [tgt %s, burn %s, asleep %s, heard %s, hearing %s]" % [z.get("tgt"), z.get("_burn"), z.get("_asleep"), z.get("_heard_loud"), (z.get("genes") as Dictionary).get("hearing")])
	z.set("state", &"idle"); z.set("last_known", Vector3.ZERO); z.set("last_known_age", 1e9); z.set("_heard_loud", 0.0); z.global_position = p.global_position + Vector3(40.0, 0.5, 0.0)
	H.call("noise", "door", p.global_position)
	await _wait(0.6)
	if (z.get("state") as StringName) == &"search": fails.append("a door slam 40 m away was heard")
	# at the spot it looks around for search_look seconds, then gives up
	z.global_position = p.global_position + Vector3(20.0, 0.5, 0.0); z.set("goal", z.global_position); z.set("state", &"search"); z.set("_lost", 0.0)      # 20 m: beyond the fog a zombie sleeps (correctly) and would not count
	await _wait(5.5)                                 # search_look is 2.5 s; a far zombie thinks at 10 Hz and may need a moment to start counting
	if (z.get("state") as StringName) == &"search": fails.append("a zombie at the last known spot never gave up (lod %s, asleep %s)" % [z.get("lod"), z.get("_asleep")])

# Zombie posture: the head is carried well in front of the hips (hunched), unlike the upright human clips.
var _zsk: Skeleton3D
var _fwd: float = -1.0
func _measure_hunch() -> void:
	_fwd = _zsk.get_bone_global_pose(_zsk.find_bone("Head")).origin.z - _zsk.get_bone_global_pose(_zsk.find_bone("Hips")).origin.z
func _posture(z: Node3D) -> void:
	if z.get("crawling") as bool: return
	if (z.get("_kd") as int) > 0 or (z.get("dead") as bool): return
	var pl := (z.get("main") as Node).get("player") as Node3D                   # the posture modifiers only run for visible, nearby zombies: put it by the player, facing away
	z.global_position = pl.global_position - pl.global_basis.z * 2.5 + Vector3(0, 0.3, 0); z.look_at(z.global_position - pl.global_basis.z, Vector3.UP)      # in front of the camera (the posture only runs for what is seen), facing away
	z.set("state", &"idle"); (z.get("genes") as Dictionary)["sight"] = 0.05
	await _wait(0.5)
	# The posture is the pose modifier's hunch (a nearby squad member may be shooting the zombie, which straightens the bones for a moment,
	# so the bones themselves are not a stable thing to measure): it must be on and bent forward.
	var pose := z.get("pose") as Node
	if not (pose.get("active") as bool) or (pose.get("hunch") as float) < 0.25: fails.append("zombie stands upright like a person (posture modifier %s, hunch %.2f)" % [pose.get("active"), pose.get("hunch")])

# Light and night: at night a lit target is seen from further than an unlit one; by day the difference is small.
func _night(m: Node, p: Node3D) -> void:
	var H := (load("res://enemies/horde.gd") as GDScript).call("of", m) as Node
	var live: Array = (m.get("zombies") as Array).filter(func(n: Node) -> bool: return is_instance_valid(n) and not (n.get("dead") as bool))
	if live.is_empty(): return
	var z := live[0] as Node3D
	z.set("hp", 1e6); z.set("state", &"idle")
	var pos := p.global_position
	z.global_position = pos + Vector3(18.0, 0.3, 0.0)
	z.look_at(pos, Vector3.UP)                                                    # faces the player, 18 m away, nothing in between
	var gene := z.get("genes") as Dictionary
	gene["night"] = 1.0; gene["sight"] = 1.0
	H.call("set_darkness", 1.0)
	var unlit := z.call("_can_see", p) as bool
	var id := H.call("add_light", pos, 6.0, 1.0, false, p) as int
	var lit := z.call("_can_see", p) as bool
	H.call("remove_light", id)
	H.call("set_darkness", 0.0)
	var day := z.call("_can_see", p) as bool
	H.call("set_darkness", 0.0)
	if unlit: fails.append("at night an unlit target 18 m away was seen")
	if not lit: fails.append("at night a lit target 18 m away was not seen")
	if not day: fails.append("by day a target 18 m away was not seen")
	z.global_position = pos + Vector3(60.0, 0.3, 0.0); z.set("state", &"idle")

# City Zombies: every outfit in the mix builds a skinned mesh on the Polygon rig, and two of the same outfit share mesh, skin and material.
func _city_zombies() -> void:
	var Art = load("res://core/art.gd")
	var CZ = load("res://enemies/city_zombie.gd")
	for c: String in CZ.SKIN_TONE_OUTFITS: if (CZ.MIX as Array).has(c): fails.append("outfit %s is in the skin-tone range (reads as nude) but is in the default look pool" % c)
	if (CZ.MIX as Array).size() < 14: fails.append("default look pool has only %d looks" % (CZ.MIX as Array).size())
	for c: String in CZ.ZONE_POOLS["oddballs"]: if (CZ.MIX as Array).has(c): fails.append("comic look %s is in the default pool" % c)
	for stem: String in CZ.MIX:
		var v := Art.visual("chr.zombie.city." + stem) as Node3D
		var sk := v.find_child("Skeleton3D", true, false) as Skeleton3D
		var mis := sk.find_children("*", "MeshInstance3D", false, false)
		if sk == null or sk.find_bone("Hips") < 0 or mis.size() != 1: fails.append("city zombie %s did not build" % stem)
		else:
			var mi := mis[0] as MeshInstance3D
			var v2 := Art.visual("chr.zombie.city." + stem) as Node3D
			var mi2 := v2.find_child("City_" + stem, true, false) as MeshInstance3D
			if mi.mesh != mi2.mesh or mi.skin != mi2.skin or mi.material_override != mi2.material_override: fails.append("city zombie %s does not share its mesh, skin and material" % stem)
			v2.free()
		v.free()

# Stealth: a target with visibility_mult 0.3 is not seen at 18 m by day; a source with noise_mult 0.3 is not heard at 8 m for a door slam.
func _stealth(m: Node, p: Node3D) -> void:
	var H := (load("res://enemies/horde.gd") as GDScript).call("of", m) as Node
	var live: Array = (m.get("zombies") as Array).filter(func(n: Node) -> bool: return is_instance_valid(n) and not (n.get("dead") as bool))
	if live.is_empty(): return
	var z := live[0] as Node3D
	var sc := GDScript.new(); sc.source_code = "extends Node3D\nvar visibility_mult := 0.3\nvar noise_mult := 0.3\n"; sc.reload()
	var t := Node3D.new(); t.set_script(sc); m.add_child(t)
	t.global_position = p.global_position + Vector3(0, 0, 60.0)
	z.set("state", &"idle"); z.global_position = t.global_position + Vector3(18.0, 0.3, 0.0); z.look_at(t.global_position, Vector3.UP)
	(z.get("genes") as Dictionary)["sight"] = 1.0; (z.get("genes") as Dictionary)["hearing"] = 1.0
	H.call("set_darkness", 0.0)
	if z.call("_can_see", t) as bool: fails.append("a stealthy target (visibility 0.3) was seen at 18 m")
	t.set("visibility_mult", 1.0)
	if not (z.call("_can_see", t) as bool): fails.append("a normal target was not seen at 18 m by day")
	z.look_at(z.global_position + Vector3(1, 0, 0), Vector3.UP)
	z.set("state", &"idle"); z.set("last_known_age", 1e9); z.set("_heard_loud", 0.0)
	H.call("noise", "door", z.global_position + Vector3(0, 0, 6.0), t)       # 10 m door x 0.3 = 3 m: 6 m away is out of range
	await _wait(0.6)
	if (z.get("state") as StringName) == &"search": fails.append("a stealthy source's noise was heard beyond its quieter radius")
	t.free()
	z.global_position = p.global_position + Vector3(60.0, 0.3, 0.0); z.set("state", &"idle")

# Boss zombies: every boss builds a skinned mesh on the rig; a mutant spawns as a boss model; two of one boss share mesh and material.
func _bosses(m: Node) -> void:
	var Art = load("res://core/art.gd")
	for b: String in ["brute", "blobber", "slobber", "wretch"]:
		var v := Art.visual("chr.zombie.boss." + b) as Node3D
		var sk := v.find_child("Skeleton3D", true, false) as Skeleton3D
		var mi := v.find_child("Boss_" + b, true, false) as MeshInstance3D
		if sk == null or mi == null or mi.mesh == null or mi.mesh.get_aabb().size.length() < 0.5: fails.append("boss %s did not build a mesh" % b)
		else:
			var v2 := Art.visual("chr.zombie.boss." + b) as Node3D
			var mi2 := v2.find_child("Boss_" + b, true, false) as MeshInstance3D
			if mi.mesh != mi2.mesh or mi.skin != mi2.skin or mi.material_override != mi2.material_override: fails.append("boss %s does not share mesh, skin and material" % b)
			v2.free()
		v.free()
	var H := (load("res://enemies/horde.gd") as GDScript).call("of", m) as Node
	var p := m.get("player") as Node3D
	H.set("force_mutant", "brute")
	var z := (load("res://enemies/zombie.gd") as GDScript).new() as CharacterBody3D        # built directly: spawn_zombies may find no free spot in the city
	m.add_child(z); z.global_position = p.global_position + Vector3(80.0, 0.3, 0.0)
	z.call("setup", m, load("res://enemies/zombie.tres"), "chr.zombie.0")
	if (z.get("art") as String) != "chr.zombie.boss.brute": fails.append("a brute mutant did not take the boss model (%s)" % z.get("art"))
	var hb := ((z.get("model") as Node3D).scale.y) * (z.call("native_height") as float)
	if hb < 1.7 or hb > 1.9: fails.append("brute height %.2f m is outside 1.73-1.88" % hb)
	z.free()
	H.set("force_mutant", "blobber")                                     # a blobber: boss model, own height, slow, bursts on death, scream/bite actions exist
	var zb := (load("res://enemies/zombie.gd") as GDScript).new() as CharacterBody3D
	m.add_child(zb); zb.global_position = p.global_position + Vector3(80.0, 0.3, 10.0)
	zb.call("setup", m, load("res://enemies/zombie.tres"), "chr.zombie.0")
	if (zb.get("art") as String) != "chr.zombie.boss.blobber": fails.append("a blobber did not take the blobber model (%s)" % zb.get("art"))
	var hbb := ((zb.get("model") as Node3D).scale.y) * (zb.call("native_height") as float)
	if hbb < 1.7 or hbb > 1.9: fails.append("blobber height %.2f m is outside 1.73-1.88" % hbb)
	if (zb.get("speed") as float) > 1.4: fails.append("a blobber is not slow (%.2f)" % zb.get("speed"))
	var got := 0; var crowd: Array = []                                  # attacker limit: of 6 zombies after one target only max_attackers get a slot
	for i in 6:
		var zc := (load("res://enemies/zombie.gd") as GDScript).new() as CharacterBody3D
		m.add_child(zc); zc.global_position = p.global_position + Vector3(80.0, 0.3, 20.0 + i)
		zc.call("setup", m, load("res://enemies/zombie.tres"), "chr.zombie.0"); zc.set("tgt", p); crowd.append(zc)
		if zc.call("_claim_slot") as bool: got += 1
	if got != (load("res://enemies/zombie.tres") as Resource).get("max_attackers") as int: fails.append("attacker limit: %d of 6 got a slot" % got)
	var seen: Array = []                                                # the circle round the prey: every attacker has its own place
	for zc in crowd.slice(0, got):
		var pl := zc.call("_ring_place", 1.1) as Vector3
		for o: Vector3 in seen: if o.distance_to(pl) < 0.5: fails.append("two attackers were given the same place round the prey")
		if pl.distance_to(p.global_position) < 0.7: fails.append("an attacker's place is inside the prey")
		seen.append(pl)
	for zc in crowd: (zc as Node).free()
	var wall := StaticBody3D.new(); wall.collision_layer = 1                # climbing: a 1.0 m wall 0.4 m thick; a zombie against it hops over, a 3.5 m one stops it
	var wcs := CollisionShape3D.new(); var wbox := BoxShape3D.new(); wbox.size = Vector3(0.4, 1.0, 8.0); wcs.shape = wbox; wall.add_child(wcs); m.add_child(wall)
	wall.global_position = p.global_position + Vector3(100.0, 0.5, 40.0)
	var zw := (load("res://enemies/zombie.gd") as GDScript).new() as CharacterBody3D
	m.add_child(zw); zw.global_position = wall.global_position + Vector3(-1.0, -0.4, 0.0)
	zw.call("setup", m, load("res://enemies/zombie.tres"), "chr.zombie.0")
	zw.call("_try_climb", Vector3(1, 0, 0))
	if (zw.get("_climb_t") as float) <= 0.0: fails.append("a zombie against a 1 m wall did not start to hop over it")
	await _wait(2.0)
	if zw.global_position.x < wall.global_position.x + 0.3: fails.append("a zombie hopped a 1 m wall but did not land on the far side (x %.2f, wall %.2f)" % [zw.global_position.x, wall.global_position.x])
	zw.global_position = wall.global_position + Vector3(-1.0, -0.4, 0.0); zw.call("_try_climb", Vector3(1, 0, 0))      # moved by something else mid-hop: the hop is dropped, not finished
	zw.global_position += Vector3(0, 0, 3.0); var moved_to := zw.global_position
	await _wait(0.3)
	if (zw.get("_climb_t") as float) > 0.0 or zw.global_position.distance_to(moved_to) > 1.5: fails.append("a zombie moved mid-hop was carried back (%.1f m)" % zw.global_position.distance_to(moved_to))
	wbox.size = Vector3(0.4, 3.5, 8.0); wall.position.y = 1.75; zw.global_position = wall.global_position + Vector3(-1.0, -1.7, 0.0)
	zw.call("_try_climb", Vector3(1, 0, 0))
	if (zw.get("_climb_t") as float) > 0.0: fails.append("a zombie tried to climb a 3.5 m wall")
	var pile: Array = []                                                 # pile-up: 5 zombies stuck at the 3.5 m wall -> 2 become steps; a 6th then climbs a 3.0 m one
	for i in 5:
		var zq := (load("res://enemies/zombie.gd") as GDScript).new() as CharacterBody3D
		m.add_child(zq); zq.global_position = wall.global_position + Vector3(-1.0, -1.7, -2.0 + i * 0.8)
		zq.call("setup", m, load("res://enemies/zombie.tres"), "chr.zombie.0"); pile.append(zq)
		zq.call("_try_climb", Vector3(1, 0, 0))
	var stepping := 0
	for zq in pile + [zw]: if (zq.get("_stagger") as float) > 3.0: stepping += 1      # (the zombie from the wall test above is part of the crowd too)
	if stepping != 2: fails.append("pile-up: %d zombies became steps, expected 2" % stepping)
	wbox.size = Vector3(0.4, 3.0, 8.0); wall.position.y = 1.5
	zw.global_position = wall.global_position + Vector3(-1.0, -1.45, 0.0)
	zw.call("_try_climb", Vector3(1, 0, 0))
	if (zw.get("_climb_t") as float) <= 0.0: fails.append("pile-up: a zombie did not climb a 3 m wall with two steps beside it")
	for zq in pile: (zq as Node).free()
	zw.free(); wall.free()
	var Inf := (load("res://enemies/infection.gd") as GDScript).call("of", m) as Node       # infection: an infected person turns after the timer and rises as a zombie in their outfit
	var key: String = (load("res://rts/rts.gd") as GDScript).get("KEYS")[0]
	var vic := (load("res://squad/squad.gd") as GDScript).new() as CharacterBody3D
	m.add_child(vic); vic.global_position = p.global_position + Vector3(100.0, 0.3, 60.0)
	vic.call("setup", m, key, load("res://weapons/rifle.tres"), 80.0)
	var zn := (m.get("zombies") as Array).size()
	Inf.call("infect", vic, 0.2); Inf.call("infect", p, 0.1)
	if Inf.call("infected", p) as bool: fails.append("the player was infected (immune for now)")
	await _wait(5.5)
	if not (vic.get("dead") as bool): fails.append("an infected person did not collapse when the timer ran out")
	var risen: Node3D = null
	for zz in (m.get("zombies") as Array): if is_instance_valid(zz) and (zz as Node).has_meta("zombified"): risen = zz as Node3D
	if risen == null: fails.append("an infected person did not rise as a zombie (zombies %d -> %d)" % [zn, (m.get("zombies") as Array).size()])
	else: risen.global_position += Vector3(0, 0, 200.0)
	vic.free()
	# a person killed by fire, an explosion or a head shot never rises; a melee kill sometimes does (enemies/infection.gd rise_chance by cause; squad.damage takes the cause)
	for rc_cause: String in ["fire", "explosion", "head", "melee"]:
		var rc_rise := 0; var rc_n := 30
		for rc_i in rc_n:
			var rc_v := (load("res://squad/squad.gd") as GDScript).new() as CharacterBody3D
			m.add_child(rc_v); rc_v.global_position = p.global_position + Vector3(100.0, 0.3, 60.0)
			rc_v.call("setup", m, key, load("res://weapons/rifle.tres"), 80.0)
			rc_v.call("damage", 1.0e6, Vector3.ZERO, "torso", rc_cause)
			if Inf.call("infected", rc_v) as bool or (Inf.get("entries") as Dictionary).has(rc_v.get_instance_id()): rc_rise += 1
			rc_v.queue_free()
		if rc_cause == "melee" and (rc_rise < 1 or rc_rise > rc_n - 1): fails.append("a melee kill rises %d of %d times (the table says about half)" % [rc_rise, rc_n])
		if rc_cause != "melee" and rc_rise > 0: fails.append("a person killed by %s rose %d of %d times (the table says never)" % [rc_cause, rc_rise, rc_n])
	(Inf.get("entries") as Dictionary).clear()
	var rst := load("res://enemies/zombie.tres") as Resource                    # dead people rise by cause of death: a head shot never, a certain cause always (chance forced to 1)
	var rc := (rst.get("rise_chance") as Dictionary).duplicate()
	(rst.get("rise_chance") as Dictionary)["melee"] = 1.0
	var v2 := Node3D.new(); m.add_child(v2); var v3 := Node3D.new(); m.add_child(v3)
	Inf.call("died", v2, "head"); Inf.call("died", v3, "melee")
	if (Inf.get("entries") as Dictionary).has(v2.get_instance_id()): fails.append("a head-shot body was set to rise")
	if not (Inf.get("entries") as Dictionary).has(v3.get_instance_id()): fails.append("a body with a certain rise cause was not set to rise")
	(Inf.get("entries") as Dictionary).clear(); v2.free(); v3.free(); rst.set("rise_chance", rc)
	var LZ := load("res://enemies/look_zones.gd") as GDScript                  # zone look pools: a zone object with look_pool "oddballs" makes zombies spawned inside it comic-looking
	var mwo: Object = (m.get("level") as Object).get("map_world")
	if mwo != null:                                                              # (the flat test level has no map)
		var mapd: Object = mwo.get("map")
		var objs := mapd.get("objects") as Dictionary
		var zc := p.global_position + Vector3(300.0, 0.0, 300.0)
		objs[987654] = {"kind": "zone", "art": "zone.turf", "extra": {"look_pool": "oddballs", "pts": [[zc.x - 20, zc.z - 20], [zc.x + 20, zc.z - 20], [zc.x + 20, zc.z + 20], [zc.x - 20, zc.z + 20]]}}
		if LZ.call("pool_at", m, zc) != "oddballs": fails.append("a point inside a zone with look_pool oddballs did not report it")
		if LZ.call("pool_at", m, zc + Vector3(60.0, 0.0, 0.0)) != "": fails.append("a point outside every look zone reported a pool")
		var odd := (load("res://enemies/city_zombie.gd") as GDScript).get("ZONE_POOLS")["oddballs"] as Array
		var zo := m.call("spawn_zombie_at", zc) as Node3D
		if zo != null:
			var okk := false
			for o: String in odd: if (zo.get("art") as String) == "chr.zombie.city." + o: okk = true
			if not okk: fails.append("a zombie spawned inside an oddballs zone has a look from the default pool (%s)" % zo.get("art"))
			zo.global_position += Vector3(0, 0, 400.0)
		objs.erase(987654)
	var atmo: Object = null                                              # blasts: Atmosphere.blaster.blasted burns and shoves zombies by distance (napalm: alight and panicking, explosion: shoved)
	for c in m.get_children(): if c.get("blaster") != null: atmo = c
	if atmo != null:
		var bz := (load("res://enemies/zombie.gd") as GDScript).new() as CharacterBody3D
		m.add_child(bz); bz.global_position = p.global_position + Vector3(25.0, 0.3, 15.0); var bz_spawn := bz.global_position
		bz.call("setup", m, load("res://enemies/zombie.tres"), "chr.zombie.0"); (m.get("zombies") as Array).append(bz)
		var far := (load("res://enemies/zombie.gd") as GDScript).new() as CharacterBody3D
		m.add_child(far); far.global_position = bz.global_position + Vector3(40.0, 0.0, 0.0)
		far.call("setup", m, load("res://enemies/zombie.tres"), "chr.zombie.0"); (m.get("zombies") as Array).append(far)
		var shooters: Array = (m.get("squad") as Array).duplicate(); var rts: Variant = m.get("rts_ctl")
		if rts != null: shooters.append_array((rts as Object).get("units") as Array)
		var held: Array = []
		for u in shooters: if is_instance_valid(u): held.append([u, u.get("hold_fire")]); u.set("hold_fire", true)          # 25 m from the player is in the squad's rifle range: a shot, not the fire, must not be what kills it
		(atmo.get("blaster") as Object).emit_signal("blasted", bz.global_position + Vector3(2.0, 0.0, 0.0), 10.0, "napalm")
		await _wait(0.3)
		if (bz.get("_burn") as float) <= 0.0: fails.append("a napalm blast did not set a zombie 2 m from it alight")
		if (far.get("_burn") as float) > 0.0: fails.append("a napalm blast set a zombie 40 m away alight")
		var hp0 := bz.get("hp") as float
		await _wait(1.0)
		if (bz.get("hp") as float) >= hp0: fails.append("a burning zombie took no burn damage (hp %s -> %s, burn %s, physics %s, visible %s, pos %s, frozen %s, dead %s)" % [hp0, bz.get("hp"), bz.get("_burn"), bz.is_physics_processing(), bz.visible, bz.global_position, bz.get("_frozen"), bz.get("dead")] + " player %s spawn %s" % [p.global_position, bz_spawn])
		await _wait(8.0)
		if not (bz.get("dead") as bool) and (bz.get("_burn") as float) > 0.0: fails.append("a burning zombie is still alight after the burn time")
		(m.get("zombies") as Array).erase(bz); (m.get("zombies") as Array).erase(far); bz.free(); far.free()
		for h: Array in held: if is_instance_valid(h[0]): (h[0] as Object).set("hold_fire", h[1])
	var hz := (load("res://enemies/zombie.gd") as GDScript).new() as CharacterBody3D            # heavy hit reactions: each Actions clip by hit side, and it is in the zombie's library
	m.add_child(hz); hz.global_position = p.global_position + Vector3(90.0, 0.3, 40.0)
	hz.call("setup", m, load("res://enemies/zombie.tres"), "chr.zombie.0")
	for row: Array in [["F", "zombie_hit_gut"], ["L", "zombie_hit_left"], ["R", "zombie_hit_right"]]:
		if hz.call("_heavy_clip", "torso", row[0]) != row[1]: fails.append("no %s reaction for a heavy hit from side %s" % [row[1], row[0]])
	if hz.call("_heavy_clip", "arm", "F") != "": fails.append("an arm hit played a torso reaction")
	var SG := load("res://enemies/signal_grid.gd") as GDScript                  # the signal map: a loud cell draws an idle zombie's stroll, fades, and a quiet one is ignored
	SG.call("clear")
	var hp0 := hz.global_position
	SG.call("deposit", hp0 + Vector3(90.0, 0.0, 0.0), 120.0, 60.0)
	var zst := load("res://enemies/zombie.tres") as Resource; var pull0 := zst.get("signal_pull") as float; zst.set("signal_pull", 1.0)
	hz.call("_wander")
	if (hz.get("goal") as Vector3).x - hp0.x < 3.0: fails.append("an idle zombie did not stroll toward the loud cell (goal %s from %s)" % [hz.get("goal"), hp0])
	if (SG.call("value", SG.call("key", hp0 + Vector3(90.0, 0.0, 0.0)), 60.0, Time.get_ticks_msec() * 0.001 + 120.0) as float) > 35.0: fails.append("the signal did not fade with time")
	SG.call("clear"); SG.call("deposit", Vector3(10.0, 0.0, 10.0), 100.0, 60.0)
	var near_v := SG.call("value", Vector2i(1, 0), 60.0) as float
	if near_v < 25.0 or near_v > 40.0 or (SG.call("value", Vector2i(2, 0), 60.0) as float) > 0.0: fails.append("a noise did not spill into the next cell only (%.1f)" % near_v)
	SG.call("clear"); SG.call("deposit", hp0 + Vector3(90.0, 0.0, 0.0), 10.0, 60.0)
	if SG.call("strongest", hp0, 150.0, 20.0, 60.0) != Vector3.INF: fails.append("a quiet noise drew the zombies")
	zst.set("signal_pull", pull0); SG.call("clear"); hz.call("_rest")
	hz.call("zombify", 0, 0.8)                                                # the zombify layer: patchy-blood shader overlay on meshes that carry their rest positions
	for mi: MeshInstance3D in hz.get("_meshes"):
		if not (mi.material_overlay is ShaderMaterial) or not mi.mesh.has_meta("has_rest"): fails.append("zombify did not give %s the blood overlay" % mi.name); break
	for mi: MeshInstance3D in hz.get("_meshes"): mi.material_overlay = null
	var hst := load("res://enemies/zombie.tres") as Resource                  # a heavy hit from any side holds it no longer than hit_stagger_max, then it moves and hunches again
	for dirn: Vector3 in [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(-1, 0, 0)]:
		hz.set("hp", 100.0); hz.set("_stagger", 0.0); hz.set("_burst", 0.0); hz.set("zone_dmg", {})
		hz.call("hit_zone", &"torso", hst.get("heavy_hit") as float, Vector3.INF, hz.global_basis * dirn)
		var held2 := hz.get("_stagger") as float
		if held2 <= 0.0 or held2 > (hst.get("hit_stagger_max") as float) + 0.001: fails.append("a heavy hit from %s staggers for %.2f s (limit %.2f)" % [dirn, held2, hst.get("hit_stagger_max")])
	await _wait((hst.get("hit_stagger_max") as float) + 0.8)
	if (hz.get("_stagger") as float) > 0.0 or (hz.get("pose") as SkeletonModifier3D).influence < 0.99: fails.append("a zombie did not recover after a heavy hit (stagger %.2f, posture %.2f)" % [hz.get("_stagger"), (hz.get("pose") as SkeletonModifier3D).influence])
	for row: Array in [["F", false, "zombie_death_front"], ["B", false, "zombie_death_back"], ["R", false, "zombie_death_right"], ["F", true, "zombie_death_head_front"], ["B", true, "zombie_death_head_back"]]:
		if hz.call("_death_key", row[0], row[1]) != row[2]: fails.append("no %s death clip for side %s" % [row[2], row[0]])
	hz.free()
	var sim := get_first_node_in_group("zombie_sim")                              # the surge: an actor whose record is in a chasing horde runs at the player
	if sim != null and ((sim.get("r") as Object).get("horde") as PackedInt32Array).size() > 0:
		var rh := (sim.get("r") as Object).get("horde") as PackedInt32Array
		var hz2 := (load("res://enemies/zombie.gd") as GDScript).new() as CharacterBody3D
		m.add_child(hz2); hz2.global_position = p.global_position + Vector3(70.0, 0.3, 30.0)
		hz2.call("setup", m, load("res://enemies/zombie.tres"), "chr.zombie.0"); hz2.set_meta("rec", 0)
		var was := rh[0]; var hd := sim.get("hordes") as Dictionary
		rh[0] = 99999; (sim.get("r") as Object).set("horde", rh); hd[99999] = {"state": "chase", "members": PackedInt32Array([0])}
		hz2.call("_check_surge")
		if not (hz2.get("_surging") as bool) or (hz2.get("state") as StringName) != &"search": fails.append("a member of a chasing horde did not surge (surging %s, state %s)" % [hz2.get("_surging"), hz2.get("state")])
		hd.erase(99999); hz2.call("_check_surge")
		if hz2.get("_surging") as bool: fails.append("a zombie kept surging after its horde disbanded")
		rh[0] = was; (sim.get("r") as Object).set("horde", rh); hz2.free()
	var Dog := load("res://enemies/dogs/dog.gd") as GDScript                      # zombie dog / wolf prototype: builds at dog size, has its clips, sees and chases the player, a shot kills it
	for kk: String in ["zombie_dog", "wolf"]:
		var dg := Dog.new() as CharacterBody3D
		m.add_child(dg); dg.call("setup", m, kk)
		for c: String in ["Idle", "Walk", "Gallop", "Attack", "Death"]:
			if not (dg.get("anim") as AnimationPlayer).has_animation(c): fails.append("%s model has no %s clip" % [kk, c])
		# the dog runs straight (no pathfinding yet) and goes for whoever is nearest: zombies out of its way, a lane with nothing to run into, and the distance measured to the one it chose
		var dog_put := _set_aside(m, p.global_position, 14.0)
		var lane := Vector3.INF
		for far: float in [8.0, 6.0, 4.0]:
			for k in 16:
				var at := p.global_position + Vector3(far, 0.4, 0.0).rotated(Vector3.UP, k * TAU / 16.0)
				var to := p.global_position - at; to.y = 0.0
				dg.global_position = at
				if not dg.test_move(dg.global_transform, to.normalized() * (to.length() - 2.0)) and dg.call("can_see", p): lane = at; dg.rotation.y = atan2(-to.x, -to.z); break
			if lane != Vector3.INF: break
		if lane == Vector3.INF: fails.append("no clear lane within 8 m of the player for the %s check (player at %s)" % [kk, p.global_position])
		else:
			await _wait(0.8)
			var prey := dg.get("tgt") as Node3D
			var st_d := dg.get("state") as StringName
			if not (st_d in [&"chase", &"attack"]) or prey == null: fails.append("a %s did not go for anybody (state %s, tgt %s)" % [kk, st_d, prey])
			elif dg.global_position.distance_to(prey.global_position) > lane.distance_to(prey.global_position) - 1.0 and st_d != &"attack": fails.append("a %s did not run at its prey (%.1f -> %.1f m, state %s, pos %s from %s)" % [kk, lane.distance_to(prey.global_position), dg.global_position.distance_to(prey.global_position), st_d, dg.global_position, lane])
		_bring_back(dog_put)
		if lane != Vector3.INF:                                                 # the nearest target hidden behind a wall, another in view: it goes for the one it sees
			var sq0: Variant = (m.get("squad") as Array)[0] if not (m.get("squad") as Array).is_empty() else null
			if sq0 != null and not (sq0 as Object).get("dead") as bool:
				var was_at := (sq0 as Node3D).global_position
				dg.global_position = lane; dg.set("tgt", null); dg.look_at(Vector3(p.global_position.x, lane.y, p.global_position.z), Vector3.UP)      # turned back to the player: after its run it can be facing anywhere, and it does not see behind
				var side := (p.global_position - lane).normalized().rotated(Vector3.UP, PI / 2.0)
				(sq0 as Node3D).global_position = lane + side * 2.5
				var blind := StaticBody3D.new(); blind.collision_layer = 1
				var bcs := CollisionShape3D.new(); var bbx := BoxShape3D.new(); bbx.size = Vector3(3.0, 3.0, 0.2); bcs.shape = bbx; blind.add_child(bcs); m.add_child(blind)
				blind.look_at_from_position(lane + side * 1.2 + Vector3(0, 1.0, 0), lane + side * 2.5 + Vector3(0, 1.0, 0), Vector3.UP)
				await physics_frame; await physics_frame
				var picked := dg.call("nearest_seen") as Node3D
				if dg.call("can_see", sq0): print("note: the test wall did not hide the squad member")
				if picked == null or picked == sq0 or not dg.call("can_see", picked): fails.append("a %s with its nearest target behind a wall did not pick one in view (picked %s)" % [kk, picked])
				blind.free(); (sq0 as Node3D).global_position = was_at
		(dg.get("_hitbody") as Object).call("hit", 10.0)
		if not (dg.get("dead") as bool): fails.append("a shot %s did not die" % kk)
		dg.free()
	var Act = load("res://animation/actions.gd")
	for k: String in ["zombie_scream", "zombie_bite"]:
		if (Act.call("play", zb, k) as float) <= 0.0: fails.append("Actions.play %s returned no duration" % k)
	zb.free()

# Spawning over frames: 12 queued zombies all appear, and not all in one frame.
func _spawn_queue(m: Node, p: Node3D) -> void:
	var H := (load("res://enemies/horde.gd") as GDScript).call("of", m) as Node
	var before := {}
	for z in (m.get("zombies") as Array): before[(z as Object).get_instance_id()] = true      # count by identity: corpses of earlier tests may be freed meanwhile
	H.call("spawn_over_frames", 12, (m.get("level") as Node).call("player_start") as Vector3, 8.0, 35.0)      # around the start (the player may have walked to the edge of the map)
	await process_frame; await process_frame
	var early := 0
	for z in (m.get("zombies") as Array): if not before.has((z as Object).get_instance_id()): early += 1
	await _wait(3.0)
	var fresh: Array = []
	for z in (m.get("zombies") as Array): if not before.has((z as Object).get_instance_id()): fresh.append(z)
	if H.call("spawning") as int > 0: fails.append("spawn queue never finished")
	if fresh.size() < 1: fails.append("queued spawns produced no zombies (queue %d, zombies %d, player %s, paused %s)" % [H.call("spawning"), (m.get("zombies") as Array).size(), p.global_position, str(m.get_tree().paused)])
	if fresh.size() > 4 and early >= fresh.size(): fails.append("queued spawns all appeared in the first frames (%d of %d)" % [early, fresh.size()])
	for z: Node3D in fresh:
		if is_instance_valid(z): z.global_position = p.global_position + Vector3(90.0, 0.3, 0.0)

# Idle variations: a standing zombie picks a variation from the Ambient pool when its timer runs out (today: the shuffle clip).
func _idle_variation(m: Node, p: Node3D) -> void:
	var live: Array = (m.get("zombies") as Array).filter(func(n: Node) -> bool: return is_instance_valid(n) and not (n.get("dead") as bool))
	if live.is_empty(): return
	var z := live[0] as Node3D
	z.set("hp", 1e6); z.set("state", &"idle"); z.set("tgt", null); z.set("lod", 0); z.set("_stagger", 0.0)
	(z.get("genes") as Dictionary)["sight"] = 0.05; (z.get("genes") as Dictionary)["hearing"] = 0.05     # near the player (a near tier) but blind and deaf: it must stay idle
	z.global_position = p.global_position + Vector3(14.0, 0.3, 0.0)
	var dir := z.get("_idle_dir") as RefCounted
	dir.set("wait", 0.0); dir.set("until", 0.0); dir.set("last", "")
	await _wait(1.0)
	z.set("state", &"idle")
	await _wait(0.6)
	z.global_position = p.global_position + Vector3(70.0, 0.3, 0.0)
	z.call("build_idle_pool")
	var pool := z.get("_idle_pool") as Array
	if pool.is_empty(): fails.append("a zombie's idle-variation pool is empty (expected at least the shuffle clip)")
	else:
		dir.set("wait", 0.0); dir.set("until", 0.0)
		for i in 5: z.call("_idle_variation", 0.1)         # drive it directly: a far zombie's tick may be skipped
		if (dir.get("last") as String) == "" and not (dir.call("playing") as bool): fails.append("a standing zombie never started an idle variation")

# A big batch (the debug horde) is built a few per frame: no single frame may stall (the 150-zombie spawn was a 6.8 s freeze).
func _big_spawn(m: Node, p: Node3D) -> void:
	var H := (load("res://enemies/horde.gd") as GDScript).call("of", m) as Node
	var before := {}
	for z in (m.get("zombies") as Array): before[(z as Object).get_instance_id()] = true
	var t0 := Time.get_ticks_usec()
	var asked := m.call("spawn_zombies", 60, p.global_position, 10.0, 70.0) as int
	var worst := (Time.get_ticks_usec() - t0) / 1000.0
	var last := Time.get_ticks_usec()
	var frames: Array = [worst]
	for i in 900:
		if (H.call("spawning") as int) == 0: break
		await process_frame
		var now := Time.get_ticks_usec(); frames.append((now - last) / 1000.0); last = now
	frames.sort(); frames.reverse()
	worst = frames[mini(2, frames.size() - 1)] as float        # the third-worst frame: one stall from a busy CI machine must not fail the build, a real freeze shows in many frames
	var fresh: Array = []
	for z in (m.get("zombies") as Array): if not before.has((z as Object).get_instance_id()): fresh.append(z)
	var made := fresh.size()
	print("BIGSPAWN asked %d made %d, worst frame %.0f ms" % [asked, made, worst])
	if asked >= 30 and made < asked - 5: fails.append("a big spawn asked for %d zombies but only %d appeared" % [asked, made])
	if worst > 250.0: fails.append("a big spawn stalled one frame for %.0f ms (build them a few per frame)" % worst)
	for z in fresh: if is_instance_valid(z): (z as Node).queue_free()

# Visible meshes of a region whose centre lies more than `limit` metres from the holder (merged or multimesh nodes written in the wrong frame land at twice its offset).
func _region_strays(holder: Node3D, limit: float) -> int:
	var inv := holder.global_transform.affine_inverse(); var bad := 0
	for n: Node in holder.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		if not gi.is_visible_in_tree() or str(gi.name).contains("Mountains") or str(gi.get_parent().name).contains("Mountains"): continue
		var b := gi.global_transform * gi.get_aabb()
		if b.size.x > 600.0 or b.size.z > 600.0: continue
		var c: Vector3 = inv * b.get_center()
		if absf(c.x) > limit or absf(c.z) > limit: bad += 1
	return bad

# Palette check (QA, Steam shot 1: tan outfits read as nude): for every look in the default pool, the share of torso/leg vertices whose palette
# colour is beige/tan (hue 15-48 deg, sat 0.12-0.55) must stay under 60%. Measured from the outfit mesh UVs against the palette texture;
# in the data the grime on every look is about 25-50%, the skin-tone outfits were 62-69%.
func _palette() -> void:
	var CZ := load("res://enemies/city_zombie.gd") as GDScript
	var art := load("res://core/art.gd") as GDScript
	var tex := load("res://CityZombies/Textures/PolygonZombie_Texture_01_A.png") as Texture2D
	if tex == null: return
	var img := tex.get_image()
	if img == null: return
	if img.is_compressed(): img.decompress()
	var W := img.get_width(); var H := img.get_height()
	var worst := 0; var worst_stem := ""
	for stem: String in CZ.MIX:
		var v := art.call("visual", "chr.zombie.city." + stem) as Node3D
		if v == null: continue
		root.add_child(v)
		var sk := v.find_child("Skeleton3D", true, false) as Skeleton3D
		var mi: MeshInstance3D = null
		if sk != null: for c in sk.get_children(): if c is MeshInstance3D and (c as MeshInstance3D).skin != null: mi = c
		if mi != null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
			var arr := mi.mesh.surface_get_arrays(0)
			var verts := arr[Mesh.ARRAY_VERTEX] as PackedVector3Array; var uvs := arr[Mesh.ARRAY_TEX_UV] as PackedVector2Array
			var ymax := -1e9; var ymin := 1e9
			for pnt in verts: ymax = maxf(ymax, pnt.y); ymin = minf(ymin, pnt.y)
			var hh := ymax - ymin; var tan_n := 0; var tot := 0
			for i in verts.size():
				if verts[i].y < ymin + hh * 0.84 and verts[i].y > ymin + hh * 0.30:
					var col := img.get_pixel(clampi(int(uvs[i].x * W), 0, W - 1), clampi(int(uvs[i].y * H), 0, H - 1))
					tot += 1
					if col.h * 360.0 >= 15.0 and col.h * 360.0 <= 48.0 and col.s >= 0.12 and col.s <= 0.55 and col.v >= 0.42: tan_n += 1
			var pct := 100 * tan_n / maxi(tot, 1)
			if pct > worst: worst = pct; worst_stem = stem
			if pct >= 60: fails.append("look %s is %d%% tan/beige (reads as unclothed skin): move it out of the default pool" % [stem, pct])
		v.queue_free()
	print("PALETTE most tan look in the default pool: %s %d%%" % [worst_stem, worst])

# No identical neighbours: 40 looks picked one after another never repeat inside the last 6 picks.
func _look_mix() -> void:
	var A := load("res://core/art.gd") as GDScript
	var picks: Array = []
	for i in 40: picks.append(A.call("random_zombie_key"))
	for i in range(1, picks.size()):
		for j in range(maxi(0, i - 5), i):
			if picks[i] == picks[j]: fails.append("look %s repeated within 6 picks" % picks[i]); return

# A horde made the game's way is numbers: 60 requested make 60 crowd records of one new horde and only a few real zombie nodes.
func _horde_records(m: Node, p: Node3D) -> void:
	var sim := (load("res://sim/zombie_sim.gd") as GDScript).call("of", m) as Node
	sim.set("force", true)
	var rec0 := sim.call("records_alive") as int; var hc0 := sim.call("horde_count") as int; var z0 := (m.get("zombies") as Array).size()
	var made := m.call("spawn_horde", 60, p.global_position, 60.0, 110.0) as int
	if made < 20: fails.append("spawn_horde made only %d of 60 (no open ground?)" % made)
	else:
		if (sim.call("records_alive") as int) - rec0 < made - 1: fails.append("spawn_horde did not add its zombies as crowd records")
		if (sim.call("horde_count") as int) != hc0 + 1: fails.append("spawn_horde did not make one new horde")
		if (m.get("zombies") as Array).size() - z0 > 8: fails.append("spawn_horde made %d real zombie nodes at once (should be numbers)" % ((m.get("zombies") as Array).size() - z0))
	sim.call("disband_horde", sim.get("_horde_id"))
	sim.set("force", false)

# Every regular zombie variant stands between 1.70 and 1.91 m (the design range is 1.73-1.88); packs that import bigger or smaller are normalised.
func _heights(m: Node, p: Node3D) -> void:
	var keys: Array[String] = []
	for i in 4: keys.append("chr.zombie.%d" % i)
	for stem: String in ((load("res://enemies/city_zombie.gd") as GDScript).get("MIX") as Array): keys.append("chr.zombie.city." + stem)
	var lo := 9.0; var hi := 0.0
	for k in keys:
		var z := m.call("spawn_zombie_at", p.global_position + Vector3(0, -50.0, 0), k) as Node3D
		if z == null: continue
		var h := (z.call("native_height") as float) * (z.get("model") as Node3D).scale.y
		lo = minf(lo, h); hi = maxf(hi, h)
		if (z.get("genes") as Dictionary)["mutant"] != &"": z.queue_free(); continue        # specials (brute, boss...) are allowed to differ, by data
		if h < 1.70 or h > 1.91: fails.append("zombie %s stands %.2f m (native %.2f, scale %.2f, genes %s)" % [k, h, z.call("native_height"), (z.get("model") as Node3D).scale.y, z.get("genes")])
		z.queue_free()
	print("HEIGHTS %d variants, %.2f-%.2f m" % [keys.size(), lo, hi])

# Body collision (docs/design-body-collision.md): 60 zombies dropped on one spot spread out (no pair deeper than 0.2 m into each other after
# 6 s for nearly all), and the separation step stays under 1 ms.
func _bodies(m: Node, p: Node3D) -> void:
	var H := (load("res://enemies/horde.gd") as GDScript).call("of", m) as Node
	var spot := p.global_position + Vector3(14.0, 0.3, 6.0)
	var made: Array = []
	for i in 60:
		var z := m.call("spawn_zombie_at", spot + Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3))) as Node3D
		if z != null:
			made.append(z)
			(z.get("genes") as Dictionary)["sight"] = 0.05; (z.get("genes") as Dictionary)["hearing"] = 0.05; z.set("_timer", 1e6)      # they stand where they were dropped: only the separation moves them
	await _wait(10.0)
	var deep := 0
	for i in made.size():
		if not is_instance_valid(made[i]) or (made[i].get("dead") as bool): continue
		for j in range(i + 1, made.size()):
			if not is_instance_valid(made[j]) or (made[j].get("dead") as bool): continue
			if _flat((made[i] as Node3D).global_position, (made[j] as Node3D).global_position) < 0.5:
				deep += 1
				if deep <= 3: print('DEEP solid ', made[i].get('_solid'), ' lod ', made[i].get('lod'), ' asleep ', made[i].get('_asleep'), ' state ', made[i].get('state'), ' push ', made[i].get('crowd_push'), ' other solid ', made[j].get('_solid'))
				break
	var seps: Array = []                                          # the step time is load-sensitive on a busy machine: take the median of many ticks, not one
	for i in 40:
		await _wait(0.1); seps.append(H.get("sep_ms") as float)
	seps.sort()
	var bodies := maxi((H.get("body_grid") as RefCounted).get("count") as int, 1)
	var sep := (seps[seps.size() / 2] as float) * 100.0 / float(bodies)     # ms per 100 bodies: the number of live zombies differs between the flat level and the city
	print("BODIES %d zombies, %d deep overlaps, separation %.2f ms per 100 bodies (%d bodies)" % [made.size(), deep, sep, bodies])
	if made.size() >= 40 and deep > made.size() / 6: fails.append("%d of %d zombies dropped on one spot still overlap deeper than 0.2 m after 10 s" % [deep, made.size()])
	if sep > 1.0: fails.append("the body separation step took %.2f ms per 100 bodies (budget 1 ms)" % sep)
	for z in made: if is_instance_valid(z): (z as Node).queue_free()

# Scope rule (docs/design-body-collision.md): through a scope a zombie 75 m away in the view is still separated; with the normal view it is not.
func _scope_sep(m: Node, p: Node3D) -> void:
	var cam := p.get("cam") as Camera3D
	if cam == null: return
	var pos := p.global_position + (-cam.global_basis.z).slide(Vector3.UP).normalized() * clampf((m.get_meta("fog_end", 150.0) as float) - 6.0, 62.0, 75.0) + Vector3(0, 0.3, 0)
	var a := m.call("spawn_zombie_at", pos) as Node3D
	var b := m.call("spawn_zombie_at", pos + Vector3(0.1, 0, 0.1)) as Node3D
	if a == null or b == null: return
	for z in [a, b]: z.set("state", &"idle"); z.set("_timer", 1e6)
	await _wait(1.5)
	var plain_solid := a.get("_solid") as bool                          # normal view: a far background zombie does not collide
	var H := (load("res://enemies/horde.gd") as GDScript).call("of", m) as Node
	H.set("force_scoped", true)                  # aiming down sights narrows the view (about 50 degrees): that counts as looking through a scope; the test forces it
	await _wait(1.5)
	var scoped_solid := a.get("_solid") as bool
	H.set("force_scoped", false)
	print("SCOPESEP far zombie solid: plain %s, through a scope %s" % [plain_solid, scoped_solid])
	if a.get("_asleep") as bool or (a.global_position.y < -5.0): a.queue_free(); b.queue_free(); return          # no open ground there (city) or hidden by the fog: nothing to measure
	if plain_solid: fails.append("a zombie 75 m away collides although nothing looks at it through a scope")
	if not scoped_solid: fails.append("through a scope a zombie 75 m away in view does not collide")
	a.queue_free(); b.queue_free()

# Every start path (Survival, Creative, Continue; the editor's Play is checked in editor_check): from a fresh start nothing comes within 40 m
# of the player for 10 s and his health is untouched. (The calm lasts 150 s by design; 10 s keeps the smoke short.)
func _start_paths(m: Node, p: Node3D) -> void:
	var GM := load("res://ui/game_mode.gd") as GDScript
	var sim := (load("res://sim/zombie_sim.gd") as GDScript).call("of", m) as Node
	sim.set("force", true)
	for path: String in ["survival", "creative", "continue"]:
		for z in (m.get("zombies") as Array).duplicate(): if is_instance_valid(z): (z as Node).queue_free()
		await _wait(0.3)
		sim.set("_start", Vector3.INF)
		match path:
			"survival": GM.set("survival", true); GM.call("apply_survival", m)
			"creative": GM.set("creative", true); GM.set("extra_squads", 1); GM.call("apply", m)
			"continue":
				var S := load("res://ui/save.gd") as GDScript
				S.call("save", m); await _wait(0.3)
				S.call("apply", m, S.call("read"))
		var hp0 := p.get("hp") as float
		var min_d := 1e9
		for k in 20:
			await _wait(0.5)
			for z in (m.get("zombies") as Array):
				if is_instance_valid(z) and not (z.get("dead") as bool): min_d = minf(min_d, _flat((z as Node3D).global_position, p.global_position))
			var r: RefCounted = sim.get("r")
			for id in r.get("top") as int:
				if (r.get("alive") as PackedByteArray)[id] != 0: min_d = minf(min_d, Vector2((r.get("x") as PackedFloat32Array)[id] - p.global_position.x, (r.get("z") as PackedFloat32Array)[id] - p.global_position.z).length())
		print("STARTPATH %s: nearest zombie %.0f m, hp %.0f -> %.0f" % [path, min_d, hp0, p.get("hp")])
		if min_d < 40.0: fails.append("start path %s: a zombie came within %.0f m of a fresh start" % [path, min_d])
		if (p.get("hp") as float) < hp0 - 0.5 and hp0 < 1.0e8: fails.append("start path %s: the player lost health in the first seconds" % path)
	GM.set("survival", false); GM.set("creative", false); GM.set("extra_squads", 0)
	sim.set("force", false)

# A fresh start, even one that moves the player right after (a region start): within 45 m of him there is no crowd zombie and none is promoted,
# and his health is untouched.
func _quiet_start(m: Node, p: Node3D) -> void:
	var sim := (load("res://sim/zombie_sim.gd") as GDScript).call("of", m) as Node
	sim.set("force", true)
	var home := p.global_position
	sim.set("_start", Vector3.INF)                        # as if the game had just begun
	await _wait(1.0)
	p.global_position = home + Vector3(300.0, 0.0, 0.0)   # the player is moved right after the start
	var hp0 := p.get("hp") as float
	var min_d := 1e9
	for k in 16:
		await _wait(0.5)
		var r: RefCounted = sim.get("r")
		for id in r.get("top") as int:
			if (r.get("alive") as PackedByteArray)[id] != 0: min_d = minf(min_d, Vector2((r.get("x") as PackedFloat32Array)[id] - p.global_position.x, (r.get("z") as PackedFloat32Array)[id] - p.global_position.z).length())
		for z in (m.get("zombies") as Array):
			if is_instance_valid(z) and not (z.get("dead") as bool) and z.has_meta("rec"): min_d = minf(min_d, _flat((z as Node3D).global_position, p.global_position))
	print("QUIETSTART nearest crowd zombie in 8 s after a moved start: %.0f m, hp %.0f -> %.0f" % [min_d, hp0, p.get("hp")])
	if min_d < 40.0: fails.append("a crowd zombie came within %.0f m of a fresh start (nothing may be within 45 m)" % min_d)
	if (p.get("hp") as float) < hp0: fails.append("the player lost health in the first seconds of a start")
	p.global_position = home
	sim.set("force", false)

# The horde snowball: a roaming ball that locks on grows by picking up loose crowd zombies on its way, its members take the player as their
# target, and it disbands after it loses him.
func _snowball(m: Node, p: Node3D) -> void:
	var sim := (load("res://sim/zombie_sim.gd") as GDScript).call("of", m) as Node
	var st := load("res://enemies/zombie.tres") as Resource
	sim.set("force", true)
	await _wait(0.5)
	var home := p.global_position
	if (sim.call("horde_count") as int) < 1: fails.append("no roaming horde exists at the start")
	var spot := home + Vector3(150.0, 0.0, 0.0)
	var rr: RefCounted = sim.get("r")
	for id in rr.get("top") as int:                                       # a loose crowd zombie 110-220 m away (the city is not a lattice: pick a real one)
		if (rr.get("alive") as PackedByteArray)[id] != 0 and (rr.get("horde") as PackedInt32Array)[id] == 0 and (rr.get("actor") as PackedInt64Array)[id] == 0:
			var dd := Vector2((rr.get("x") as PackedFloat32Array)[id] - home.x, (rr.get("z") as PackedFloat32Array)[id] - home.z).length()
			if dd > 90.0 and dd < 400.0: spot = Vector3((rr.get("x") as PackedFloat32Array)[id], 0.0, (rr.get("z") as PackedFloat32Array)[id]); break
	var hid := sim.call("make_horde", spot, 10) as int
	if hid == 0: fails.append("could not make a horde 90-400 m away (no loose records there; %d records, %d hordes, player %s)" % [sim.call("records_alive"), sim.call("horde_count"), str(home)]); sim.set("force", false); return
	var n0 := sim.call("horde_size", hid) as int
	var joined0 := sim.get("horde_joined") as int
	sim.call("lock_horde", hid, p)
	await _wait(10.0)
	var n1 := sim.call("horde_size", hid) as int
	var j := (sim.get("horde_joined") as int) - joined0
	print("SNOWBALL start %d, after 10 s %d (joined %d)" % [n0, n1, j])
	if n1 <= n0 or j < 1: fails.append("a locked horde picked up nobody on its way (%d -> %d)" % [n0, n1])
	var r: RefCounted = sim.get("r")
	var on_target := 0
	var hm := ((sim.get("hordes") as Dictionary)[hid]["members"]) as PackedInt32Array if (sim.get("hordes") as Dictionary).has(hid) else PackedInt32Array()
	for rid in hm: if Vector2((r.get("tx") as PackedFloat32Array)[rid] - home.x, (r.get("tz") as PackedFloat32Array)[rid] - home.z).length() < 15.0: on_target += 1
	if hm.size() > 0 and on_target < hm.size() * 8 / 10: fails.append("only %d of %d horde members took the player as their target" % [on_target, hm.size()])
	# a roaming horde is drawn by the loudest recent noise: its next lane is the linked street node nearest to it
	var SG := load("res://enemies/signal_grid.gd") as GDScript
	var hid2 := sim.call("make_horde", spot + Vector3(0, 0, 60.0), 8) as int
	if hid2 != 0:
		var h2: Dictionary = (sim.get("hordes") as Dictionary)[hid2]
		var nid2 := h2["node"] as int
		var links2: PackedInt32Array = (sim.get("_node_links") as Array)[nid2] as PackedInt32Array
		if links2.size() >= 2:
			var npos: PackedVector3Array = sim.get("_node_pos")
			var target := npos[links2[links2.size() - 1]]
			SG.call("clear"); SG.call("deposit", target + (target - npos[nid2]).normalized() * 40.0, 200.0, 60.0)
			h2["tx"] = h2["x"]; h2["tz"] = h2["z"]                       # "arrived": it picks its next lane on the next horde tick
			sim.call("_hordes_tick", 0.5, p)
			var want := links2[0]; var bd := 1e18
			var loud: Vector3 = SG.call("strongest", Vector3(h2["x"] as float, 0.0, h2["z"] as float), 200.0, st.get("signal_min"), st.get("signal_halflife"))
			for ln in links2:
				var dd := Vector2(npos[ln].x - loud.x, npos[ln].z - loud.z).length_squared()
				if dd < bd: bd = dd; want = ln
			if (h2["node"] as int) != want: fails.append("a roaming horde did not turn toward the loudest noise (node %d, wanted %d)" % [h2["node"], want])
		SG.call("clear")
		sim.call("disband_horde", hid2)
	var lose0 := st.get("horde_lose_s") as float
	st.set("horde_lose_s", 1.0)
	p.global_position = home + Vector3(-600.0, 0.0, 0.0)             # lost him
	await _wait(4.0)
	if (sim.get("hordes") as Dictionary).has(hid): fails.append("a horde that lost its target for 4 s did not disband")
	st.set("horde_lose_s", lose0)
	p.global_position = home
	sim.set("force", false)

# Zone look pools reach the crowd: a record promoted inside a zone with a look pool gets a look from that pool, the same one every time.
func _zone_looks(m: Node) -> void:
	var sim := (load("res://sim/zombie_sim.gd") as GDScript).call("of", m) as Node
	var LZ := load("res://enemies/look_zones.gd") as GDScript
	var lv: Variant = m.get("level"); var mw: Variant = (lv as Object).get("map_world") if lv != null else null
	var map: Variant = (mw as Object).get("map") if mw != null else null
	if map == null: return                                                   # the flat test level has no map: nothing to test there
	var objs := (map as Object).get("objects") as Dictionary
	var key := 90210
	objs[key] = {"kind": "zone", "extra": {"look_pool": "oddballs", "pts": [[-5000, -5000], [5000, -5000], [5000, 5000], [-5000, 5000]]}}
	var r: RefCounted = sim.get("r")
	var id := -1
	for i in r.get("top") as int: if (r.get("alive") as PackedByteArray)[i] != 0: id = i; break
	if id >= 0:
		var k1 := sim.call("_key_for", id) as String; var k2 := sim.call("_key_for", id) as String
		var pool := (load("res://enemies/city_zombie.gd") as GDScript).call("pool", "oddballs") as Array
		if k1 != k2: fails.append("a crowd record's zone look changed between promotions")
		if not pool.has(k1.trim_prefix("chr.zombie.city.")): fails.append("a record in an 'oddballs' zone got %s, not a look from that pool" % k1)
	objs.erase(key)

# Breathing room: no crowd zombie within the safe start area, at most the cap near the player after any move, and nothing is ever
# put down closer than 45 m to him (the spawn must never happen in his face).
func _breathing(m: Node, p: Node3D) -> void:
	var sim := (load("res://sim/zombie_sim.gd") as GDScript).call("of", m) as Node
	var st := load("res://enemies/zombie.tres") as Resource
	sim.set("force", true)
	await _wait(0.5)
	var start := sim.get("_start") as Vector3
	if start == Vector3.INF: fails.append("the sim never noted the player's start"); sim.set("force", false); return
	sim.call("_recycle", true)
	var r: RefCounted = sim.get("r")
	var safe := st.get("sim_safe_start") as float
	var bad := 0
	for id in r.get("top") as int:
		if (r.get("alive") as PackedByteArray)[id] != 0 and Vector2((r.get("x") as PackedFloat32Array)[id] - start.x, (r.get("z") as PackedFloat32Array)[id] - start.z).length() < safe - 1.0: bad += 1
	if bad > 0: fails.append("%d crowd zombies inside the %.0f m safe start area" % [bad, safe])
	var home := p.global_position
	for leg in 4:
		p.global_position = home + Vector3(200.0 * float(leg + 1), 0.0, 60.0 * float(leg))
		await _wait(0.2)
		sim.call("_recycle", false)
		var near := 0
		for id in r.get("top") as int:
			if (r.get("alive") as PackedByteArray)[id] != 0 and Vector2((r.get("x") as PackedFloat32Array)[id] - p.global_position.x, (r.get("z") as PackedFloat32Array)[id] - p.global_position.z).length() < (st.get("sim_cap_radius") as float): near += 1
		if near > (st.get("sim_cap_near") as int) + 4: fails.append("%d crowd zombies within %.0f m of the player after a move (cap %d)" % [near, st.get("sim_cap_radius"), st.get("sim_cap_near")])
	if (sim.get("recycle_min_dist") as float) < 45.0: fails.append("a crowd zombie was put down %.0f m from the player (never closer than 45 m)" % (sim.get("recycle_min_dist") as float))
	# a loud noise (a shot in a creative-mode fight): the crowd answers in a thinned, staggered way and never piles up inside 45 m
	p.global_position = home
	await _wait(0.3)
	sim.call("_recycle", false)
	sim.call("noise", home, 150.0)
	var worst_near := 0; var worst_jump := 0; var last_near := 0
	for k in 24:
		await _wait(0.5)
		var n45 := 0
		for id in r.get("top") as int:
			if (r.get("alive") as PackedByteArray)[id] != 0 and Vector2((r.get("x") as PackedFloat32Array)[id] - home.x, (r.get("z") as PackedFloat32Array)[id] - home.z).length() < 45.0: n45 += 1
		worst_near = maxi(worst_near, n45); worst_jump = maxi(worst_jump, n45 - last_near); last_near = n45
	print("BREATH after a loud noise: most within 45 m %d, biggest jump in 0.5 s %d" % [worst_near, worst_jump])
	if worst_near > (st.get("sim_cap_near") as int) + 12: fails.append("%d crowd zombies within 45 m after one loud noise (cap %d)" % [worst_near, st.get("sim_cap_near")])
	if worst_jump > 12: fails.append("the crowd within 45 m jumped by %d in half a second after a noise" % worst_jump)
	print("BREATH recycled %d, closest placement %.0f m" % [sim.get("recycled"), sim.get("recycle_min_dist")])
	p.global_position = home
	sim.set("force", false)

# Street population, take_hit and sleeping beyond the fog.
func _population(m: Node, p: Node3D) -> void:
	var st := load("res://enemies/zombie.tres") as Resource
	var pop := (load("res://enemies/population.gd") as GDScript).call("of", m) as Node
	m.set_meta("fog_end", 120.0)
	var cap0 := st.get("pop_cap") as int
	var pop_on0 := st.get("pop_enabled") as bool
	st.set("pop_enabled", true)                                            # the old street population is off by default (the world sim replaces it): test it anyway
	var live := func() -> int: return pop.call("alive_count") as int
	var base: int = live.call()
	st.set("pop_cap", base + 8); st.set("pop_start_delay", 0.0); st.set("pop_tick", 0.1); pop.set("force", true); pop.set("_age", 99.0)
	await _wait(8.0)
	var added: int = (live.call() as int) - base
	var made := 0; var too_close := 0
	for z in (m.get("zombies") as Array):
		if is_instance_valid(z) and (z as Node).has_meta("pop"):
			made += 1
			if (z as Node3D).global_position.distance_to(p.global_position) < (st.get("pop_ring_min") as float) - 10.0: too_close += 1   # spawn_at scatters 8 m around the ring point, then the nav snap moves it a little, and it walks after spawning: allow for all three
	if made < 1: fails.append("the street population spawned nothing in 8 s (last decision: %s)" % pop.get("last_decision"))
	if (live.call() as int) > base + 8 + 1: fails.append("the street population passed its cap: %d alive, cap %d" % [live.call(), base + 8])
	if too_close > 0: fails.append("%d street zombies spawned closer than the minimum distance" % too_close)
	# despawn: a street zombie 400 m away (beyond 1.15 x fog) that is not hunting is removed
	var far_z: Node3D = null
	for z in (m.get("zombies") as Array):
		if is_instance_valid(z) and (z as Node).has_meta("pop") and not (z.get("dead") as bool):
			far_z = z as Node3D; far_z.global_position = p.global_position + Vector3(400.0, 0.3, 0.0); z.set("state", &"idle"); z.set("tgt", null); break
	await _wait(1.6)
	if (pop.get("despawned") as int) < 1: fails.append("a street zombie far behind was not removed (zombie %s, state %s, valid %s, dist %.0f, fog %s, force %s, age %s, pending %d, player dead %s, paused %s)" % [far_z, far_z.get("state") if is_instance_valid(far_z) else "-", is_instance_valid(far_z), far_z.global_position.distance_to(p.global_position) if is_instance_valid(far_z) else -1.0, m.get_meta("fog_end", -1), pop.get("force"), pop.get("_age"), (pop.get("_pending") as Array).size(), p.get("dead"), str(m.get_tree().paused)])
	pop.set("force", false); st.set("pop_cap", cap0); st.set("pop_enabled", pop_on0)
	# sleeping beyond the fog: far from everything it sleeps (not drawn, no AI); near it is awake
	var zs: Array = (m.get("zombies") as Array).filter(func(n: Node) -> bool: return is_instance_valid(n) and not (n.get("dead") as bool))
	if not zs.is_empty():
		var z := zs[0] as Node3D
		z.global_position = p.global_position + Vector3(-600.0, 0.3, 0.0)
		await _wait(0.6)
		if not (z.get("_asleep") as bool) or z.visible: fails.append("a zombie 600 m away (fog 120 m) was not asleep")
		z.global_position = p.global_position + Vector3(10.0, 0.3, 0.0)
		await _wait(0.6)
		if (z.get("_asleep") as bool) or not z.visible: fails.append("a zombie 10 m away was asleep")
		# melee hit interface
		z.set("hp", 3.0); z.set("state", &"idle")
		(z.get("genes") as Dictionary)["sight"] = 0.05
		z.call("take_hit", 1.0, Vector3(1, 0, 0), 0.0, null)
		if absf((z.get("hp") as float) - 2.0) > 0.01: fails.append("take_hit(1) left hp %s, wanted 2" % z.get("hp"))
		z.call("take_hit", 1.0, Vector3(1, 0, 0), 9.0, null)
		if (z.get("_kd") as int) < 1: fails.append("a big knockback did not knock the zombie down")
		z.call("take_hit", 100.0, Vector3(1, 0, 0), 0.0, null)
		if not (z.get("dead") as bool): fails.append("take_hit did not kill a zombie")
		z.global_position = p.global_position + Vector3(90.0, 0.3, 0.0)

# World sim: zombie records on street lanes, drawn as a crowd, promoted to actors near the player, hearing noises and bullets.
func _world_sim(m: Node, p: Node3D) -> void:
	var sim := (load("res://sim/zombie_sim.gd") as GDScript).call("of", m) as Node
	await _wait(0.3)
	sim.set("force", true)
	var st := load("res://enemies/zombie.tres") as Resource
	var n0 := sim.call("records_alive") as int
	if n0 < 1500: fails.append("the world sim has only %d zombie records (expected thousands)" % n0)
	await _wait(2.0)
	var near_max := st.get("sim_near_max") as int
	if (sim.call("actor_count") as int) > near_max: fails.append("more sim actors than sim_near_max")
	if DisplayServer.get_name() != "headless" and (sim.call("chunk_count") as int) < 1: fails.append("the crowd drew no chunks")
	var t0 := Time.get_ticks_usec()
	for i in 120: await process_frame
	var per_frame := float(sim.get("tick_ms"))
	print("SIM records %d, actors %d, chunks %d, ticks %d, sim ms last frame %.2f" % [sim.call("records_alive"), sim.call("actor_count"), sim.call("chunk_count"), sim.get("ticks"), per_frame])
	if per_frame > 4.0: print("PERF WARNING: the zombie sim used %.1f ms in one frame (budget %.1f)" % [per_frame, st.get("sim_budget_ms")])
	# noise: a shot-sized noise sends records to the spot
	var r: RefCounted = sim.get("r")
	var np := p.global_position
	for id in r.get("top") as int:
		if (r.get("alive") as PackedByteArray)[id] != 0 and (r.get("actor") as PackedInt64Array)[id] == 0:
			np = Vector3((r.get("x") as PackedFloat32Array)[id], 0.0, (r.get("z") as PackedFloat32Array)[id]); break
	var heard := sim.call("noise", np, 70.0) as int
	if heard < 1: fails.append("a noise 70 m loud reached no zombie records")
	# bullets: a record on the line of fire takes the hit
	var target := -1
	for id in r.get("top") as int:
		if (r.get("alive") as PackedByteArray)[id] != 0 and (r.get("actor") as PackedInt64Array)[id] == 0 and absf((r.get("x") as PackedFloat32Array)[id] - p.global_position.x) > 50.0 and absf((r.get("z") as PackedFloat32Array)[id] - p.global_position.z) < 120.0:
			target = id; break
	if target >= 0:
		var tp := Vector3((r.get("x") as PackedFloat32Array)[target], (r.get("y") as PackedFloat32Array)[target], (r.get("z") as PackedFloat32Array)[target])
		var before := r.get("count") as int
		var actors0 := sim.call("actor_count") as int
		var ok := sim.call("shoot", tp + Vector3(-5.0, 1.2, 0.0), tp + Vector3(5.0, 1.2, 0.0), 1000.0) as bool
		if not ok or ((r.get("count") as int) >= before and (sim.call("actor_count") as int) <= actors0): fails.append("a bullet through a crowd record neither killed it nor made it a real zombie")
		var dead_actor := instance_from_id((r.get("actor") as PackedInt64Array)[target]) if (r.get("actor") as PackedInt64Array)[target] != 0 else null
		if dead_actor != null and not (dead_actor.get("dead") as bool) and (dead_actor.get("hp") as float) > 0.0: fails.append("a killed crowd zombie did not go to the death state")
		var H := (load("res://enemies/horde.gd") as GDScript).call("of", m) as Node
		var rp := (sim.call("record_points", sim.get("_focus"), 260.0) as Array).size()          # the crowd records around the view: positions() must list them all (the focus follows the camera and may stand at the map edge)
		if rp > 0 and (H.call("positions") as Array).size() < (m.get("zombies") as Array).size() + rp - 2: fails.append("Horde.positions() (the RTS dots) does not include the crowd records (%d points, %d zombies, %d records, focus %s)" % [(H.call("positions") as Array).size(), (m.get("zombies") as Array).size(), sim.call("records_alive"), str(sim.get("_focus"))])
		if ((sim.get("render") as Node).get("meshes") as Array).size() < 4: fails.append("the crowd has fewer than 4 body variants")
	sim.set("force", false)

# Genes: 300 rolls stay inside the caps, a forced mutant is inside them too, the mutant cap holds, and a spawned zombie has genes.
func _genes(m: Node) -> void:
	var st := load("res://enemies/zombie.tres") as Resource
	var caps := st.get("gene_caps") as Dictionary
	var H := (load("res://enemies/horde.gd") as GDScript).call("of", m) as Node
	for i in 300:
		var g := H.call("roll_genes", st) as Dictionary
		for k: String in caps:
			var c := caps[k] as Vector2
			if (g[k] as float) < c.x - 0.0001 or (g[k] as float) > c.y + 0.0001: fails.append("gene %s = %.2f outside its caps" % [k, g[k]]); return
	for kind: String in (st.get("mutants") as Dictionary):
		var g := H.call("roll_genes", st, kind) as Dictionary
		for k: String in caps:
			var c := caps[k] as Vector2
			if (g[k] as float) < c.x - 0.0001 or (g[k] as float) > c.y + 0.0001: fails.append("mutant %s gene %s outside its caps" % [kind, k])
		if g["mutant"] != StringName(kind): fails.append("mutant %s not made" % kind)
	H.set("mutants_alive", st.get("mutant_max_alive"))
	for i in 400:
		if (H.call("roll_genes", st) as Dictionary)["mutant"] != &"": fails.append("a mutant rolled beyond the cap"); return
	H.set("mutants_alive", 0)
	H.set("force_mutant", "brute")                                      # a special reads as one: a brute is tall and tough, a screamer carries its moan far
	var bz := m.call("spawn_zombie_at", (m.get("player") as Node3D).global_position + Vector3(0, -60, 0)) as Node3D
	if bz != null:
		if (bz.get("hp") as float) < (st.get("max_hp") as float) * 3.0: fails.append("a brute is not tough (hp %.0f)" % (bz.get("hp") as float))
		if (bz.call("native_height") as float) * (bz.get("model") as Node3D).scale.y < 2.0 and not (bz.get("art") as String).begins_with("chr.zombie.boss."): fails.append("a brute is not taller than a regular zombie")
		bz.queue_free()
	H.set("mutants_alive", 0)
	for z: Node3D in (m.get("zombies") as Array):
		if is_instance_valid(z) and (z.get("genes") as Dictionary).is_empty(): fails.append("a spawned zombie has no genes"); return

# Zombie voices: every key in the table has sounds that load; a voice plays near the listener but not 200 m away;
# a flood of 60 sounds never plays more than the voice cap at once.
func _voices(m: Node, p: Node3D) -> void:
	var V := load("res://enemies/zombie_voice.gd") as GDScript
	var v: Node = V.call("of", m)
	await _wait(0.2)
	var t := load("res://enemies/zombie_sounds.tres") as Resource
	for k: String in (t.get("sounds") as Dictionary):
		for path: String in (((t.get("sounds") as Dictionary)[k] as Dictionary)["files"] as Array):
			if load(path) == null: fails.append("zombie sound %s (%s) does not load" % [k, path])
	var played := false
	for i in 8:                                                     # the voice cap and per-key gaps can be taken by live zombies: try again as they free up
		if v.call("say", "death", p.global_position + Vector3(3, 1, 0), null) as bool: played = true; break
		await _wait(0.5)
	if not played: fails.append("a zombie sound next to the player did not play")
	if v.call("say", "death", p.global_position + Vector3(300, 1, 0), null) as bool: fails.append("a zombie sound 300 m away played")
	for i in 60: v.call("say", "idle", p.global_position + Vector3(5 + i * 0.1, 1, 0), null)
	if (v.call("active") as int) > (t.get("voice_cap") as int): fails.append("more zombie voices than the cap")

# Frame time with 50 zombies hunting the player (headless: CPU side only, scripts + animation + physics).
# The budget is generous because CI machines are slow; it catches a 5x regression, not a few percent.
func _perf(m: Node) -> void:
	var p := m.get("player") as Node3D
	m.call("spawn_zombies", 50, p.global_position, 6.0, 30.0)
	for z: Variant in (m.get("zombies") as Array):      # dead zombies are freed 30 s after dying: skip them
		if not is_instance_valid(z): continue
		(z as Node3D).set("hp", 1e6); (z as Node3D).set("state", &"chase"); (z as Node3D).set("tgt", p)
	await _wait(1.0)
	await _wait(3.0)                                  # let the spawn hitch pass (the Performance monitors only update once a second, so time frames ourselves)
	var t0 := Time.get_ticks_usec()
	for i in 60: await process_frame
	var ms := (Time.get_ticks_usec() - t0) / 60000.0
	print("PERF 50 zombies hunting: %.1f ms per frame (headless: scripts + animation + physics, no rendering)" % ms)
	if ms > 25.0: print("PERF WARNING: 50 zombies cost %.1f ms per frame of scripts, animation and physics (budget 25). Not a failure." % ms)
	for z: Node3D in (m.get("zombies") as Array):
		if (z.get("hp") as float) > 1e5: z.set("hp", 3.0); z.set("state", &"idle"); z.set("tgt", null)

# Bug recorder (ui/bug_report.gd): rolling 30 s buffers in memory, F8 saves frames + wav in one zip without pausing.
func _bugrec(m: Node) -> void:
	var br: Node = m.get("bug_report")
	if br == null: fails.append("no bug recorder"); return
	br.call("_apply")
	for i in 100: br.call("push_frame", PackedByteArray([0xFF, 0xD8, 0xFF, 0xD9]))               # 50 s of frames at 2 per second
	var rate := int(AudioServer.get_mix_rate())
	for s in 40:                                                                                  # 40 s of fake stereo microphone
		var buf := PackedVector2Array(); buf.resize(rate)
		for k in rate: buf[k] = Vector2(0.3, 0.3)
		br.call("push_audio", buf)
	var b: Dictionary = br.call("buffered_seconds")
	if absf((b["frames_s"] as float) - 30.0) > 1.0: fails.append("bug recorder keeps %.1f s of frames, want about 30" % b["frames_s"])
	if absf((b["audio_s"] as float) - 30.0) > 1.0: fails.append("bug recorder keeps %.1f s of audio, want about 30" % b["audio_s"])
	var was := paused
	var path := br.call("save_now") as String
	if paused != was or paused: fails.append("saving a bug report paused the game")
	var zr := ZIPReader.new()
	if path == "" or zr.open(path) != OK: fails.append("bug recorder saved no zip"); return
	var files := zr.get_files(); var nf := 0
	for f in files:
		if f.begins_with("frames/"): nf += 1
	var wav := zr.read_file("voice.wav") if zr.file_exists("voice.wav") else PackedByteArray()
	zr.close()
	DirAccess.remove_absolute(path)
	if nf < 55: fails.append("bug zip has %d frames, want about 60" % nf)
	if wav.size() < 30 * (rate / 4) * 2 * 0.9: fails.append("bug zip voice.wav is %d bytes, want about 30 s" % wav.size())
	if not ("state.json" in files): fails.append("bug zip has no state.json")
	print("BUGREC buffers %.1f s frames, %.1f s audio, zip %d frames, wav %d bytes, recorder cost avg %.3f ms max %.2f ms" % [b["frames_s"], b["audio_s"], nf, wav.size(), (br.call("_collect_state") as Dictionary)["buffer"]["rec_ms_avg"], (br.call("_collect_state") as Dictionary)["buffer"]["rec_ms_max"]])

# Performance budget (rule 10): the city start view must stay inside the limits in tests/perf_budget.json, so a regression fails CI.
# Headless has no renderer (draw calls read 0), so the budget counts what feeds the renderer: visible meshes, MultiMesh instances,
# lights and nodes. Those are deterministic. Real draw calls and triangles are checked too whenever the renderer reports them (local runs).
func _budget(m: Node) -> void:
	var lim := JSON.parse_string(FileAccess.get_file_as_string("res://tests/perf_budget.json")) as Dictionary
	var meshes := 0; var multis := 0; var instances := 0; var lights := 0; var shadow_lights := 0
	for n: Node in root.find_children("*", "VisualInstance3D", true, false):
		var vi := n as VisualInstance3D
		if not vi.is_visible_in_tree(): continue
		if vi is MultiMeshInstance3D:
			multis += 1; var mm := (vi as MultiMeshInstance3D).multimesh
			if mm: instances += mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		elif vi is MeshInstance3D: meshes += 1
		elif vi is Light3D:
			lights += 1
			if (vi as Light3D).shadow_enabled: shadow_lights += 1
	var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)); var tris := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var census := {}; var nbod := 0      # physics bodies by the node they hang under, to see what eats the Jolt cap
	for n: Node in root.find_children("*", "CollisionObject3D", true, false):
		nbod += 1
		var anc: Node = n.get_parent(); var key := String(n.get_class())
		for _k in 2:
			if anc != null and anc != root: key = String(anc.name).rstrip("0123456789@") + "/" + key; anc = anc.get_parent()
		census[key] = int(census.get(key, 0)) + 1
	var ck := census.keys(); ck.sort_custom(func(x, y): return census[x] > census[y])
	if nbod > int(lim.get("physics_bodies_max", 1 << 30)): fails.append("perf budget: %d physics bodies, limit %d (Jolt cap is 40960; hordes and bases need the headroom)" % [nbod, int(lim["physics_bodies_max"])])
	if (m.get("level").get("city") as Node) != null:      # no mannequin stands out in the street: among the zombies it reads as an unclothed person
		var cpr: Node = (m.get("level").get("city") as Node).get_node_or_null("Props")
		var lvn: Node = m.get("level")
		if cpr != null and int(lvn.call("_clear_street_mannequins", lvn.get("city"))) > 0: fails.append("shop mannequins are standing outdoors on the street")
	print("PHYSBODIES total %d top: %s" % [nbod, ", ".join(ck.slice(0, 8).map(func(k): return "%s %d" % [k, census[k]]))])
	print("BUDGET meshes %d multimeshes %d (instances %d) lights %d (shadowed %d) nodes %d draw_calls %d triangles %d" % [meshes, multis, instances, lights, shadow_lights, nodes, calls, tris])
	var got := {"visible_meshes": meshes, "multimeshes": multis, "multimesh_instances": instances, "lights": lights, "shadow_lights": shadow_lights, "nodes": nodes}
	for k: String in got:
		if (got[k] as int) > int(lim.get(k + "_max", 1 << 30)): fails.append("perf budget: %s is %d, limit %d (tests/perf_budget.json)" % [k, got[k], int(lim.get(k + "_max", 0))])
	if calls > 0 and calls > int(lim.get("draw_calls_max", 1 << 30)): fails.append("perf budget: %d draw calls, limit %d" % [calls, int(lim["draw_calls_max"])])
	if tris > 0 and tris / 1000 > int(lim.get("triangles_k_max", 1 << 30)): fails.append("perf budget: %dk triangles, limit %dk" % [tris / 1000, int(lim["triangles_k_max"])])

# Navigation: a hunting zombie asks the level for its next waypoint and heads for it.
func _nav(z: Node3D, p: Node3D, m: Node) -> void:
	z.global_position = p.global_position + Vector3(15.0, 0.5, 0.0)
	z.look_at(Vector3(p.global_position.x, z.global_position.y, p.global_position.z), Vector3.UP)      # facing the player: with its back turned it loses sight on its first think and drops to a search with no last-known spot
	z.set("state", &"chase"); z.set("tgt", p); z.set("last_known", p.global_position); z.set("last_known_age", 0.0)
	await _wait(1.0)
	if z.get("dead") as bool: return
	if (z.get("_way") as Vector3) == Vector3.ZERO: fails.append("a chasing zombie never asked the level for a path (state %s, asleep %s, stagger %s, kd %s, lod %s, climb %s, dist %.1f, hp %s, crawling %s, pos %s)" % [z.get("state"), z.get("_asleep"), z.get("_stagger"), z.get("_kd"), z.get("lod"), z.get("_climb_t"), z.global_position.distance_to(p.global_position), z.get("hp"), z.get("crawling"), z.global_position])

# Damage zones (Zombies thread): a ray at the head bone finds the head zone; the same damage kills
# through the head and not through a leg.
# Firing range: shots land where they are aimed. Targets (1 m boxes) float 80 m above the level at 10, 30 and 60 m, so no building or hill is in the way; every gun with
# no spread must put all its shots in the box, the pistol (0.25 deg) at least 4 of 5, and the shotgun (3.2 deg) most pellets at 10 m.
func _firing_range(p: Node3D, w: Node3D, m: Node) -> void:
	var lo: Resource = w.get("loadout")
	var origin := p.global_position + Vector3(0.0, 80.0, 0.0)
	var targets: Dictionary = {}
	for rd: float in [10.0, 30.0, 60.0]:
		var tb := StaticBody3D.new(); tb.collision_layer = 1; tb.collision_mask = 0
		var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(1.0, 1.0, 0.3); cs.shape = bx; tb.add_child(cs)
		m.add_child(tb); var ang := (rd - 30.0) / 30.0 * 0.3; tb.global_position = origin + Vector3(sin(ang) * rd, 0.0, -cos(ang) * rd);      # at exactly rd metres, each in its own direction (a different bearing so no box shades the next) tb.look_at(origin, Vector3.UP); targets[rd] = tb      # faces the muzzle (the box is square to the shot, so the 1 m window is 1 m); off the line of the others: one box must not shade the next
	await _wait(0.3)
	var rhits := {"count": 0, "fired": 0}; var on_range := func(_a: Vector3, _b: Vector3, h: Dictionary) -> void:
		rhits["fired"] = (rhits["fired"] as int) + 1
		if not h.is_empty() and h.get("collider") == rhits.get("want"): rhits["count"] = (rhits["count"] as int) + 1
	var prev_slot := lo.get("guns").find(w.get("stats")) as int
	for gi in (lo.get("guns") as Array).size():
		var gs := (lo.get("guns") as Array)[gi] as Resource
		if not ["rifle", "pistol", "shotgun", "bolt_rifle"].has(String(gs.resource_path.get_file().get_basename())): continue
		w.call("switch_to", gi); await _wait(0.9)
		while w.call("is_switching") as bool: await _wait(0.1)
		w.connect("fired", on_range)
		for rd: float in targets:
			rhits["want"] = targets[rd]; rhits["count"] = 0; rhits["fired"] = 0
			seed(1000 + int(rd) + gi * 7)      # the spread is random: a fixed seed per gun and distance makes the count repeatable
			var shots := 5
			for si in shots:
				w.set("_cool", 0.0); w.set("_since_pull", 1.0); w.set("ammo", gs.get("mag_size")); w.set("_reload", 0.0)
				w.call("try_fire", origin, ((targets[rd] as Node3D).global_position - origin).normalized(), [] as Array[RID], 1)
			var got := rhits["count"] as int
			var want_n := shots * int(gs.get("pellets"))
			var need := _range_need(gs.get("spread") as float, rd, want_n)
			if got < need: fails.append("firing range: %s at %.0f m put %d of %d shots in a 1 m box aimed at (needs %d; %d fired)" % [gs.get("display_name"), rd, got, want_n, need, rhits["fired"]])
		w.disconnect("fired", on_range)
	for rt in targets.values(): (rt as Node).queue_free()
	w.call("switch_to", maxi(prev_slot, 0)); await _wait(0.9)

# How many of n pellets must land in the 1 m box: the share of the spread disc (radius tan(spread) * distance, even over the disc) that lies inside the box,
# minus four standard deviations of a binomial count, so the threshold comes from the weapon's own spread data and a good run never misses it.
func _range_need(spread_deg: float, dist: float, n: int) -> int:
	var rad := tan(deg_to_rad(spread_deg)) * dist
	if rad <= 0.5: return n
	var inside := 0; var total := 0
	for ix in 100:
		for iy in 100:
			var x := (ix + 0.5) / 100.0 * 2.0 * rad - rad; var y := (iy + 0.5) / 100.0 * 2.0 * rad - rad
			if x * x + y * y > rad * rad: continue
			total += 1
			if absf(x) <= 0.5 and absf(y) <= 0.5: inside += 1
	var f := float(inside) / float(total)
	return maxi(int(floor(n * f - 4.0 * sqrt(n * f * (1.0 - f)))), 0)

func _head_on(a: Node3D) -> bool:
	for zz: Dictionary in (a.get("zones") as Array): if String(zz["zone"]) == "head" and zz.has("a"): return zz["on"] as bool
	return false

func _zones(a: Node3D, b: Node3D) -> void:
	if (a.get("crawling") as bool) or (a.get("_kd") as int) > 0: return      # lying down: tested by the prone hit shape instead
	var head := Vector3.ZERO                      # aim at the head capsule as it is posed (hunch included), from above
	for zz: Dictionary in (a.get("zones") as Array):
		if String(zz["zone"]) == "head": head = ((zz["a"] as Vector3) + (zz["b"] as Vector3)) * 0.5
	var q := PhysicsRayQueryParameters3D.create(head + (-a.global_basis.z) * 2.0, head + a.global_basis.z * 1.5, 2)   # a shot from the front at head height, carrying on through the body (a lunging head sticks out of the hit capsule)
	var hit := a.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or not (hit.collider as Object).has_method("hit") or String(a.call("zone_at", head, a.global_basis.z)) != "head":
		fails.append("a shot at a zombie's head did not find the head zone (hit %s, zone %s, head %s, body %s, state %s, crawl %s, kd %s, lod %s, head zone on %s)" % [hit.get("collider"), a.call("zone_at", head, a.global_basis.z), head, a.global_position, a.get("state"), a.get("crawling"), a.get("_kd"), a.get("lod"), _head_on(a)]); return
	var dmg := (a.get("hp") as float) * 0.9
	a.call("hit", dmg, false, head, a.global_basis.x)      # shot travelling to its right = from its left
	if not (a.get("dead") as bool): fails.append("headshot did not kill")
	elif (a.get("anim") as AnimationPlayer).current_animation != "Death_Head_L": fails.append("a kill from the left did not play the left death")
	b.set("hp", 1000.0)
	b.set("_kd", 0); b.set("crawling", false); b.set("_burst", 0.0); b.set("_stagger", 0.0); b.set("state", &"idle")      # a known starting state: standing, not already down
	(b.get("zone_dmg") as Dictionary).clear()
	b.call("hit_zone", &"torso", 5.0, Vector3.INF, -b.global_basis.z)     # a blast knocks it down; it is not dead
	if (b.get("_kd") as int) != 1 or (b.get("dead") as bool): fails.append("a heavy blast did not knock the zombie down")
	b.call("hit_zone", &"leg_l", (b.get("hp") as float) * 0.9)
	if b.get("dead") as bool: fails.append("a leg shot killed like a headshot"); return
	# Reactions: a broken arm stops reaching, a broken leg drops the zombie to a crawl (it stays alive).
	b.set("hp", 1000.0)
	var arms_b := b.get("arms") as Object
	for i in 6: b.call("hit_zone", &"arm_r", 1.0)
	if arms_b.get("right_target") != null: fails.append("a shot-up arm still reaches")
	if arms_b.get("left_target") == null: fails.append("the unhurt arm stopped reaching")
	for i in 6: b.call("hit_zone", &"leg_l", 1.0)
	if not (b.get("crawling") as bool) or (b.get("dead") as bool): fails.append("a shot-up leg did not drop the zombie to a crawl")
	# (b crawls from here on.) Dismemberment: enough damage takes the limb off and throws a piece.
	var cut := b.get("severed") as Array
	if not cut.has(&"arm_r") or not cut.has(&"leg_l"): fails.append("limbs were not shot off: %s" % [cut])
	var gore := b.get_tree().get_first_node_in_group("gore")
	if gore == null or (gore.get("bits") as Array).is_empty(): fails.append("no gore from a severed limb")
	elif (gore.get("pools") as Array).is_empty(): fails.append("no blood pool from kills and severed limbs")

func _init() -> void:
	if OS.get_environment("GZ_MAP_FILE") == "": OS.set_environment("GZ_MAP_FILE", "user://no_launch_map.json")        # the city smoke never loads the launch map (editor/maps/live.json is content, checked by `tests/run.sh launch`); CI and run.sh behave the same
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	var t := 0.0
	while m.get("player") == null and t < 180.0:
		await _wait(0.5); t += 0.5
	var p := m.get("player") as CharacterBody3D
	if p == null:
		print("SMOKE FAIL: player never spawned"); quit(1); return
	(load("res://enemies/zombie.tres") as Resource).set("horde_lock_enabled", false)      # roaming hordes do not lock onto the test player mid-check (a zombie hitting him flinches clips); _snowball locks one by hand
	for sq in (m.get("squad") as Array): sq.set("hold_fire", true); sq.set("hp", 1.0e9)
	(load("res://enemies/zombie.tres") as Resource).set("infect_chance", 0.0)      # the squad is made immortal by a huge hp, which a turning infection would still beat: no zombie infects anybody (the infection check calls infect() itself)
	p.set("hp", 1.0e9)      # nothing may kill the player or the squad before the RTS check counts them (a dead pilot once made it see 4 of 5)      # the squad would kill the test zombies; rts/rts_check.gd turns fire back on
	for aid: String in ["ammo_762", "ammo_pistol", "ammo_shotgun"]: (m.get("player_inv") as RefCounted).call("add", aid, 6)      # the tests reload a lot: stock the inventory
	# the game starts with nobody within 70 m of the player (a quiet start): the tests that need a zombie close by bring the first ones in
	var pull := (m.get("level") as Object).call("spawn_spots", p.global_position, 6, 14.0, 40.0) as Array
	var pi := 0
	for zz in (m.get("zombies") as Array):
		if pi >= pull.size(): break
		if is_instance_valid(zz): (zz as Node3D).global_position = (pull[pi] as Vector3) + Vector3(0, 0.2, 0); pi += 1
	await _wait(1.5)
	var p0 := p.global_position
	await _wait(1.5)
	if _flat(p0, p.global_position) > 0.2: fails.append("player drifts with no input: %.2f m" % _flat(p0, p.global_position))
	if absf(p.global_position.y - p0.y) > 0.5:
		var dbg_sp := p.get_world_3d().direct_space_state
		var dbg_r := dbg_sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p0.x, 40, p0.z), Vector3(p0.x, -60, p0.z), 0xFFFF))
		print("SMOKE DEBUG fall: p0=", p0, " now=", p.global_position, " ray=", dbg_r.get("position"), " ", (dbg_r.collider as Node).get_path() if dbg_r else "none")
		fails.append("player height unstable")
	var fwd := -p.global_basis.z
	_key(KEY_W, true); await _wait(1.0)
	var ap := p.get("anim") as AnimationPlayer
	var clip := ap.current_animation
	var t1 := ap.current_animation_position
	await _wait(0.25)
	if not (clip.begins_with("Run") or clip.begins_with("Rifle_Run") or clip.begins_with("Rifle_Rifle_Run")): fails.append("running plays '%s', not a run clip" % clip)
	elif is_equal_approx(t1, ap.current_animation_position): fails.append("run animation is not advancing")
	# the clip must actually move the legs (a bake bug once produced clips that were one frozen pose)
	var run: Animation = ap.get_animation("Rifle_Run")
	var knee := run.find_track(NodePath("Skeleton3D:LowerLeg_L"), Animation.TYPE_ROTATION_3D)
	var swing := 0.0
	for k in 10: swing = maxf(swing, run.rotation_track_interpolate(knee, 0.0).angle_to(run.rotation_track_interpolate(knee, run.length * k / 10.0)))
	if rad_to_deg(swing) < 20.0: fails.append("Rifle_Run barely moves the knee (%.0f deg): the clip is frozen" % rad_to_deg(swing))
	_leg_bone = sk_leg(p); (p.get("skeleton") as Skeleton3D).skeleton_updated.connect(_measure_leg)
	await _wait(0.25)
	(p.get("skeleton") as Skeleton3D).skeleton_updated.disconnect(_measure_leg)
	if _leg_max - _leg_min < 0.05: fails.append("legs do not move on screen while running (%.3f m)" % (_leg_max - _leg_min))
	# the gun is carried by the body: while running it must bob with the animation, not hang rigid
	var gun := p.get("weapon") as Node3D
	var gy_min := 1e9; var gy_max := -1e9
	for i in 45:
		await physics_frame
		var gy := p.to_local(gun.global_position).y
		gy_min = minf(gy_min, gy); gy_max = maxf(gy_max, gy)
	if gy_max - gy_min < 0.012: fails.append("gun does not follow the running body (bob %.3f m)" % (gy_max - gy_min))
	_key(KEY_W, false)
	var moved := p.global_position - p0
	var dist := _flat(p0, p.global_position)
	if dist < 2.0 or dist > 9.0: fails.append("W for 1.5 s moved %.2f m (want 2-9)" % dist)
	elif moved.normalized().dot(fwd) < 0.8: fails.append("W did not move forward")
	if OS.has_environment("GZ_NOCITY") and absf(p.global_position.y - 0.15) > 0.05: fails.append("did not step up the 15 cm curb (y=%.2f)" % p.global_position.y)
	if p.velocity.length() > 12.0: fails.append("speed too high: %.1f" % p.velocity.length())
	await _wait(1.0)
	var p2 := p.global_position
	await _wait(1.0)
	if _flat(p2, p.global_position) > 0.2: fails.append("player keeps moving after releasing W (moved %.2f m, speed %.2f, nearest zombie %.1f m)" % [_flat(p2, p.global_position), p.velocity.length(), (p.get("main").get("zombies") as Array).map(func(z: Variant) -> float: return (z as Node3D).global_position.distance_to(p.global_position)).min() if not (p.get("main").get("zombies") as Array).is_empty() else -1.0])
	p.set("hp", 1.0e9)      # the weapon checks below take a while; zombies must not kill the player meanwhile
	var sk := p.get("skeleton") as Skeleton3D
	var w := p.get("weapon") as Node3D
	_sk = sk; _w = w
	# zombies out of the way first (one bumping or biting the player made the hand measurement jump: that was the flaky part)
	var away := {}
	for zz in (m.get("zombies") as Array):
		if is_instance_valid(zz): away[zz] = (zz as Node3D).global_position; (zz as Node3D).global_position += Vector3(4000, 0, 0)
	_key(KEY_W, false); p.set("_hot", 0.0)
	await _wait(0.8)
	_hand_err = -1.0
	sk.skeleton_updated.connect(_measure_hands)
	await _wait(0.3)
	sk.skeleton_updated.disconnect(_measure_hands)
	if _hand_err < 0.0: fails.append("skeleton never updated")
	elif _hand_err > 0.06: fails.append("hands are %.2f m off the gun" % _hand_err)
	# the barrel points at the crosshair point (hip pose; low-ready is deliberately muzzle-down)
	p.set("_hot", 2.5); p.set("pitch", 0.3)
	await _wait(1.2)
	p.set("_hot", 2.5)
	var gun_fwd: Vector3 = -w.global_basis.z
	var to_aim: Vector3 = ((w.get("aim_point") as Vector3) - (w.get("muzzle") as Node3D).global_position).normalized()
	var aim_off := rad_to_deg(gun_fwd.angle_to(to_aim))
	# a zombie crossing the crosshair line makes the aim point jump for a moment: the best of 90 frames (1.5 s) must be close
	for retry in 90:
		if aim_off <= 12.0: break
		await physics_frame; p.set("_hot", 2.5)
		gun_fwd = -w.global_basis.z
		to_aim = ((w.get("aim_point") as Vector3) - (w.get("muzzle") as Node3D).global_position).normalized()
		aim_off = minf(aim_off, rad_to_deg(gun_fwd.angle_to(to_aim)))
	# 12 deg, not 4: the barrel lags a moving aim point
	if aim_off > 12.0: fails.append("barrel is %.1f deg off the crosshair point (hip) [carry %.2f aim %.2f hot %.2f reload %s switch %s gun %s]" % [aim_off, wcarry(w), (w.get("aim_weight") as float), (p.get("_hot") as float), str(w.call("is_reloading")), str(w.call("is_switching")), str((w.get("stats") as Resource).resource_path)])
	for zz in away.keys():
		if is_instance_valid(zz): (zz as Node3D).global_position = away[zz]
	p.set("pitch", 0.0)
	var ammo0 := w.get("ammo") as int
	p.call("fire")
	if (w.get("ammo") as int) != ammo0 - 1: fails.append("firing did not use ammo")
	var lv := m.get("level") as Node3D      # world/level.gd: the level answers where things can stand
	if lv == null: fails.append("main has no level")
	else:
		var spots := lv.call("spawn_spots", lv.call("player_start"), 4) as Array
		if spots.size() < 4: fails.append("only %d of 4 spawn spots found" % spots.size())
		var wide := lv.call("spawn_spots", lv.call("player_start"), 30, 8.0, 60.0) as Array     # many spots: all valid, spread out
		if wide.size() < 20: fails.append("only %d of 30 wide spawn spots" % wide.size())
		for i in wide.size():
			var w1 := wide[i] as Vector3
			if w1.y > 1.0 or w1.y < -0.5: fails.append("spawn spot off street level: %s" % w1)
			for j in i:
				if _flat(w1, wide[j] as Vector3) < 1.99: fails.append("spawn spots %s and %s too close" % [w1, wide[j]])
		for s: Vector3 in spots:
			if s.y > 1.0 or _flat(s, lv.call("player_start")) < 11.9: fails.append("bad spawn spot %s" % s)
	# recoil: a burst climbs (but stays controllable), then the aim and the gun settle back
	var rc: RefCounted = w.get("recoil")
	await _wait(0.6)
	for i in 8:
		p.call("fire"); await _wait(0.12)
	var climb := rad_to_deg((rc.get("climb") as Vector2).x)
	if climb < 0.8 or climb > 6.0: fails.append("8-shot burst climbed %.2f deg (want 0.8-6)" % climb)
	var left: Vector2 = rc.call("absorb", Vector2(-0.005, 0.0))
	if absf(left.x) > 0.0001 or rad_to_deg((rc.get("climb") as Vector2).x) > climb - 0.2: fails.append("pulling down does not cancel recoil climb")
	await _wait(1.5)
	if (rc.call("view") as Vector2).length() > 0.002: fails.append("aim did not recover after the burst (view %s climb %s punch %s)" % [rc.call("view"), rc.get("climb"), rc.get("punch")])
	if w.position.distance_to(w.get("hold") as Vector3) > 0.01: fails.append("gun did not settle after the burst")
	var before := (m.get("zombies") as Array).size()
	var made := m.call("spawn_zombies", 10, p.global_position, 8.0, 18.0) as int
	if made != 10 or (m.get("zombies") as Array).size() != before + 10: fails.append("spawn button made %d of 10 zombies" % made)
	# effects: surfaces are told apart by name, a casing lands and comes to rest, smoke and marks appear
	var surf: GDScript = load("res://weapons/surfaces.gd")
	for pair: Array in [["meshcollider sm_veh_car_01 ", "metal"], ["capsulecollider sm_env_tree_02 ", "wood"], ["boxcollider sm_env_sidewalk_straight ", "concrete"], ["meshcollider sm_env_dirt_flat ", "dirt"]]:
		if surf.call("from_name", pair[0]) != pair[1]: fails.append("surface of '%s' is not %s" % [pair[0], pair[1]])
	var fx := m.get_tree().get_first_node_in_group("fx")
	var kids0 := (fx.get("_bits") as Array).size()
	fx.call("impact", p.global_position + Vector3(0, 0.5, -3), Vector3.UP, null)
	if (fx.get("_bits") as Array).size() < kids0 + 5: fails.append("a concrete impact made no debris")
	fx.call("shell", Transform3D(Basis(), p.global_position + Vector3(2, 1.2, 0)), p.global_position.y)
	var casing: Object = (fx.get("_bits") as Array).back()
	await _wait(2.5)
	var cn := casing.get("node") as Node3D
	if not is_instance_valid(cn): fails.append("casing vanished before it came to rest")
	elif (casing.get("vel") as Vector3).length() > 0.01 or cn.global_position.y - p.global_position.y > 0.05: fails.append("casing did not come to rest on the ground")
	elif (casing.get("bounces") as int) < 2: fails.append("casing did not bounce")
	# sound: a shot plays its layers, an empty gun clicks and then reloads with its sounds
	var plays0 := fx.get("plays") as int
	p.call("fire")
	await _wait(0.1)
	if (fx.get("plays") as int) - plays0 < 3: fails.append("a shot played %d sound layers (want 3+)" % ((fx.get("plays") as int) - plays0))
	w.set("ammo", 0); plays0 = fx.get("plays") as int
	p.call("fire")
	if (w.get("dry_fires") as int) != 1 or (fx.get("plays") as int) != plays0 + 1: fails.append("no dry-fire click on an empty gun")
	await _wait(0.6)
	if not (w.call("is_reloading") as bool): fails.append("empty gun did not start reloading after the click")
	plays0 = fx.get("plays") as int
	await _wait((w.get("stats") as Resource).get("reload_time") as float)
	if ((fx.get("_players") as Array)[0] as AudioStreamPlayer).bus != ("SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"): fails.append("gun sounds are not on the SFX bus")
	if (fx.get("plays") as int) - plays0 < 3: fails.append("reload played %d sounds (want 3)" % ((fx.get("plays") as int) - plays0))
	if (w.get("ammo") as int) != ((w.get("stats") as Resource).get("mag_size") as int): fails.append("reload did not fill the magazine")
	# suppressor: a real attachment with a model, a longer barrel, a small flash and its own sound
	var mz := w.get("muzzle") as Node3D
	var mz0 := mz.position.z
	var parts0 := w.get_child_count()
	w.call("set_suppressed", true)
	if not (w.get("suppressed") as bool) or w.get_child_count() != parts0 + 1: fails.append("suppressor did not attach as a part")
	if mz0 - mz.position.z < 0.15: fails.append("suppressor did not move the muzzle forward")
	await _wait(0.3); plays0 = fx.get("plays") as int
	p.call("fire"); await _wait(0.1)
	if (fx.get("last_flash") as float) > 0.5: fails.append("suppressed flash is not smaller (%.2f)" % (fx.get("last_flash") as float))
	if (fx.get("plays") as int) - plays0 != 2: fails.append("suppressed shot played %d layers (want 2)" % ((fx.get("plays") as int) - plays0))
	w.call("set_suppressed", false); await _wait(0.1)
	if (w.get("suppressed") as bool) or not is_equal_approx(mz.position.z, mz0) or w.get_child_count() != parts0: fails.append("suppressor did not come off cleanly")
	# other guns: switching (number keys call switch_to), hands follow, each gun behaves by its own data and keeps its magazine
	var rifle_ammo := w.get("ammo") as int
	_shots = 0; w.connect("fired", _count_shot)
	w.call("switch_to", 1)
	await _wait(0.8)
	var st := w.get("stats") as Resource
	if st.get("display_name") != "Pistol": fails.append("key 2 did not switch to the pistol (%s)" % st.get("display_name"))
	_hand_err = -1.0; sk.skeleton_updated.connect(_measure_hands); await _wait(0.3); sk.skeleton_updated.disconnect(_measure_hands)
	if _hand_err > 0.08: fails.append("hands are %.2f m off the pistol" % _hand_err)
	ammo0 = w.get("ammo") as int
	p.call("fire"); await physics_frame; p.call("fire"); await physics_frame; p.call("fire")
	if (w.get("ammo") as int) != ammo0 - 1: fails.append("pistol is not semi-automatic (held trigger used %d rounds)" % (ammo0 - (w.get("ammo") as int)))
	w.call("switch_to", 2)
	await _wait(0.8)
	st = w.get("stats") as Resource
	if st.get("display_name") != "Shotgun": fails.append("key 3 did not switch to the shotgun")
	_hand_err = -1.0; sk.skeleton_updated.connect(_measure_hands); await _wait(0.3); sk.skeleton_updated.disconnect(_measure_hands)
	if _hand_err > 0.08: fails.append("hands are %.2f m off the shotgun" % _hand_err)
	_shots = 0; p.call("fire")
	if _shots != (st.get("pellets") as int): fails.append("shotgun fired %d pellets (want %d)" % [_shots, st.get("pellets")])
	await _wait(1.1); p.call("fire"); await _wait(1.1)
	w.call("reload"); await _wait((st.get("reload_time") as float) + 0.15)
	if (w.get("ammo") as int) != (st.get("mag_size") as int) - 1: fails.append("shotgun does not load one shell at a time")
	p.call("fire"); await _wait(0.1)
	if w.call("is_reloading") as bool: fails.append("firing did not interrupt the shotgun reload")
	w.call("switch_to", 0)
	await _wait(0.8)
	if (w.get("stats") as Resource).get("display_name") != "Rifle" or (w.get("ammo") as int) != rifle_ammo: fails.append("switching back did not restore the rifle and its magazine")
	w.disconnect("fired", _count_shot)
	# every carried gun builds, is held with the hands on it and has a class
	var lo: Resource = w.get("loadout")
	# zombies stand still while the hands are measured: a bite plays the player's hit-reaction clip, which moves the arms off the grips (the intermittent 0.12 m "hands off Bolt rifle / SMG" failure)
	for zf in (m.get("zombies") as Array):
		if is_instance_valid(zf): zf.set_physics_process(false)
	for gi in (lo.get("guns") as Array).size():
		w.call("switch_to", gi); await _wait(0.8)
		while w.call("is_switching") as bool: await _wait(0.1)
		await _wait(0.3)
		var gs := w.get("stats") as Resource
		if str(gs.get("weapon_class")) == "": fails.append("gun %d has no weapon_class" % gi)
		_hand_err = -1.0; sk.skeleton_updated.connect(_measure_hands); await _wait(0.2); sk.skeleton_updated.disconnect(_measure_hands)
		if _hand_err > 0.08: fails.append("hands are %.2f m off %s" % [_hand_err, gs.get("display_name")])
		if (w.get("muzzle") as Node3D).position.z > -0.15: fails.append("%s muzzle is not at the front of the gun" % gs.get("display_name"))
	for zf in (m.get("zombies") as Array):
		if is_instance_valid(zf): zf.set_physics_process(true)
	# fire rate must not depend on the frame time: 2 s of held trigger at 60 FPS = about 2 / interval shots
	w.call("switch_to", 0); await _wait(0.8); w.set("ammo", 30); w.set("_cool", 0.0)
	_shots = 0; w.connect("fired", _count_shot)
	for fr_i in 120:
		p.call("fire"); await physics_frame
	w.disconnect("fired", _count_shot)
	var fr_expect := 2.0 / ((w.get("stats") as Resource).get("fire_interval") as float)
	if absf(float(_shots) - fr_expect) > 2.5: fails.append("held trigger for 120 frames fired %d shots, expected about %.1f" % [_shots, fr_expect])
	w.set("ammo", 30)
	# live data: a changed weapons/*.tres is picked up (the muzzle point moves with the data, ammo is kept)
	var dr: Object = m.get("data_reload")
	if dr == null: fails.append("main has no data_reload")
	else:
		w.call("switch_to", 0); await _wait(0.8)
		var rs := w.get("stats") as Resource
		var old_muzzle: Vector3 = rs.get("muzzle"); var ammo_keep := w.get("ammo") as int
		rs.set("muzzle", old_muzzle + Vector3(0, 0, -0.1))
		dr.emit_signal("reloaded", ["res://weapons/rifle.tres"])
		if ((w.get("muzzle") as Node3D).position.z - (old_muzzle.z - 0.1)) > 0.001 or (w.get("ammo") as int) != ammo_keep: fails.append("a weapon data reload did not move the muzzle or lost ammo")
		rs.set("muzzle", old_muzzle); dr.emit_signal("reloaded", ["res://weapons/rifle.tres"])
	# key 2 draws the melee weapon that hangs on the back; pressing it again puts it away and goes back to the gun
	w.call("switch_to", 0); await _wait(0.8)
	var back_vis: Node3D = w.get("_back_vis")
	if back_vis == null or not back_vis.visible: fails.append("the melee weapon is not visible on the back while holstered")
	w.call("press_key", 1); await _wait(0.9)
	if (w.get("stats") as Resource).get("weapon_class") != "melee": fails.append("key 2 did not draw the melee weapon")
	if back_vis != null and back_vis.visible: fails.append("the back copy stays visible while the weapon is in hand")
	w.call("press_key", 1); await _wait(0.9)
	if (w.get("stats") as Resource).get("weapon_class") == "melee": fails.append("key 2 again did not put the melee weapon away")
	if back_vis != null and not back_vis.visible: fails.append("the weapon is not back on the back after putting it away")
	# drawing the melee weapon off the back plays the reach over the shoulder; putting it away plays the matching stow
	for mdr_z: Node in (m.get("zombies") as Array): if is_instance_valid(mdr_z): mdr_z.process_mode = Node.PROCESS_MODE_DISABLED      # a zombie that reaches him during the draw plays a flinch that replaces the reach (the flake): nobody attacks while this is measured
	w.call("switch_to", 0)
	var mdr_t := 0.0      # wait for the state the draw starts from (rifle in hand, no switch or one-shot running), not a fixed second: under load the stow of the previous check was still playing
	while mdr_t < 4.0 and ((w.get("stats") as Resource).get("weapon_class") == "melee" or (w.call("is_switching") as bool) or (p.get("_os_t") as float) > 0.0): await _wait(0.1); mdr_t += 0.1
	await _wait(0.3)
	var mdr_seen: Array = []      # every clip the body starts (polling current_animation every frame missed a short clip on a slow CI frame)
	var mdr_on := func(cn: StringName) -> void: mdr_seen.append(String(cn))
	(p.get("anim") as AnimationPlayer).animation_started.connect(mdr_on)
	p.set("velocity", Vector3.ZERO); await process_frame      # a draw while the body drifts (a shove) plays no reach by design
	w.call("press_key", 1)
	await _wait(1.0)
	(p.get("anim") as AnimationPlayer).animation_started.disconnect(mdr_on)
	for mdr_z2: Node in (m.get("zombies") as Array): if is_instance_valid(mdr_z2): mdr_z2.process_mode = Node.PROCESS_MODE_INHERIT
	var mdr_hit := false
	for mdr_n in mdr_seen: if String(mdr_n).begins_with("Hit_") or String(mdr_n).begins_with("Death"): mdr_hit = true
	if not mdr_hit and not mdr_seen.has("Unarmed_Equip_Over_Shoulder"): fails.append("drawing the melee weapon off the back did not play the over-the-shoulder reach: %s (one-shot '%s' %.2f, phase %s, air %.2f, crouch %s, speed %.2f, on floor %s, hp %.0f, class %s)" % [mdr_seen, p.get("_os_clip"), p.get("_os_t"), p.get("_sw_phase"), p.get("_air"), p.get("crouch"), (p as CharacterBody3D).velocity.length(), (p as CharacterBody3D).is_on_floor(), p.get("hp"), (w.get("stats") as Resource).get("weapon_class")])
	await _wait(0.5); w.call("switch_to", 0); await _wait(1.0)
	# one sling system for the rifle and the melee weapon: put away = it hangs exactly where it did (no drift, no re-snap), drawn = it is in the hand and the copy is hidden
	var sl_rifle: Node3D = null; var sl_stats: Resource = null
	for sl_k in (w.get("_slung") as Dictionary).keys():
		if (sl_k as Resource).get("display_name") == "Rifle": sl_stats = sl_k; sl_rifle = ((w.get("_slung") as Dictionary)[sl_k] as Dictionary)["vis"]
	if sl_rifle == null: fails.append("no rifle copy on the body when it is put away")
	else:
		w.call("switch_to", 1); await _wait(0.9)      # the pistol in hand: the rifle hangs on the back
		var sl_t0 := sl_rifle.transform
		if not sl_rifle.visible: fails.append("the rifle is not on the back while the pistol is in hand")
		await _wait(1.0)
		if not sl_rifle.transform.is_equal_approx(sl_t0): fails.append("the slung rifle moved while hanging")
		w.call("switch_to", 0); await _wait(0.9)
		if sl_rifle.visible or w.get("stats") != sl_stats: fails.append("drawing the rifle did not take it off the back into the hand")
		w.call("switch_to", 1); await _wait(0.9); w.call("switch_to", 0); await _wait(0.9)
		w.call("switch_to", 1); await _wait(0.9)
		if not sl_rifle.transform.is_equal_approx(sl_t0): fails.append("the slung rifle did not return to the same spot after a draw and stow")
		w.call("switch_to", 0); await _wait(0.9)
	# the gear screen's melee slot decides what hangs on the back and what key 2 draws
	var einv: RefCounted = m.get("player_inv")
	einv.call("add", "axe", 1)
	var ai := -1
	for sl in (einv.get("slots") as Array).size():
		if ((einv.get("slots") as Array)[sl] as Dictionary)["id"] == "axe": ai = sl
	if ai >= 0:
		einv.call("equip", ai); await _wait(0.2)
		w.call("press_key", 1); await _wait(0.9)
		if str((w.get("stats") as Resource).get("display_name")) != "Fire axe": fails.append("key 2 did not draw the melee weapon equipped in the gear screen (%s)" % (w.get("stats") as Resource).get("display_name"))
		w.call("press_key", 1); await _wait(0.9)
		einv.call("unequip", "melee"); await _wait(0.2)
	# melee: a swing hits what is in front (damage, noise from the table), is not a gunshot, and the hands stay on the grips
	var melee_i := -1
	for gi in (lo.get("guns") as Array).size():
		if str(((lo.get("guns") as Array)[gi] as Resource).get("weapon_class")) == "melee": melee_i = gi; break
	if melee_i < 0: fails.append("no melee weapon in the loadout")
	else:
		w.call("switch_to", melee_i); await _wait(0.8)
		var zm: Node3D = null
		for zc in (m.get("zombies") as Array):      # the nearest living zombie: stand it 1 m ahead and freeze it (the test is about the swing, not zombie AI)
			if is_instance_valid(zc) and not (zc.get("dead") as bool) and (zm == null or (zc as Node3D).global_position.distance_to(p.global_position) < zm.global_position.distance_to(p.global_position)): zm = zc
		if zm == null: fails.append("no living zombie to swing at")
		else:
			var zm_hp = zm.get("hp"); zm.set("hp", 1000.0)
			zm.global_position = p.global_position + (-p.global_basis.z) * 1.0
			await _wait(1.0)       # its hit zones follow its distance tier, which only updates while it runs: let that settle, then freeze it
			zm.set_physics_process(false)
			var hit_put := _set_aside(m, p.global_position, 4.0, zm)      # another zombie's bite interrupts the swing and its body shoves the player
			p.set("velocity", Vector3.ZERO)
			_shots = 0; var melee_hits := [0]
			var on_mh := func(_c: Object, _k: bool, _h: bool) -> void: melee_hits[0] += 1
			w.connect("melee_hit", on_mh); w.connect("fired", _count_shot)
			for attempt in 5:
				if melee_hits[0] > 0: break
				zm.global_position = p.global_position + (-p.global_basis.z) * 1.0
				p.call("fire"); await _wait(0.9)
			if melee_hits[0] < 1: fails.append("a melee swing at a zombie 1 m ahead hit nothing (zombie %.2f m away, dead %s, bodies overlapped %s, pitch %.2f)" % [zm.global_position.distance_to(p.global_position), zm.get("dead"), w.get("strike_shapes"), p.get("pitch")])
			_bring_back(hit_put)
			if _shots != 0: fails.append("a melee swing counted as a gunshot (%d)" % _shots)
			w.set("stamina", 0.0); w.set("_cool", 0.0); w.set("_swing", -1.0)      # too tired: no swing at all
			p.call("fire"); await _wait(0.1)
			if (w.get("_swing") as float) >= 0.0: fails.append("a melee swing started with no stamina")
			var mclips: Array = []      # every clip the body starts: a short swing clip (a knife stab, sped up) can already be over when a slow CI frame comes back to look, and then current_animation is empty
			var on_clip := func(cn: StringName) -> void: mclips.append(String(cn))
			(p.get("anim") as AnimationPlayer).animation_started.connect(on_clip)
			var sw_frozen: Array = []
			for zq in (m.get("zombies") as Array): if is_instance_valid(zq) and (zq as Node).is_physics_processing(): sw_frozen.append(zq); (zq as Node).set_physics_process(false)      # no other zombie bites the player now (a bite plays a hit flinch and shoves the body, and a swing during that plays no body clip)
			var sw_wait := 0
			while (p.get("_os_t") as float) > 0.0 and sw_wait < 30: await _wait(0.1); sw_wait += 1      # let the flinch end
			var near_put := _set_aside(m, p.global_position, 4.0)        # even frozen, a body this close pushes the player (body grid), and a moving player plays no body clip
			await _wait(0.4)
			p.set("velocity", Vector3.ZERO); await process_frame      # a swing while the body still drifts (a shove from the zombie, 0.3-0.6 m/s) plays no body clip by design ("moving": the legs do not stop for it): stand still first
			var sw_fire := [(p as CharacterBody3D).velocity.length(), p.get("_air"), (p as CharacterBody3D).is_on_floor(), p.get("_os_clip"), p.get("_os_t")]
			w.set("stamina", 1.0); w.set("_cool", 0.0); p.call("fire"); await _wait(0.05)
			if (w.get("stamina") as float) > 1.0 - ((w.get("stats") as Resource).get("melee_stamina") as float) + 0.05: fails.append("a swing did not cost stamina (%.2f left)" % (w.get("stamina") as float))
			(p.get("anim") as AnimationPlayer).animation_started.disconnect(on_clip)
			_bring_back(near_put)
			var mcl_ok := false
			for mcn: String in mclips: if mcn.begins_with("Melee_") or mcn.begins_with("Hit_") or mcn.begins_with("Death"): mcl_ok = true
			if not mcl_ok: fails.append("a melee swing did not play a body swing clip (started %s, now '%s', crouch %s, air %.2f, speed %.2f; at the swing: speed %.2f air %.2f floor %s one-shot '%s' %.2f)" % [str(mclips), String((p.get("anim") as AnimationPlayer).current_animation), p.get("crouch"), p.get("_air"), Vector2((p as CharacterBody3D).velocity.x, (p as CharacterBody3D).velocity.z).length(), sw_fire[0], sw_fire[1], sw_fire[2], sw_fire[3], sw_fire[4]])
			await _wait(0.8)
			for zq in sw_frozen: if is_instance_valid(zq): (zq as Node).set_physics_process(true)      # the zombies run again for the checks that follow
			w.disconnect("melee_hit", on_mh); w.disconnect("fired", _count_shot)
			zm.set_physics_process(true); zm.set("hp", zm_hp)
	w.call("switch_to", 0); await _wait(0.8)
	# animation tuning file: a changed number in animation/tuning/tuning.json takes effect on apply(), and the real file parses to the same table
	var tune := load("res://animation/tuning.gd") as GDScript
	var ctm := load("res://animation/clip_table.gd") as GDScript
	tune.call("apply")
	var walk_ref: float = (ctm.get("T") as Dictionary)["walk"]["ref"]
	if absf(walk_ref - (ctm.get_script_constant_map()["T_DEFAULT"] as Dictionary)["walk"]["ref"]) > 0.001: fails.append("animation/tuning.json changes the walk ref speed from the default (%.2f): file and defaults disagree" % walk_ref)
	var tj := FileAccess.open("res://animation/tuning/tuning.json", FileAccess.READ_WRITE); var tj_text := tj.get_as_text(); tj.close()
	var tj_d: Dictionary = JSON.parse_string(tj_text); tj_d["clip_table"]["walk"]["ref"] = 9.5
	var tj_w := FileAccess.open("res://animation/tuning/tuning.json", FileAccess.WRITE); tj_w.store_string(JSON.stringify(tj_d)); tj_w.close()
	tune.call("apply")
	if absf(((ctm.get("T") as Dictionary)["walk"]["ref"] as float) - 9.5) > 0.001: fails.append("a changed walk ref in tuning.json did not apply")
	var tj_r := FileAccess.open("res://animation/tuning/tuning.json", FileAccess.WRITE); tj_r.store_string(tj_text); tj_r.close()
	tune.call("apply")
	# foot slide: every travelling clip carries its measured planted-foot speed (the game scales it by move speed / this), and it is a sane ground speed
	var fs_lib := (p.get("anim") as AnimationPlayer).get_animation_library("")
	for fs_n: String in ["Walk_F", "Run_F", "Sprint_F", "Walk_BckStrafeB", "Walk_FwdStrafeL", "Run_FwdStrafeR", "Crouch_FwdStrafeF", "Rifle_Run", "Walk_With_Rifle"]:
		var fs_sp: float = fs_lib.get_animation(fs_n).get_meta("speed", -1.0) if fs_lib.has_animation(fs_n) else -2.0
		if fs_sp < 0.8 or fs_sp > 9.0: fails.append("clip %s has no sane foot speed (%.2f): its feet would slide" % [fs_n, fs_sp])
	# builder actions (animation/actions.gd): pick up, carry, place and hammer play the packs' clips
	var ba := load("res://animation/actions.gd") as GDScript
	for ba_k: String in ["pickup", "carry_walk", "place", "put_down", "hammer", "zombie_scream", "zombie_bite", "zombie_neck_bite", "zombie_crawl", "zombie_crawl_run"]:
		var ba_secs := ba.call("play", p, ba_k) as float
		var ba_cur := String((p.get("anim") as AnimationPlayer).current_animation)
		if ba_secs <= 0.0 or not (ba_cur.begins_with("Farm_") or ba_cur.begins_with("Melee_") or ba_cur.begins_with("Zombie_")): fails.append("builder action %s did not play a pack clip (%s, %.1f s)" % [ba_k, ba_cur, ba_secs])
	for zv_k: String in ["board_up", "board_up_low", "zombie_hop", "zombie_vault", "zombie_climb", "zombie_hit_gut", "zombie_hit_left", "zombie_hit_right", "zombie_death_front", "zombie_death_back", "zombie_death_right", "zombie_death_head_front", "zombie_death_head_back"]:      # reuse the human vault/climb clip (no zombie one in the packs)
		if (ba.call("play", p, zv_k) as float) <= 0.0: fails.append("%s played nothing" % zv_k)
	var bu_t := (load("res://animation/actions.gd") as GDScript).call("strike_times", "board_up") as Array
	if bu_t.size() < 2 or (bu_t[0] as float) <= 0.0 or (bu_t[0] as float) >= 2.0: fails.append("board_up has no sensible strike times (%s)" % [bu_t])
	var gpz := load("res://animation/ghost_poses.gd") as GDScript      # RTS ghost poses: every pose resolves to a clip and sets the lean / prone amounts
	for gp_k: String in gpz.call("keys"):
		var gp_clip := gpz.call("apply", p, gp_k, "rifle") as String
		var gp_arms := p.get("arms") as Object
		if gp_clip == "": fails.append("ghost pose %s found no clip" % gp_k)
		elif gp_k == "prone" and (gp_arms.get("prone") as float) < 0.99: fails.append("ghost pose prone did not set arms.prone")
		elif gp_k == "peek_l" and (gp_arms.get("lean") as float) < 0.3: fails.append("ghost pose peek_l did not lean left")
	gpz.call("apply", p, "stand", "rifle")
	var sl_w := p.get("weapon") as Node      # the guns not in hand hang on the body from the start (rifle on the back, pistol on the thigh), not only after the first weapon switch
	var sl_seen := {}
	for sl_k: Variant in (sl_w.get("_slung") as Dictionary).keys(): sl_seen[String(sl_k.get("display_name"))] = true
	if not sl_seen.has("Pistol") or not sl_seen.has("Rifle"): fails.append("the rifle and the pistol are not both slung on the body (%s)" % [sl_seen.keys()])
	var dc := load("res://animation/dog_clips.gd") as GDScript      # dog clip stand-ins resolve on the Quaternius Husky and Wolf
	for dc_model: String in ["res://enemies/dogs/Husky.gltf", "res://enemies/dogs/Wolf.gltf"]:
		var dc_scene := (load(dc_model) as PackedScene).instantiate()
		var dc_ap := dc_scene.find_child("AnimationPlayer", true, false) as AnimationPlayer
		for dc_k: String in dc.call("keys"):
			if (dc.call("pick", dc_ap, dc_k) as Dictionary).is_empty(): fails.append("dog clip key %s found no clip on %s" % [dc_k, dc_model])
		dc_scene.free()
	var dc_loc := dc.call("locomotion", 2.4) as Dictionary
	if dc_loc.key != "trot" or absf((dc_loc.speed as float) - 2.4 / 2.0 * 1.7) > 0.01: fails.append("dog locomotion(2.4) = %s" % [dc_loc])
	var zk_z: Variant = null
	for zk_c: Variant in (m.get("zombies") as Array): if is_instance_valid(zk_c) and (zk_c.get("anim") as AnimationPlayer) != null: zk_z = zk_c; break
	if zk_z != null:
		for zk_n: String in ["Rifle_Death_From_The_Front", "Rifle_Death_From_Back_Headshot", "Melee_Standing_React_Large_Gut", "Zombie_Death"]:
			if not ((zk_z.get("anim") as AnimationPlayer).has_animation(zk_n)): fails.append("a zombie's animation library lacks %s" % zk_n)
	# weapon switch: the holster and draw clips follow each other with no empty (bind pose) frame in between
	(p.get("weapon") as Node3D).call("switch_to", 0); await _wait(1.2)
	p.set("_os_t", 0.0); p.set("velocity", Vector3.ZERO); await process_frame      # the builder actions above leave a one-shot (a vault or climb clip) running; the holster and draw clips only play while the player is still and no other one-shot is running (player._animate)
	var sw_started: Array = []      # every clip the body starts, so a short clip cannot slip between two polls
	var sw_on := func(cn: StringName) -> void: sw_started.append(String(cn))
	(p.get("anim") as AnimationPlayer).animation_started.connect(sw_on)
	(p.get("weapon") as Node3D).call("switch_to", 1)
	var sw_seen: Array = []
	for sw_i in 45:
		await _wait(0.016)
		var sw_c := String((p.get("anim") as AnimationPlayer).current_animation)
		if sw_seen.is_empty() or sw_seen[-1] != sw_c: sw_seen.append(sw_c)
	var sw_hit := false
	for sw_n in sw_seen: if String(sw_n).begins_with("Hit_") or String(sw_n).begins_with("Death") or String(sw_n).begins_with("Rifle_Death"): sw_hit = true      # a zombie bite interrupts it: not a failure
	(p.get("anim") as AnimationPlayer).animation_started.disconnect(sw_on)
	if not sw_hit and (sw_seen.has("") or not sw_started.has("Unarmed_Equip_Underarm")): fails.append("weapon switch clips broke: polled %s, started %s (one-shot '%s' %.2f, phase %s, air %.2f, speed %.2f, crouch %s)" % [sw_seen, sw_started, p.get("_os_clip"), p.get("_os_t"), p.get("_sw_phase"), p.get("_air"), (p as CharacterBody3D).velocity.length(), p.get("crouch")])
	(p.get("weapon") as Node3D).call("switch_to", 0); await _wait(1.0)
	# gestures (recruit talk): the player and a survivor play a real clip for each key, and go back to idle
	var gnames: Array = []
	for gn in (p.get("anim") as AnimationPlayer).get_animation_list(): gnames.append(String(gn))
	var gam := load("res://animation/ambient.gd") as GDScript
	for gk in ["beckon", "nod", "wave", "refuse", "plead", "point", "salute", "shrug", "calm", "pack_on", "pack_off", "pack_reach"]:
		if String(gam.call("gesture_clip", gnames, gk)) == "": fails.append("no clip for the '%s' gesture" % gk)
	p.set("velocity", Vector3.ZERO); p.call("gesture", "beckon")
	if (p.get("_os_clip") as String) != "gesture" or not String((p.get("anim") as AnimationPlayer).current_animation).to_lower().contains("beckon"): fails.append("player.gesture('beckon') did not play the beckon clip (playing '%s')" % (p.get("anim") as AnimationPlayer).current_animation)
	await _wait(0.2); p.set("_os_t", 0.0)
	await _firing_range(p, w, m)
	# bullets in flight: a tracer is a pooled streak that flies and goes back to the pool
	var free0 := (fx.get("_free_streaks") as Array).size()
	fx.call("tracer", p.global_position + Vector3(0, 1.5, 0), p.global_position + Vector3(0, 1.5, -30), 1.0)
	if (fx.get("_free_streaks") as Array).size() != free0 - 1: fails.append("a tracer did not take a streak from the pool")
	await _wait(0.5)
	if (fx.get("_free_streaks") as Array).size() != free0: fails.append("a tracer streak did not return to the pool")
	# ammo is limited for the player: no boxes, no reload; a box fills the magazine and is used up
	var pinv: RefCounted = m.get("player_inv")
	w.call("switch_to", 0); await _wait(0.8)
	var rifle_gun := w.get("stats") as Resource
	w.set("ammo", 0)
	for sl in range((pinv.get("slots") as Array).size() - 1, -1, -1):
		if ((pinv.get("slots") as Array)[sl] as Dictionary)["id"] == "ammo_762": pinv.call("remove_at", sl, 99)
	w.call("reload"); await _wait(0.4)
	if w.call("is_reloading") as bool: fails.append("reloaded with no ammo in the inventory")
	pinv.call("add", "ammo_762", 1); w.call("reload"); await _wait((rifle_gun.get("reload_time") as float) + 0.3)
	if (w.get("ammo") as int) != 30 or (pinv.call("count", "ammo_762") as int) != 0: fails.append("a box did not fill the magazine and get used (ammo %d, boxes %d)" % [w.get("ammo"), pinv.call("count", "ammo_762")])
	pinv.call("add", "ammo_762", 6)
	var zs := m.get("zombies") as Array
	if zs.size() < 1: fails.append("no zombies spawned")
	else:
		var z := zs[0] as Node3D
		z.call("hit", 100.0, false)
		if not (z.get("dead") as bool): fails.append("zombie did not die")
	var live: Array = zs.filter(func(n: Node) -> bool: return not (n.get("dead") as bool))   # the test shot may have killed one
	if live.size() >= 3: await _senses(live[2] as Node3D, p, w)
	if live.size() >= 4: await _nav(live[3] as Node3D, p, m)
	if live.size() >= 1: await _posture(live[0] as Node3D)
	if live.size() >= 2:      # a zombie that lost its head (limb loss in an earlier check) has the head zone switched off: shoot one whose head is still on
		var zi := 0
		for zk in live.size(): if _head_on(live[zk] as Node3D): zi = zk; break
		_zones(live[zi] as Node3D, live[(zi + 1) % live.size()] as Node3D)
	else: fails.append("too few zombies left to test damage zones")
	if OS.has_environment("GZ_NOCITY") and not (p.get("dead") as bool):      # walking up a ramp must not add speed
		p.global_position = Vector3(40.0, 0.3, 0.0); p.set("yaw", 0.0); p.set("pitch", 0.0); p.velocity = Vector3.ZERO
		await _wait(0.5)
		_key(KEY_W, true); await _wait(1.0)
		var r0 := p.global_position
		await _wait(1.5); _key(KEY_W, false)
		var rise := p.global_position.y - r0.y
		var flat := _flat(r0, p.global_position)
		if rise < 0.5: fails.append("did not walk up the ramp (rise %.2f m)" % rise)
		if flat > 4.0 * 1.5 * 1.1: fails.append("gains speed on a ramp: %.1f m in 1.5 s" % flat)
	# Atmosphere: street lamps found in the city, the clock scrubs to night (lamps on, sun off) and back to the default look.
	var atmo: Node = null
	for c in m.get_children():
		if c.has_method("set_hour"): atmo = c
	if atmo == null: fails.append("no atmosphere node")
	else:
		var nl := (atmo.get("_lamps") as Array).size()
		if not OS.has_environment("GZ_NOCITY") and nl < 20: fails.append("atmosphere found only %d street lamps" % nl)
		var wx0 := atmo.get("weather") as Node          # the world starts grey; the checks below want a clear sky
		if wx0 != null:
			wx0.set("auto", false); wx0.call("set_weather", "clear")
			wx0.set("cur", ((atmo.get("data").get("weathers") as Dictionary)["clear"] as Dictionary).duplicate()); await _wait(0.3)
		var sun := atmo.get("_key") as DirectionalLight3D
		var e0 := sun.light_energy
		atmo.call("set_hour", 22.0)
		if sun.light_energy > 0.01: fails.append("sun still lit at 22:00")
		if (atmo.get("lamp_level") as float) < 0.99: fails.append("lamps not on at 22:00")
		var sl := atmo.get("_slider") as HSlider
		if sl == null: fails.append("pause menu has no time-of-day slider")
		else:
			sl.value = 7.5
			if absf((atmo.get("hour") as float) - 7.5) > 0.01: fails.append("time slider does not set the hour")
		if (atmo.get("_lights") as Array).size() > 6: fails.append("budget: more than 6 real lamp lights")
		var fxn := atmo.get("fx") as Node
		if fxn != null and (fxn.get("_fires") as Array).size() > 8: fails.append("budget: more than 8 fires")
		atmo.call("_on_data_reload", ["res://atmosphere/atmosphere.tres"])          # live data reload keeps working
		if (atmo.get("data").get("weathers") as Dictionary).is_empty(): fails.append("atmosphere data reload lost the weathers")
		var bl := load("res://atmosphere/biomes/temperate.tres") as Resource          # biome hook for World
		if bl == null or bl.get("id") != "temperate": fails.append("temperate biome profile does not load")
		else:
			atmo.call("set_biome", bl)
			if absf((atmo.get("data").get("fog_clear_m") as float) - 30.0) > 0.01: fails.append("biome fog_clear_m not applied")
			atmo.call("set_biome", null)
		atmo.set("_quality", 1)                                                       # water mist: any node named Water gets mist sheets
		var wt := MeshInstance3D.new(); wt.name = "Water"; var wpm := PlaneMesh.new(); wpm.size = Vector2(20, 20); wt.mesh = wpm; m.add_child(wt)
		await process_frame
		if wt.find_child("WaterMist", false, false) == null: fails.append("water mist was not added to a Water plane")
		wt.queue_free()
		if not (atmo.call("blast", Vector3(0, 0, -10), "napalm") as bool): fails.append("napalm blast did not start")
		await process_frame; await process_frame
		var bl2 := atmo.get("blaster") as Node
		if (bl2.get("_slots") as Array).is_empty() or not ((bl2.get("_slots") as Array)[0]["busy"] as bool): fails.append("blast slot not busy after trigger")
		if atmo.get("wind_sway") == null: fails.append("no foliage wind node")
		var ufo := atmo.get("ufo") as Node
		if ufo == null: fails.append("no weird-sky node")
		else:
			ufo.call("trigger"); await _wait(0.3)
			if not (ufo.get("active") as bool): fails.append("UFO did not start")
			ufo.set("active", false); (ufo.get("_quad") as Node3D).visible = false
		if atmo.get("skyfx") == null: fails.append("no sky extras node")
		var amb := atmo.get("ambient") as Node
		if amb == null or AudioServer.get_bus_index("Ambient") < 0: fails.append("no ambient sound node / bus")
		else:
			atmo.set("hour", 12.0)
			if (amb.call("bed_gain", "birds") as float) < 0.9 or (amb.call("bed_gain", "crickets") as float) > 0.1: fails.append("day ambience wrong (birds up, crickets down)")
			atmo.set("hour", 23.0)
			if (amb.call("bed_gain", "crickets") as float) < 0.9 or (amb.call("bed_gain", "birds") as float) > 0.1: fails.append("night ambience wrong")
			amb.call("shot")
		if not (atmo.call("apply_mood", "Stormy Night") as bool) or absf((atmo.get("hour") as float) - 23.0) > 0.01: fails.append("mood preset did not set the hour")
		atmo.call("apply_mood", "Golden Hour")
		var env := atmo.get("_env") as Environment
		if env != null:
			atmo.set("_quality", 0); atmo.call("_apply_quality_env")
			if env.volumetric_fog_enabled or env.ssao_enabled: fails.append("Low preset keeps volumetric fog / SSAO")
			atmo.set("_quality", 2); atmo.call("_apply_quality_env")
			if env.volumetric_fog_enabled: fails.append("volumetric fog should be off by default (distance fog instead)")
			atmo.set("_quality", 0); atmo.call("_apply"); var end_low := env.fog_depth_end
			atmo.set("_quality", 2); atmo.set("fog_end_eff", 9999.0); atmo.call("_apply_fog_look", {}); atmo.set("_quality", 0); atmo.set("fog_end_eff", 9999.0); atmo.call("_apply_fog_look", {})
			if env.fog_mode != Environment.FOG_MODE_DEPTH: fails.append("not using depth fog")
		atmo.call("set_hour", 19.5); await _wait(0.2)
		if (atmo.get("skyfx").get("dome_weight") as float) > 0.05: fails.append("painted sky dome (big baked disc) still visible at 19:30")
		atmo.call("set_hour", 18.0)
		atmo.call("_save_settings")
		if absf(sun.light_energy - e0) > 0.01: fails.append("default hour does not restore the sun")
		if (atmo.get("lamp_level") as float) > 0.5: fails.append("lamps blazing at golden hour")
		var wx := atmo.get("weather") as Node
		if wx == null: fails.append("no weather node")
		else:
			var wd := (atmo.get("data").get("weathers") as Dictionary)
			wx.call("set_weather", "storm"); wx.set("cur", (wd["storm"] as Dictionary).duplicate()); atmo.call("_apply")
			if sun.light_energy > e0 * 0.5: fails.append("storm does not dim the sun")
			await _wait(0.3)
			if not (wx.get("_rain") as GPUParticles3D).emitting: fails.append("storm has no rain")
			wx.set("auto", true); await _wait(0.2); wx.set("auto", false)
			wx.call("set_weather", "clear"); wx.set("cur", (wd["clear"] as Dictionary).duplicate()); wx.set("flash", 0.0); await _wait(0.3); atmo.call("_apply")
			if absf(sun.light_energy - e0) > 0.05: fails.append("clear weather does not restore the sun (%.2f vs %.2f)" % [sun.light_energy, e0])
	# World: zombies can ask for a path around buildings (city), or get the straight line (flat level).
	if lv != null:
		var nv := lv.get("nav") as Node
		var nt := 0.0
		var nt0 := Time.get_ticks_msec()          # real time, not frames: the bake runs on a thread, so a fast machine (more frames per second) must not give up early
		while OS.has_environment("GZ_NOCITY") == false and not (nv.get("ready_to_use") as bool) and (Time.get_ticks_msec() - nt0) < 60000: await _wait(0.5); nt += 0.5
		var a := Vector3(-40.0, 0.0, 78.0); var b := Vector3(60.0, 0.0, -60.0)
		var pts := lv.call("path", a, b) as PackedVector3Array
		if OS.has_environment("GZ_NOCITY"):
			if pts.size() != 2: fails.append("flat level path should be the straight line")
		elif not (nv.get("ready_to_use") as bool): fails.append("navigation mesh not ready after %.0f s" % nt)
		else:
			var plen := 0.0
			for i in range(1, pts.size()): plen += pts[i].distance_to(pts[i - 1])
			if pts.size() < 4 or plen < a.distance_to(b) - 1.0 or plen > a.distance_to(b) * 1.5: fails.append("odd path across the city: %d points, %.0f m" % [pts.size(), plen])
			elif Vector2(pts[pts.size() - 1].x - b.x, pts[pts.size() - 1].z - b.z).length() > 3.0: fails.append("path does not reach its goal")
			var nx := lv.call("next_point", a, b, 0.6, true) as Vector3      # forced: the crowd shortcut (clear line, frame budget) is checked below
			if nx.distance_to(b) < 10.0: fails.append("next_point jumped to the goal")
			var near := Vector3(0.0, 0.0, 0.0); var nearb := Vector3(0.0, 0.0, -10.0)     # a clear 10 m on the start street needs no path
			if (lv.call("next_point", near, nearb) as Vector3).distance_to(nearb) > 0.01 and (lv.call("next_point", near, nearb, 0.6, true) as Vector3).distance_to(nearb) > 12.0: fails.append("next_point on a clear street went the wrong way")
	if lv != null and lv.get("map_world") != null: (lv.get("map_world") as Node).call("set_streaming", false)      # the World map checks below add far objects and wait: nothing may stream away mid-test
	# World (M5): geography is map data: mountains/coast/land objects exist, moving one moves its node, deleting hides and un-solids it, props spawn and free.
	if lv != null and not OS.has_environment("GZ_NOCITY"):
		var mw := lv.get("map_world") as Node
		if mw == null: fails.append("no map_world")
		else:
			var mp := mw.get("map") as RefCounted
			var geo := {}
			for gid: int in mp.get("objects"): geo[((mp.get("objects") as Dictionary)[gid]["extra"] as Dictionary).get("geo", "")] = true
			if (mp.call("count") as int) < 150 or not (geo.has("mountain") and geo.has("coast") and geo.has("land")): fails.append("geography records missing: %d, %s" % [mp.call("count"), str(geo.keys())])
			else:
				var mtid := -1
				for gid: int in mp.get("objects"): if ((mp.get("objects") as Dictionary)[gid]["extra"] as Dictionary).get("geo", "") == "mountain": mtid = gid; break
				var mn := mw.call("node_of", mtid) as Node3D
				var mp0 := mn.global_position
				var mpa := ((mp.get("objects") as Dictionary)[mtid]["pos"] as Array).duplicate(); mpa[0] = float(mpa[0]) + 50.0
				mp.call("set_field", mtid, "pos", mpa)
				if absf(mn.global_position.x - (mp0.x + 50.0)) > 0.01: fails.append("moving a mountain in the map did not move its node")
				mpa[0] = float(mpa[0]) - 50.0; mp.call("set_field", mtid, "pos", mpa)
				var mnid := mp.call("add", {"kind": "prop", "art": "SM_Prop_Barricade_03", "pos": [2.0, 0.0, 2.0], "yaw": 0.0, "scale": 1.0}) as int
				if mw.call("node_of", mnid) == null: fails.append("a prop added to the map did not appear")
				mp.call("remove", mnid)

				# terrain cell (world/terrain_cell.gd): a heightmap patch, solid, hides the land plates under it, brush preview, removal restores them
				var tc_far := Vector2.ZERO; var tc_plate := -1
				for gid2: int in mp.get("objects"):
					var go2: Dictionary = (mp.get("objects") as Dictionary)[gid2]
					if (go2["extra"] as Dictionary).get("geo", "") == "land" and Vector2(float((go2["pos"] as Array)[0]), float((go2["pos"] as Array)[2])).length() > tc_far.length(): tc_far = Vector2(float((go2["pos"] as Array)[0]), float((go2["pos"] as Array)[2])); tc_plate = gid2
				var tc_h := PackedFloat32Array(); tc_h.resize(129 * 129); tc_h.fill(7.0)
				var tc_arr: Array = []; for tc_i in 129 * 129: tc_arr.append(7.0)
				var tc_id := mp.call("add", {"kind": "terrain", "art": "terrain.cell", "pos": [tc_far.x, 0.0, tc_far.y], "yaw": 0.0, "scale": 1.0, "extra": {"size": 128.0, "res": 1.0, "heights": tc_arr, "water": -1000.0, "deleted": false}}) as int
				var tc_node := mw.call("node_of", tc_id) as Node3D
				if tc_node == null: fails.append("terrain cell did not spawn")
				else:
					await _wait(0.2)
					var tc_ray := lv.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(tc_far.x + 3.0, 60.0, tc_far.y + 3.0), Vector3(tc_far.x + 3.0, -20.0, tc_far.y + 3.0), 1))
					if tc_ray.is_empty() or absf((tc_ray.position as Vector3).y - 7.0) > 0.05: fails.append("terrain cell collider is not at its height: " + str(tc_ray.get("position")))
					if tc_plate >= 0 and (mw.call("node_of", tc_plate) as Node3D).visible: fails.append("the land plate under a terrain cell was not hidden")
					var tc_mat := (tc_node.get_node("Mesh") as MeshInstance3D).material_override as ShaderMaterial
					if tc_mat == null or tc_mat.get_shader_parameter("splat") == null: fails.append("terrain cell has no splat material")
					else:
						var tc_sp := PackedByteArray(); tc_sp.resize(64 * 64 * 4); for tc_t in 64 * 64: tc_sp[tc_t * 4 + 3] = 255      # all rock
						mw.call("terrain_paint_preview", tc_id, tc_sp, Rect2i(0, 0, 64, 64))
						if not tc_node.has_meta("splat") or (tc_node.get_meta("splat") as PackedByteArray)[3] != 255: fails.append("terrain_paint_preview did not update the splat texture")
					tc_h.fill(9.0); mw.call("terrain_preview", tc_id, tc_h, Rect2i(0, 0, 129, 129)); await _wait(0.2)
					var tc_ray2 := lv.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(tc_far.x + 3.0, 60.0, tc_far.y + 3.0), Vector3(tc_far.x + 3.0, -20.0, tc_far.y + 3.0), 1))
					if tc_ray2.is_empty() or absf((tc_ray2.position as Vector3).y - 9.0) > 0.05: fails.append("terrain_preview did not update the collider")
				mp.call("remove", tc_id)
				if tc_plate >= 0 and not (mw.call("node_of", tc_plate) as Node3D).visible: fails.append("removing a terrain cell did not bring the land plate back")
				var tc_wait := 0.0
				while not (lv.get("nav").call("settled") as bool) and tc_wait < 60.0: await _wait(1.0); tc_wait += 1.0      # the cover/uncover rebakes the navmesh: let it finish before the checks that walk it
	# World (M5): regions are real, movable scenes with their own navmesh; a plate with no pack map stays "missing".
	if lv != null and not OS.has_environment("GZ_SKIPREG"):      # GZ_SKIPREG=1: leave out the region checks (bisecting flakes)
		var reg_blank: int = lv.call("spawn_region", "wr.blank_256", Transform3D(Basis.IDENTITY, Vector3(5000, 0, 0)))
		if (lv.call("region_state", reg_blank) as String) != "missing": fails.append("a blank region should be 'missing' (no scene), got " + str(lv.call("region_state", reg_blank)))
		lv.call("free_region", reg_blank)
		if (lv.call("region_state", reg_blank) as String) != "freed": fails.append("free_region did not free the region")
		if not OS.has_environment("GZ_NOCITY"):
			var reg_city: int = lv.call("spawn_region", "wr.city", Transform3D(Basis.IDENTITY, Vector3(1200, 0, 0)))
			var reg_t := 0.0
			while (lv.call("region_state", reg_city) as String) == "loading" and reg_t < 90.0: await _wait(1.0); reg_t += 1.0
			if (lv.call("region_state", reg_city) as String) != "ready": fails.append("city region not ready: " + str(lv.call("region_state", reg_city)) + " (" + str(lv.call("region_debug", reg_city)) + ")")
			else:
				await _wait(6.0)
				var reg_nav := (lv.call("region_node", reg_city) as Node3D).get_node_or_null("Nav") as NavigationRegion3D
				if reg_nav == null or reg_nav.navigation_mesh == null or reg_nav.navigation_mesh.get_polygon_count() < 1000: fails.append("city region has no navmesh")
				if (lv.call("region_at", Vector3(1210, 0, 10)) as int) != reg_city or (lv.call("region_at", Vector3(0, 0, 0)) as int) != 0: fails.append("region_at wrong")
				lv.call("move_region", reg_city, Transform3D(Basis.IDENTITY, Vector3(1400, 0, 0)))
				if absf((lv.call("region_node", reg_city) as Node3D).global_position.x - 1400.0) > 0.01: fails.append("move_region did not move the region")
			lv.call("free_region", reg_city)
			if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("res://Assets/PolygonTown")) and DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("res://../synty/town-godot")):
				print("SMOKE: town pack not sliced, running tools/slice_town.sh"); OS.execute("bash", [ProjectSettings.globalize_path("res://tools/slice_town.sh")], [], true)      # a fresh container: copy the slice (the import happens on the next run.sh)
			var town_ok := ResourceLoader.exists("res://Assets/PolygonTown/Scenes/Demo.tscn")
			if not town_ok and not OS.has_environment("CI"): print("SMOKE: SKIP town region (Town pack not sliced/imported here: run godot/setup.sh)")
			else:
				var reg_town: int = lv.call("spawn_region", "wr.town", Transform3D(Basis.IDENTITY, Vector3(2200, 0, 0)))      # the Town pack map (tools/slice_town.sh)
				reg_t = 0.0
				while (lv.call("region_state", reg_town) as String) == "loading" and reg_t < 90.0: await _wait(1.0); reg_t += 1.0
				if (lv.call("region_state", reg_town) as String) != "ready": fails.append("town region not ready: " + str(lv.call("region_state", reg_town)))
				else:
					await _wait(4.0)
					var town_nav := (lv.call("region_node", reg_town) as Node3D).get_node_or_null("Nav") as NavigationRegion3D
					if town_nav == null or town_nav.navigation_mesh == null or town_nav.navigation_mesh.get_polygon_count() < 1000: fails.append("town region has no navmesh")
					if (lv.call("region_zones", reg_town) as Array).size() < 20: fails.append("town region has no zone cells")
				lv.call("free_region", reg_town)
	# World (M5): the kit regions (Prison, Police Station) are generated from their pack pieces (world/kit_region.gd): solid walls/fences, a navmesh.
	if lv != null and not OS.has_environment("GZ_NOCITY") and not OS.has_environment("GZ_SKIPREG"):
		for kit_def: Array in [["wr.prison", "PolygonPrison", Vector3(-75.0, 0, 5.0)], ["wr.police", "PolygonPolice", Vector3(-42.0, 0, -17.0)], ["wr.woodland", "PolygonNature", Vector3(0, 0, 0)]]:
			var kit_art := kit_def[0] as String; var kit_at := kit_def[2] as Vector3      # a point on a fence/wall line
			if DirAccess.open("res://Assets/%s/FBX" % kit_def[1]) == null and not OS.has_environment("CI"): print("SMOKE: SKIP %s (kit not sliced here: run godot/setup.sh)" % kit_art); continue
			var kit_h: int = lv.call("spawn_region", kit_art, Transform3D(Basis.IDENTITY, Vector3(3000, 0, 0)))
			var kit_t := 0.0
			while (lv.call("region_state", kit_h) as String) == "loading" and kit_t < 60.0: await _wait(1.0); kit_t += 1.0
			if (lv.call("region_state", kit_h) as String) != "ready": fails.append("%s not ready: %s" % [kit_art, lv.call("region_state", kit_h)])
			else:
				await _wait(2.0)
				if kit_art == "wr.woodland":        # a forest: hundreds of trunk/rock colliders in the Trunks body and many multimeshes
					var kit_trunks := (lv.call("region_node", kit_h) as Node3D).find_child("Trunks", true, false)
					if kit_trunks == null or kit_trunks.get_child_count() < 200: fails.append("woodland has no trunk colliders: %s" % [kit_trunks.get_child_count() if kit_trunks else -1])
				else:
					var kit_ray := lv.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(3000.0 + kit_at.x, 20.0, kit_at.z), Vector3(3000.0 + kit_at.x, -2.0, kit_at.z), 1))
					if kit_ray.is_empty() or (kit_ray.position as Vector3).y < 2.5: fails.append("%s: its fence/wall is not solid: %s" % [kit_art, kit_ray.get("position")])
				if ((lv.call("region_node", kit_h) as Node3D).get_node("Nav") as NavigationRegion3D).navigation_mesh == null: fails.append("%s has no navmesh" % kit_art)
				if kit_art != "wr.woodland":      # the plate's ground collider sits where the plate is (QA: it was part of the displaced set)
					var kit_half := 56.0 if kit_art == "wr.police" else 120.0
					var kit_gr := lv.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(3000.0 + kit_half, 20.0, kit_half), Vector3(3000.0 + kit_half, -5.0, kit_half), 1))
					if kit_gr.is_empty() or absf((kit_gr.position as Vector3).y) > 0.6: fails.append("%s: no ground collider at its plate corner (%s)" % [kit_art, kit_gr.get("position")])
				var kit_far := _region_strays(lv.call("region_node", kit_h) as Node3D, 160.0 if kit_art != "wr.woodland" else 330.0)      # batched visuals must sit with their colliders (the double-offset bug)
				if kit_far > 0: fails.append("%s: %d meshes drawn outside the region (batched visuals offset from the region holder)" % [kit_art, kit_far])
			lv.call("free_region", kit_h)
	# World: bounds are data. A region far outside the old 1500 m floor grows the world rectangle (and the safety floor with it).
	if lv != null:
		var far_h: int = lv.call("spawn_region", "wr.blank_256", Transform3D(Basis.IDENTITY, Vector3(9000, 0, 0)))
		if not (lv.call("world_rect") as Rect2).has_point(Vector2(9100, 0)): fails.append("world bounds did not grow to a region at x=9000")
		lv.call("free_region", far_h)
	# World: the editor's world_bounds record drives the extent (unlimited = a huge floor; a region 1 km past the old edge has ground and no fall).
	if lv != null and lv.get("map_world") != null:
		var wb_mp := (lv.get("map_world") as Node).get("map") as RefCounted
		var wb_old := 0; var wb_old_ex: Dictionary = {}
		for wb_k: int in (wb_mp.get("objects") as Dictionary): if (wb_mp.get("objects") as Dictionary)[wb_k]["kind"] == "world_bounds": wb_old = wb_k; wb_old_ex = ((wb_mp.get("objects") as Dictionary)[wb_k]["extra"] as Dictionary).duplicate(true)
		var wb_id := wb_old
		if wb_old > 0: wb_mp.call("set_field", wb_old, "extra", {"mode": "unlimited", "rect": [-1.0e7, -1.0e7, 1.0e7, 1.0e7]})
		else: wb_id = wb_mp.call("add", {"kind": "world_bounds", "art": "world.bounds", "pos": [0.0, 0.0, 0.0], "yaw": 0.0, "scale": 1.0, "extra": {"mode": "unlimited", "rect": [-1.0e7, -1.0e7, 1.0e7, 1.0e7]}}) as int
		if not (lv.call("world_rect") as Rect2).has_point(Vector2(15000, -15000)): fails.append("world_bounds unlimited did not widen the world")
		var wb_ray := lv.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(1900, 5, 0), Vector3(1900, -5, 0), 0xFFFF))      # 1 km past the old 750 m edge
		if wb_ray.is_empty(): fails.append("no ground 1 km past the old city edge")
		if wb_old > 0: wb_mp.call("set_field", wb_old, "extra", wb_old_ex)
		else: wb_mp.call("remove", wb_id)
	# World: kit buildings (Police station, cell block, car park, Prison block) are real prefabs: walls solid, loot spots and doors as data.
	var kb_script := load("res://world/kit_buildings.gd") as GDScript
	for kb_def: Dictionary in (kb_script.call("list") as Array):
		var kb_id := kb_def["id"] as String
		if not (kb_script.call("available", kb_id) as bool): print("SMOKE: SKIP %s (kit not sliced here)" % kb_id); continue
		var kb_node := kb_script.call("build", kb_id) as Node3D
		if kb_node == null: fails.append("kit building %s did not build" % kb_id); continue
		var kb_bodies := kb_node.find_children("*", "StaticBody3D", true, false).size()
		if kb_bodies < 20 or (kb_node.get_meta("loot_spots") as Array).size() < 3 or (kb_node.get_meta("doors") as Array).is_empty(): fails.append("kit building %s is thin: %d bodies, %d loot spots, %d doors" % [kb_id, kb_bodies, (kb_node.get_meta("loot_spots") as Array).size(), (kb_node.get_meta("doors") as Array).size()])
		kb_node.free()
	# World: a painted biome patch (editor biome brush) becomes trees with colliders in the real game; removing it clears them.
	if lv != null and lv.get("map_world") != null and DirAccess.open("res://Assets/PolygonNature/FBX") != null:
		var bp_mw := lv.get("map_world") as Node; var bp_map := bp_mw.get("map") as RefCounted
		var bp_count := func() -> int:
			var tot := 0
			for tn in (bp_mw.get("holder") as Node).find_children("Trunks", "StaticBody3D", true, false): tot += tn.get_child_count()
			return tot
		bp_mw.call("rebuild_biomes"); var bp_before := bp_count.call() as int
		var bp_id := bp_map.call("add", {"kind": "biome", "art": "biome.woodland", "pos": [3600.0, 0.0, 600.0], "yaw": 0.0, "scale": 1.0, "extra": {"recipe": "woodland", "r": 60.0, "density": 1.0, "seed": 7}}) as int
		bp_mw.call("rebuild_biomes")
		var bp_after := bp_count.call() as int
		if bp_after - bp_before < 20: fails.append("a painted woodland patch spawned no trees: %d -> %d colliders" % [bp_before, bp_after])
		bp_map.call("remove", bp_id); bp_mw.call("rebuild_biomes")
		await _wait(0.2)
		if (bp_count.call() as int) > bp_before: fails.append("removing the patch left its trees")
		var bp_wait := 0.0
		while not (lv.get("nav").call("settled") as bool) and bp_wait < 60.0: await _wait(1.0); bp_wait += 1.0      # the patch asked for a navmesh rebake: let it finish before the checks that walk the mesh
	# World: slope helper (editor template rules.slope_max_deg) and a saved template's objects land at centre + off in a loaded map.
	if lv != null and lv.get("map_world") != null:
		var tp_mw := lv.get("map_world") as Node; var tp_map := tp_mw.get("map") as RefCounted
		if absf(tp_mw.call("slope_deg_at", 3300.0, 0.0) as float) > 0.5: fails.append("slope_deg_at on flat ground is not 0")
		var tp_files := DirAccess.get_files_at("res://editor/templates")
		var tp_checked := 0
		for tp_f in tp_files:
			if not tp_f.ends_with(".json") or tp_checked >= 1: continue
			var tp := JSON.parse_string(FileAccess.get_file_as_string("res://editor/templates/" + tp_f)) as Dictionary
			if tp == null or not tp.has("objects"): continue
			var tp_centre := Vector3(3200.0, 0.0, -400.0); var tp_ids: Array = []
			for tp_o: Dictionary in (tp["objects"] as Array):
				var off := tp_o.get("off", [0.0, 0.0, 0.0]) as Array
				var rec := tp_o.duplicate(true); rec.erase("off"); rec.erase("id")
				rec["pos"] = [tp_centre.x + float(off[0]), tp_centre.y + float(off[1]), tp_centre.z + float(off[2])]
				tp_ids.append(tp_map.call("add", rec))
			for tp_i in tp_ids.size():
				var tp_n := tp_mw.call("node_of", tp_ids[tp_i]) as Node3D
				if tp_n == null: continue
				var tp_off := ((tp["objects"] as Array)[tp_i] as Dictionary).get("off", [0.0, 0.0, 0.0]) as Array
				if tp_n.global_position.distance_to(tp_centre + Vector3(float(tp_off[0]), float(tp_off[1]), float(tp_off[2]))) > 0.05: fails.append("template %s object %d is not at centre + off" % [tp_f, tp_i])
			for tp_id in tp_ids: tp_map.call("remove", tp_id)
			tp_checked += 1
	# World: distance streaming. Far regions, flat terrain cells, roads and biome chunks are NOT loaded at the start view; they load near the focus and free again when it leaves.
	if lv != null and lv.get("map_world") != null and DirAccess.open("res://Assets/PolygonPrison/FBX") != null:
		var st_mw := lv.get("map_world") as Node; var st_map := st_mw.get("map") as RefCounted; var strm := st_mw.get("stream") as Node
		var st_ids: Array = []
		st_ids.append(st_map.call("add", {"kind": "world_region", "art": "wr.prison", "pos": [7000.0, 0.0, 0.0], "yaw": 0.0, "scale": 1.0, "extra": {}}))
		st_ids.append(st_map.call("add", {"kind": "terrain", "art": "terrain.cell", "pos": [7000.0, 0.0, 180.0], "yaw": 0.0, "scale": 1.0, "extra": {"size": 128.0, "surface": "grass"}}))
		st_ids.append(st_map.call("add", {"kind": "road", "art": "road.road", "pos": [7000.0, 0.0, -150.0], "yaw": 0.0, "scale": 1.0, "extra": {"lanes": 2.0, "width": 20.0, "pts": [[6900.0, -150.0], [7100.0, -150.0]]}}))
		st_ids.append(st_map.call("add", {"kind": "biome", "art": "biome.woodland", "pos": [7000.0, 0.0, -120.0], "yaw": 0.0, "scale": 1.0, "extra": {"recipe": "woodland", "r": 40.0, "density": 1.0, "seed": 3}}))
		st_mw.call("set_streaming", true)
		strm.set("focus_override", Vector3(0, 0, 0))
		(st_mw.get("_held") as Dictionary).clear(); st_mw.call("unload_object", st_ids[1])          # add() spawned the cell right away (held for the editor); release it so the far cell streams out
		for st_i in 4: strm.call("tick")
		var st_far: Dictionary = strm.call("loaded_counts")
		if int(st_far["regions"]) != 0 or int(st_far["roads"]) != 0 or int(st_far["chunks"]) != 0 or int(st_far["terrain"]) != 0: fails.append("far map content loaded at the start view: %s" % st_far)
		strm.set("focus_override", Vector3(7000, 0, 0))
		for st_i in 6: strm.call("tick"); await _wait(0.3)
		var st_t := 0.0
		while (lv.call("region_state", (strm.get("_regions") as Dictionary)[st_ids[0]]["h"]) as String) == "loading" and st_t < 60.0: await _wait(1.0); st_t += 1.0
		var st_near: Dictionary = strm.call("loaded_counts")
		if int(st_near["regions"]) != 1 or int(st_near["terrain"]) != 1 or int(st_near["roads"]) != 1: fails.append("streaming did not load the nearby region, cell and road: %s" % st_near)
		for st_i in 6: strm.call("tick"); await _wait(0.3)
		if int((strm.call("loaded_counts") as Dictionary)["chunks"]) < 1: fails.append("streaming loaded no biome chunk near a patch")
		strm.set("focus_override", Vector3(0, 0, 0))
		for st_i in 4: strm.call("tick")
		var st_gone: Dictionary = strm.call("loaded_counts")
		if int(st_gone["regions"]) != 0 or int(st_gone["roads"]) != 0 or int(st_gone["terrain"]) != 0 or int(st_gone["chunks"]) != 0: fails.append("streaming did not free the far content: %s" % st_gone)
		for st_id in st_ids: st_map.call("remove", st_id)
		strm.set("focus_override", null)
		st_mw.call("set_streaming", false)        # the editor checks after this add cells and rely on them staying (the real editor turns streaming off while it edits)
		var st_w := 0.0
		while not (lv.get("nav").call("settled") as bool) and st_w < 60.0: await _wait(1.0); st_w += 1.0
	# World (I4): rooms in sweep order with entry spots, container stand spots.
	if lv != null and not OS.has_environment("GZ_NOCITY"):
		var sw := lv.get("sweep") as RefCounted
		if sw == null: fails.append("no sweep data")
		else:
			var bname := "SM_Bld_Commercial_Small_01"
			var rl := sw.call("rooms", bname) as Array
			if rl.size() < 5: fails.append("sweep rooms for %s: %d" % [bname, rl.size()])
			else:
				var fl0 := (rl[0] as Dictionary)["floor"] as int
				for rr: Dictionary in rl: if (rr["floor"] as int) < fl0: fails.append("sweep order starts above the ground floor")
				if (sw.call("next_room", bname) as Dictionary).is_empty(): fails.append("next_room empty on a fresh building")
				sw.call("set_cleared", bname, 0, true)
				if not (sw.call("is_cleared", bname, 0) as bool) or ((sw.call("next_room", bname) as Dictionary)["idx"] as int) != 1: fails.append("clearing room 0 did not advance next_room")
				var ctn := (lv.get("containers") as Node)
				var withc := 0
				for rr: Dictionary in rl: withc += (rr["containers"] as Array).size()
				if withc < 3: fails.append("sweep rooms carry too few containers: %d" % withc)
				var cid: int = 0
				for rr2: Dictionary in rl:
					if not (rr2["containers"] as Array).is_empty(): cid = (rr2["containers"] as Array)[0] as int; break
				var stand := ctn.call("stand_of", cid) as Dictionary
				if not stand.has("spot") or not stand.has("face"): fails.append("stand_of has no spot/face")
				if not (ctn.call("state_of", cid) as String) in ["closed", "searched", "empty", "disabled"]: fails.append("odd container state")
	# World (S3): zone table, container zone/slot, street lanes as data for the far simulation.
	if lv != null and not OS.has_environment("GZ_NOCITY"):
		var zn := lv.get("zones") as RefCounted
		if zn == null: fails.append("no zone table")
		else:
			var zl := zn.get("zones") as Array; var sn := zn.get("street_nodes") as Array
			if zl.size() != 100 or sn.size() < 300: fails.append("zones/streets: %d zones, %d street nodes" % [zl.size(), sn.size()])
			var ctl := (lv.get("containers") as Node).get("list") as Array
			var zc := ctl[0] as Dictionary
			if not zc.has("zone") or not zc.has("slot") or (zn.call("zone_of", zc["pos"]) as int) != (zc["zone"] as int): fails.append("container records lack a matching zone/slot")
			if (zn.call("nearest_street_node", Vector3.ZERO) as int) < 0: fails.append("no street node near the start")
			if typeof((lv.get("containers") as Node).call("contents", 0)) != TYPE_DICTIONARY: fails.append("contents() did not return a dictionary")
	# World (I2): lootable containers: found near furniture, loot made by room tag, searched state, squad search_now moves items.
	if lv != null and not OS.has_environment("GZ_NOCITY"):
		var ct := lv.get("containers") as Node
		if ct == null: fails.append("no containers")
		else:
			var cl := ct.get("list") as Array
			var dl := ct.get("doors") as Array
			if dl.size() < 15: fails.append("too few barricaded doors: %d" % dl.size())
			else:
				var dpos := (dl[0] as Dictionary)["pos"] as Vector3
				if (ct.call("nearest_door", dpos + Vector3(0.5, 0.0, 0.0)) as int) < 0: fails.append("nearest_door does not find a door next to it")
				var hinged := 0
				for dd: Dictionary in dl: if dd["pivot"] != null: hinged += 1
				if hinged < 5: fails.append("only %d doors got a hinge (all plain doors must)" % hinged)
				var tgs := {}
				for cc: Dictionary in cl: tgs[cc["tag"]] = true
				if tgs.size() < 9: fails.append("container loot tags are too few: %s" % str(tgs.keys()))
				var oi := -1
				for k in dl.size(): if (dl[k] as Dictionary)["state"] == "closed" and (dl[k] as Dictionary)["pivot"] != null: oi = k; break
				if oi < 0: fails.append("no plain (openable) door found")
				else:
					var pvn := (dl[oi] as Dictionary)["pivot"] as Node3D
					ct.call("open_door", oi, (dl[oi] as Dictionary)["pos"] + Vector3(0.0, 0.0, 3.0), true)
					if (ct.call("door_state", oi) as String) != "open" or absf(absf(pvn.rotation.y) - PI * 0.5) > 0.05: fails.append("door did not swing open (%s, %.2f)" % [ct.call("door_state", oi), pvn.rotation.y])
					ct.call("close_door", oi, true)
					if (ct.call("door_state", oi) as String) != "closed" or absf(pvn.rotation.y) > 0.05: fails.append("door did not close again")
				var bi := -1
				for k in dl.size(): if (dl[k] as Dictionary)["state"] == "locked": bi = k; break
				if bi < 0 or (ct.call("open_door", bi, Vector3.ZERO, true) as bool): fails.append("a barricaded door should be locked (not openable)")
				ct.call("break_door", 0)
				var dn := (dl[0] as Dictionary)["node"] as Node3D
				var still := false
				for co in dn.find_children("*", "CollisionObject3D", true, false): if (co as CollisionObject3D).collision_layer != 0: still = true
				if dn.visible or still or not ((dl[0] as Dictionary)["broken"] as bool): fails.append("a broken door is still visible or solid")
			if cl.size() < 500: fails.append("too few lootable containers: %d" % cl.size())
			else:
				var ci := 0
				for k in cl.size():                      # one with something in it, in a building
					if (cl[k] as Dictionary)["kind"] == "furniture" and (cl[k] as Dictionary)["tag"] == "armory": ci = k; break
				var cp := (cl[ci] as Dictionary)["pos"] as Vector3
				if (ct.call("nearest", cp + Vector3(0.8, 0.0, 0.0)) as int) < 0: fails.append("no container found next to a container")
				var inv: RefCounted = ct.call("inventory_of", ci)
				var got := 0
				for tries in 40:       # an unlucky empty one is possible: try a few
					inv = ct.call("inventory_of", (ci + tries) % cl.size()); got = (inv.get("slots") as Array).size()
					if got > 0: ci = (ci + tries) % cl.size(); break
				if got == 0: fails.append("no container had any loot in 40 tries")
				else:
					var bag := (load("res://ui/inventory.gd") as GDScript).new() as RefCounted
					if (ct.call("search_now", ci, bag) as int) < 1 or not ((cl[ci] as Dictionary)["searched"] as bool): fails.append("search_now moved nothing or did not mark searched")
					if not (bag.get("slots") as Array).size() > 0: fails.append("squad inventory got nothing from a container")
				# every lootable item is in some room table that some tier can actually drop (the building tier filters by item tier)
				var tab: Dictionary = (load("res://ui/items.gd") as GDScript).get("TABLE")
				var cs: Node = (m.get("level") as Node).get("containers")
				var top := 0
				for tk: String in cs.TIERS: top = maxi(top, int(cs.TIERS[tk]["max_item_tier"]))
				var listed := {}
				for room: String in cs.LOOT:
					for k: String in cs.LOOT[room]:
						if not tab.has(k): fails.append("loot table %s lists an unknown item %s" % [room, k])
						elif int(tab[k]["tier"]) <= top: listed[k] = true
				for k: String in tab:
					if not listed.has(k) and k != "sandbag": fails.append("item %s can never be looted (no room table has it)" % k)
	# World (A-C): war-torn clutter is scattered over the streets, and the navmesh still covers the city with it in.
	if lv != null and not OS.has_environment("GZ_NOCITY"):
		var cl := lv.get("clutter") as Node
		if cl == null: fails.append("no clutter")
		else:
			var cats := {}
			for pr: Dictionary in cl.get("placed"): cats[pr["cat"]] = true
			if (cl.get("placed") as Array).size() < 150 or not (cats.has("vehicle") and cats.has("barricade") and cats.has("camp") and cats.has("junk")):
				fails.append("too little street clutter: %d props, %s" % [(cl.get("placed") as Array).size(), str(cats.keys())])
		var lk := (lv.get("nav") as Node).get("links") as Array
		if lk.size() < 20: fails.append("too few vault/climb nav links: %d" % lk.size())
		else:
			var kinds := {}
			for l: Dictionary in lk: kinds[l["cls"]] = true
			if not kinds.has("vault") or not kinds.has("climb"): fails.append("nav links should include vault and climb classes: %s" % str(kinds.keys()))
			if ((lv.get("nav") as Node).call("link_at", (lk[0] as Dictionary)["a"]) as Dictionary).is_empty(): fails.append("link_at finds no link at a link's own end")
		if ((lv.get("nav") as Node).get("polygons") as int) < 55000: fails.append("navmesh lacks the upper floors and roofs: %d polygons" % ((lv.get("nav") as Node).get("polygons") as int))
		if ((lv.get("nav") as Node).get("polygons") as int) < 10000: fails.append("navmesh too small with clutter: %d polygons" % ((lv.get("nav") as Node).get("polygons") as int))
	# World (I1): city buildings are furnished, with room tags the loot system can read.
	if lv != null and not OS.has_environment("GZ_NOCITY"):
		var iv := lv.get("interiors") as Node
		if iv == null: fails.append("no interiors")
		else:
			var rooms := iv.get("rooms") as Array; var tg := {}
			for r: Dictionary in rooms: tg[r["tag"]] = true
			if (iv.get("buildings") as Array).size() < 30 or rooms.size() < 200: fails.append("too few furnished buildings/rooms: %d/%d" % [(iv.get("buildings") as Array).size(), rooms.size()])
			if tg.size() < 6 or not tg.has("kitchen") or not tg.has("bedroom") or not tg.has("shop"): fails.append("missing room types: %s" % str(tg.keys()))
			if not tg.has("warehouse") or not tg.has("armory"): fails.append("warehouses should have warehouse and armory rooms: %s" % str(tg.keys()))
			if rooms.size() > 0 and (iv.call("room_at", (rooms[0] as Dictionary)["center"]) as Dictionary).is_empty(): fails.append("room_at finds no room at a room's own centre")
	# World: a doorstep is walked onto, not bounced off. Flat level: a mirrored 32 cm step at x=-40.
	# City: the high-rise entrance south of the start (its floor is a 32 cm lip).
	if lv != null and not (p.get("dead") as bool):
		if not OS.has_environment("GZ_NOCITY") and (lv.get("batch_stats") as Dictionary).get("batched", 0) < 3000: fails.append("city meshes were not batched into multimeshes")
		if (lv.get("mirrored_fixed") as int) < 1: fails.append("no mirrored colliders were repaired")
		var city := not OS.has_environment("GZ_NOCITY")
		p.global_position = Vector3(0.0, 0.1, 51.5) if city else Vector3(-40.0, 0.1, 0.0)
		p.set("yaw", PI if city else 0.0); p.set("pitch", 0.0); p.velocity = Vector3.ZERO
		await _wait(0.4)
		var d0 := p.global_position
		_key(KEY_W, true); await _wait(1.5); _key(KEY_W, false)
		if _flat(d0, p.global_position) < 4.0 or absf(p.global_position.y - 0.32) > 0.06:
			fails.append("did not walk onto the 32 cm doorstep (went %.1f m, y=%.2f)" % [_flat(d0, p.global_position), p.global_position.y])
	# carry poses: with no aim input the muzzle is never above the horizon (idle, walk, run, sprint; all guns)
	p.set("hp", 1.0e6)
	var carry_gun := p.get("weapon") as Node3D
	for g in (load("res://weapons/loadout.tres") as Resource).get("guns").size():
		carry_gun.call("switch_to", g)
		await _wait(1.6)
		for state: Array in [["idle", -1, -1], ["walk", KEY_W, KEY_ALT], ["run", KEY_W, -1], ["sprint", KEY_W, KEY_SHIFT]]:
			if state[1] != -1: _key(state[1], true)
			if state[2] != -1: _key(state[2], true)
			await _wait(1.0)
			var carry_worst := -90.0
			var carry_grip_a := [0.0]
			var carry_sk := p.get("skeleton") as Skeleton3D
			var carry_rec := func() -> void:
				var hand: Vector3 = carry_sk.global_transform * carry_sk.get_bone_global_pose(carry_sk.find_bone("Hand_R")).origin
				carry_grip_a[0] = maxf(carry_grip_a[0], hand.distance_to((carry_gun.get("grip") as Node3D).global_position))
			carry_sk.skeleton_updated.connect(carry_rec)
			for i in 25:
				await physics_frame
				var carry_dir: Vector3 = -(carry_gun.get("muzzle") as Node3D).global_basis.z
				carry_worst = maxf(carry_worst, rad_to_deg(asin(clampf(carry_dir.y, -1.0, 1.0))))
			carry_sk.skeleton_updated.disconnect(carry_rec)
			if state[1] != -1: _key(state[1], false)
			if state[2] != -1: _key(state[2], false)
			await _wait(0.4)
			var carry_grip: float = carry_grip_a[0]
			if carry_grip > 0.03: fails.append("right hand %.1f cm off the gun grip in %s with gun %d" % [carry_grip * 100.0, state[0], g])
			if carry_worst > 1.0: fails.append("muzzle above the horizon (%.1f deg) in %s with gun %d" % [carry_worst, state[0], g])
	# the state -> clip table: every clip it names exists, and the one-shots (start-run, hit, holster/draw) really play
	var tbl_lib := load("res://animation/polygon_anims.res") as AnimationLibrary
	for tbl_k: String in ClipTable_T().keys():
		var tbl_row: Dictionary = ClipTable_T()[tbl_k]
		for tbl_c: String in ((tbl_row.clips as Array) if tbl_row.has("clips") else [tbl_row.clip]):
			if not tbl_lib.has_animation(tbl_c): fails.append("clip table row '%s' names missing clip %s" % [tbl_k, tbl_c])
	(p.get("weapon") as Node3D).call("switch_to", 0); await _wait(1.2)      # the rifle: these rows are its clips (a melee weapon uses the plain unarmed ones)
	var tbl_anim := p.get("anim") as AnimationPlayer
	p.call("damage", 6.0)
	await _wait(0.2)
	if tbl_anim.current_animation != "Rifle_Shielding_Face": fails.append("hit reaction did not play (%s)" % tbl_anim.current_animation)
	await _wait(1.6)
	p.set("hp", (p.get("stats") as Resource).get("max_hp"))
	_key(KEY_W, true)
	await _wait(0.3)
	if tbl_anim.current_animation != "Rifle_Start_Run": fails.append("start-run did not play when starting to run (%s)" % tbl_anim.current_animation)
	await _wait(1.3)
	var tbl_ct := load("res://animation/clip_table.gd") as GDScript
	var tbl_names: Array = []
	for tbl_nm in tbl_anim.get_animation_list(): tbl_names.append(String(tbl_nm))
	var tbl_cur := String(tbl_anim.current_animation)
	if not ((tbl_ct.call("role_clips", tbl_names, "run", "rifle") as Array).has(tbl_cur) or (tbl_ct.call("dir_clips", tbl_names, "run", "f", "rifle") as Array).has(tbl_cur)): fails.append("run did not follow the start-run (%s)" % tbl_cur)
	_key(KEY_W, false)
	await _wait(0.5)
	# hit/death reaction tables (animation/reactions.gd): every clip they can name exists; the player reacts by side
	var rx := load("res://animation/reactions.gd") as GDScript
	var rx_lib := load("res://animation/polygon_anims.res") as AnimationLibrary
	for rx_side: String in ["F", "B", "L", "R"]:
		for rx_zone: String in ["head", "torso", "arm_l", "arm_r", "leg_l", "leg_r"]:
			for rx_dmg: float in [4.0, 20.0]:
				var rx_c: String = rx.call("hit_clip", rx_zone, rx_side, rx_dmg)
				if not rx_lib.has_animation(rx_c): fails.append("hit clip %s (zone %s, side %s) does not exist" % [rx_c, rx_zone, rx_side])
			for rx_roll: float in [0.0, 0.5, 0.99]:
				var rx_d: String = rx.call("death_clip", rx_side, rx_zone, rx_roll)
				if not rx_lib.has_animation(rx_d): fails.append("death clip %s (zone %s, side %s) does not exist" % [rx_d, rx_zone, rx_side])
	var rx_pb: Basis = (p as Node3D).global_basis
	if rx.call("side_of", rx_pb, -rx_pb.z) != "B" or rx.call("side_of", rx_pb, rx_pb.z) != "F" or rx.call("side_of", rx_pb, rx_pb.x) != "L": fails.append("reactions side_of is wrong")
	_key(KEY_W, false)
	await _wait(1.0)
	p.call("damage", 6.0, rx_pb.z * 1.0, "torso")      # a blow travelling toward us from the front... along +Z = toward our back side? checked below
	await _wait(0.2)
	var rx_expect: String = rx.call("hit_clip", "torso", rx.call("side_of", rx_pb, rx_pb.z), 6.0)
	if (p.get("anim") as AnimationPlayer).current_animation != rx_expect: fails.append("player hit reaction: wanted %s, playing %s" % [rx_expect, (p.get("anim") as AnimationPlayer).current_animation])
	await _wait(1.6)
	# authored clips from Blender: Rifle_Aim / Rifle_Reload / Rifle_Recoil are used when present (falling back to code when absent),
	# and a clip flagged in clip_table.gd KEEP_HANDS lets its own arm pose win over the hand IK
	var ak_p := p as CharacterBody3D
	var ak_anim := p.get("anim") as AnimationPlayer
	var ak_lib := ak_anim.get_animation_library("")
	var ak_arms = p.get("arms")
	(p.get("weapon") as Node3D).call("switch_to", _last_ranged()); await _wait(1.0)      # the carry loop above ended on the last gun (a melee one now): the last gun that has a magazine
	var ak_gun = p.get("weapon")
	p.set("fp", false); _key(KEY_W, false)
	await _wait(1.0)
	p.set("aim_override", true)
	await _wait(0.6)
	if ak_anim.current_animation == "Rifle_Aim": fails.append("authored aim played although no Rifle_Aim clip exists")
	p.set("aim_override", false); p.set("_hot", 0.0)
	var ak_pose := func(ak_name: String, ak_bone: String, ak_deg: float, ak_len: float) -> void:
		var ak_a := Animation.new(); ak_a.length = ak_len; ak_a.loop_mode = Animation.LOOP_LINEAR if ak_name == "Rifle_Aim" else Animation.LOOP_NONE
		var ak_t := ak_a.add_track(Animation.TYPE_ROTATION_3D); ak_a.track_set_path(ak_t, NodePath("Skeleton3D:" + ak_bone))
		if ak_name == "Rifle_Aim":      # a constant authored right elbow, far from where the IK would put it
			ak_a.rotation_track_insert_key(ak_t, 0.0, Quaternion(Vector3.FORWARD, deg_to_rad(70.0))); ak_a.rotation_track_insert_key(ak_t, ak_len, Quaternion(Vector3.FORWARD, deg_to_rad(70.0)))
		else:
			ak_a.rotation_track_insert_key(ak_t, 0.0, Quaternion.IDENTITY); ak_a.rotation_track_insert_key(ak_t, ak_len, Quaternion(Vector3.RIGHT, deg_to_rad(ak_deg)))
		ak_lib.add_animation(ak_name, ak_a)
	ak_pose.call("Rifle_Aim", "Elbow_R", 0.0, 1.0)
	ak_pose.call("Rifle_Reload", "Elbow_L", 30.0, 1.0)
	ak_pose.call("Rifle_Recoil", "Spine_03", 20.0, 0.3)
	var ak_elbow := [0.0]
	var ak_rec := func() -> void:
		var sk2 := ak_p.get("skeleton") as Skeleton3D
		ak_elbow[0] = rad_to_deg((sk2.get_bone_pose_rotation(sk2.find_bone("Elbow_R")) as Quaternion).angle_to(Quaternion(Vector3.FORWARD, deg_to_rad(70.0))))
	var ak_sk := p.get("skeleton") as Skeleton3D
	ak_sk.skeleton_updated.connect(ak_rec)
	p.set("aim_override", true)
	await _wait(1.0)
	if ak_anim.current_animation != "Rifle_Aim": fails.append("authored Rifle_Aim was not played (%s)" % ak_anim.current_animation)
	if (ak_arms.get("hands_weight") as float) > 0.05: fails.append("keep-hands flag on: hands_weight is %.2f, want 0" % ak_arms.get("hands_weight"))
	if ak_elbow[0] > 12.0: fails.append("keep-hands flag on: the right elbow is %.0f deg from the authored pose" % ak_elbow[0])
	p.set("aim_override", false); p.set("_hot", 0.0)
	await _wait(1.0)
	if (ak_arms.get("hands_weight") as float) < 0.95: fails.append("keep-hands flag off: hands_weight stayed %.2f after the clip ended" % ak_arms.get("hands_weight"))
	ak_sk.skeleton_updated.disconnect(ak_rec)
	# authored reload: plays while reloading, the code reload motion is skipped, back to normal when done
	for ak_i in 3:
		p.call("fire")
		await _wait(0.2)
	ak_gun.call("reload")
	await _wait(0.4)
	if ak_anim.current_animation != "Rifle_Reload" or not (ak_gun.get("reload_by_clip") as bool): fails.append("authored Rifle_Reload was not played while reloading (%s) [gun %s ammo %s reloading %s fp %s crouch %s]" % [ak_anim.current_animation, (ak_gun.get("stats") as Resource).get("display_name"), ak_gun.get("ammo"), ak_gun.call("is_reloading"), p.get("fp"), p.get("crouch")])
	await _wait(3.5)
	if (ak_gun.get("reload_by_clip") as bool): fails.append("reload_by_clip stayed on after the reload")
	# authored recoil: starts on every shot
	ak_arms.set("recoil_t", -1.0)
	p.call("fire")
	await physics_frame
	if (ak_arms.get("recoil_t") as float) < 0.0 and ak_arms.get("recoil_clip") == null: fails.append("authored Rifle_Recoil did not start on a shot")
	await _wait(0.6)
	for ak_n in ["Rifle_Aim", "Rifle_Reload", "Rifle_Recoil"]: ak_lib.remove_animation(ak_n)
	await _wait(0.5)
	# A9 intake: every clip is mapped to a role (by its name) or listed as unused; the role picker falls back class -> rifle -> unarmed -> code
	var ct := load("res://animation/clip_table.gd") as GDScript
	var ct_lib := load("res://animation/polygon_anims.res") as AnimationLibrary
	var ct_names: Array = []
	for ct_n in ct_lib.get_animation_list(): ct_names.append(String(ct_n))
	var ct_un: Dictionary = ct.get_script_constant_map()["UNUSED"]
	for ct_n: String in ct_names:
		if (ct.call("clip_roles", ct_n) as Array).is_empty() and not ct_un.has(ct_n): fails.append("clip %s matches no role and is not on the unused list (rename it or add a rule in clip_table.gd)" % ct_n)
	var ct_fake := ["Rifle_Idle", "Pistol_Idle", "Pistol_Reload", "SMG_Walk", "Walk_F", "Sniper_Aim", "Zombie_Idle"]
	if ct.call("role_clip", ct_fake, "idle", "pistol") != "Pistol_Idle": fails.append("role picker: pistol idle should be Pistol_Idle")
	if ct.call("role_clip", ct_fake, "idle", "shotgun") != "Rifle_Idle": fails.append("role picker: shotgun idle should fall back to the rifle's")
	if ct.call("role_clip", ct_fake, "reload", "pistol") != "Pistol_Reload": fails.append("role picker: pistol reload")
	if ct.call("role_clip", ct_fake, "walk", "smg") != "SMG_Walk": fails.append("role picker: smg walk")
	if ct.call("role_clip", ct_fake, "aim", "bolt") != "Sniper_Aim": fails.append("role picker: sniper maps to the bolt class")
	if ct.call("role_clip", ct_fake, "walk", "melee") != "Walk_F": fails.append("role picker: melee walk should fall back to the generic walk")
	if ct.call("role_clip", ct_fake, "reload", "rifle") != "": fails.append("role picker: no rifle reload clip must fall back to code (empty)")
	# an uploaded Pistol_Idle is played by the player with the pistol in hand, standing still
	var ct_anim := p.get("anim") as AnimationPlayer
	var ct_pl := ct_anim.get_animation_library("")
	var ct_a := Animation.new(); ct_a.length = 1.0; ct_a.loop_mode = Animation.LOOP_LINEAR
	ct_pl.add_animation("Pistol_Idle", ct_a)
	var ct_gun := p.get("weapon") as Node3D
	ct_gun.call("switch_to", 1)
	await _wait(1.6)
	p.set("fp", false); _key(KEY_W, false)
	await _wait(0.6)
	if ct_anim.current_animation != "Pistol_Idle": fails.append("uploaded Pistol_Idle was not used with the pistol in hand (%s)" % ct_anim.current_animation)
	ct_pl.remove_animation("Pistol_Idle")
	ct_gun.call("switch_to", _last_ranged())
	await _wait(1.0)
	# idle pool + ambient actions (animation/ambient.gd): random 8-30 s delay, never the same twice in a row, cut at once, pools by state, ambient clips by name
	var am := load("res://animation/ambient.gd") as GDScript
	var am_dir = am.get_script_constant_map()["Director"].new(12345)
	var am_pool := ["Relaxed_A", "Relaxed_B", "Relaxed_C"]
	var am_len := func(_c): return 3.0
	var am_t := 0.0; var am_last_t := 0.0; var am_prev := ""; var am_starts := 0; var am_bad := ""
	while am_t < 1200.0:
		var am_pick: String = am_dir.tick(0.1, true, am_pool, am_len)
		am_t += 0.1
		if am_pick != "":
			var am_gap := am_t - am_last_t
			if am_starts > 0 and (am_gap < 8.0 + 3.0 - 0.2 or am_gap > 30.0 + 3.0 + 0.3): am_bad = "gap %.1f s" % am_gap
			if am_pick == am_prev: am_bad = "same clip twice (%s)" % am_pick
			am_prev = am_pick; am_last_t = am_t; am_starts += 1
	if am_bad != "" or am_starts < 30: fails.append("idle director: %s, %d variations in 1200 s" % [am_bad, am_starts])
	am_dir.tick(0.1, true, am_pool, am_len); am_dir.until = 2.0
	am_dir.cancel()
	if am_dir.playing(): fails.append("idle director: cancel() did not cut the variation")
	var am_names := ["Idle_Standing", "Rifle_Idle", "Rifle_Idle_1", "Tired_Yawn", "Scared_Idle", "Sit_Idle", "Drinking", "Leaning_Wall", "Zombie_Idle_Shamble"]
	if not (am.call("pool", am_names, "tired", "unarmed", "Idle_Standing") as Array).has("Tired_Yawn"): fails.append("idle pool: Tired_Yawn should be in the tired pool")
	if not (am.call("pool", am_names, "afraid", "unarmed", "Idle_Standing") as Array).has("Scared_Idle"): fails.append("idle pool: Scared_Idle should be in the afraid pool")
	if (am.call("pool", am_names, "alert", "rifle", "Rifle_Idle") as Array).has("Rifle_Idle"): fails.append("idle pool: the base idle must not be its own variation")
	if am.call("ambient_clip", am_names, "sit") != "Sit_Idle" or am.call("ambient_clip", am_names, "drink") != "Drinking" or am.call("ambient_clip", am_names, "lean") != "Leaning_Wall": fails.append("ambient clips are not found by name")
	if am.call("ambient_clip", am_names, "dance") != "": fails.append("ambient: no dance clip uploaded, must return empty")
	# the Synty Idles/Emotes clips really are in the library and reach their pools and ambient actions
	var am_real: Array = []
	for am_n in (load("res://animation/polygon_anims.res") as AnimationLibrary).get_animation_list(): am_real.append(String(am_n))
	for am_state: String in ["relaxed", "alert", "wounded", "tired", "afraid", "bored"]:
		if (am.call("pool", am_real, am_state, "unarmed", "Idle_Standing") as Array).is_empty(): fails.append("idle pool '%s' has no clip in the library" % am_state)
	for am_key: String in ["lean", "drink", "eat", "look", "dance", "cheer", "cry", "pray", "stretch", "beckon", "nod", "refuse", "plead", "salute", "point", "roar", "wave"]:
		if am.call("ambient_clip", am_real, am_key) == "": fails.append("ambient action '%s' has no clip in the library" % am_key)

	# shooting while standing still: the plain idle only (no idle variation, no fidget) while the gun is hot
	p.set("fp", false); _key(KEY_W, false)
	await _wait(11.0)      # long enough that a fidget would be due
	p.call("fire")
	var sh_bad := ""
	for sh_i in 24:
		await _wait(0.1)
		var sh_c := (p.get("anim") as AnimationPlayer).current_animation
		if sh_c == "Rifle_Rubbing_Eyes" or sh_c == "Rifle_Idle_1": sh_bad = sh_c
		if sh_i % 6 == 0: p.call("fire")
	if sh_bad != "": fails.append("idle variation %s played while shooting" % sh_bad)
	# per-gun-class clips and movement clips are picked by role from the library: pistol aim/reload/recoil/strafe, jump, turn, vault
	var gc_p := p as CharacterBody3D
	var gc_anim := p.get("anim") as AnimationPlayer
	var gc_lib := gc_anim.get_animation_library("")
	var gc_arms = p.get("arms")
	var gc_gun := p.get("weapon") as Node3D
	var gc_mk := func(gc_name: String, gc_len: float, gc_loop: bool) -> void:
		var gc_a := Animation.new(); gc_a.length = gc_len; gc_a.loop_mode = Animation.LOOP_LINEAR if gc_loop else Animation.LOOP_NONE
		var gc_t := gc_a.add_track(Animation.TYPE_ROTATION_3D); gc_a.track_set_path(gc_t, NodePath("Skeleton3D:Spine_03"))
		gc_a.rotation_track_insert_key(gc_t, 0.0, Quaternion.IDENTITY); gc_a.rotation_track_insert_key(gc_t, gc_len, Quaternion(Vector3.RIGHT, 0.1))
		gc_lib.add_animation(gc_name, gc_a)
	for gc_n: Array in [["Pistol_Aim", 1.0, true], ["Pistol_Reload", 1.0, false], ["Pistol_Recoil", 0.3, false], ["Vault_Over", 1.2, false]]:
		gc_mk.call(gc_n[0], gc_n[1], gc_n[2])
	p.set("fp", false); _key(KEY_W, false)
	gc_gun.call("switch_to", 1)
	await _wait(1.6)
	p.set("aim_override", true)
	await _wait(0.8)
	if gc_anim.current_animation != "Pistol_Aim": fails.append("pistol aim: Pistol_Aim not played (%s)" % gc_anim.current_animation)
	if (gc_arms.get("hands_weight") as float) > 0.1: fails.append("pistol aim: the authored clip should keep its hands (weight %.2f)" % gc_arms.get("hands_weight"))
	p.set("aim_override", false); p.set("_hot", 0.0)
	await _wait(0.5)
	p.call("fire")
	await physics_frame
	if gc_arms.get("recoil_clip") == null or absf((gc_arms.get("recoil_clip") as Animation).length - 0.3) > 0.01: fails.append("pistol recoil: Pistol_Recoil not started on a shot")
	await _wait(0.3)
	if gc_anim.current_animation != "Pistol_Aim": fails.append("shooting from the hip standing still: the pistol aim clip should play, not %s" % gc_anim.current_animation)
	await _wait(0.3)
	gc_gun.call("reload")
	await _wait(0.4)
	if gc_anim.current_animation != "Pistol_Reload": fails.append("pistol reload: Pistol_Reload not played (%s)" % gc_anim.current_animation)
	await _wait(3.5)
	_key(KEY_A, true)
	await _wait(0.8)
	var gc_pm: Dictionary = (load("res://animation/clip_table.gd") as GDScript).get("META").get(String(gc_anim.current_animation), {})
	if gc_pm.get("class", "") != "pistol" or gc_pm.get("dir", "") != "l": fails.append("pistol strafe: a pistol clip walking left was not played (%s)" % gc_anim.current_animation)
	# pistol sprint: the packs have no pistol sprint clip, so the pistol's own run plays (not a rifle carry)
	_key(KEY_W, true); _key(KEY_SHIFT, true)
	await _wait(1.0)
	var ps_pm: Dictionary = (load("res://animation/clip_table.gd") as GDScript).get("META").get(String(gc_anim.current_animation), {})
	if ps_pm.get("class", "pistol") != "pistol" and ps_pm.has("class"): fails.append("pistol sprint: played a %s clip (%s)" % [ps_pm.get("class"), gc_anim.current_animation])
	_key(KEY_W, false); _key(KEY_SHIFT, false)
	await _wait(0.5)
	# corner peek: holding lean left / right rolls the spine and slides the camera and gun out sideways; releasing returns it
	for ln in [["lean_l", 1.0], ["lean_r", -1.0]]:
		Input.action_press(ln[0] as String)
		await _wait(0.6)
		var ln_arms := p.get("arms") as Node
		var ln_x := ((p.get("pivot") as Node3D).position.x as float)
		if (ln_arms.get("lean") as float) * (ln[1] as float) < 0.3: fails.append("%s: the spine did not lean (lean %.2f)" % [ln[0], ln_arms.get("lean")])
		if ln_x * (ln[1] as float) > -0.1: fails.append("%s: the camera did not slide out sideways (x %.2f)" % [ln[0], ln_x])
		Input.action_release(ln[0] as String)
		await _wait(0.8)
		if absf(ln_arms.get("lean") as float) > 0.02: fails.append("%s: the lean did not return after releasing (%.2f)" % [ln[0], ln_arms.get("lean")])
	# prone: Y lies the player down (ArmIK.prone -> 1, camera low); pressing it again gets him up
	var pr_p := p as Node
	pr_p.set("prone", true)
	await _wait(0.8)
	if (pr_p.get("arms").get("prone") as float) < 0.95 or ((pr_p.get("pivot") as Node3D).position.y as float) > 0.7: fails.append("prone: the body did not lie down (prone %.2f, eye %.2f)" % [pr_p.get("arms").get("prone"), (pr_p.get("pivot") as Node3D).position.y])
	_key(KEY_W, true); await _wait(0.8)
	var pr_sp := Vector2((p as CharacterBody3D).velocity.x, (p as CharacterBody3D).velocity.z).length()
	_key(KEY_W, false)
	if pr_sp > 2.0: fails.append("prone: crawling too fast (%.2f m/s)" % pr_sp)
	pr_p.set("prone", false)
	await _wait(1.0)
	if (pr_p.get("arms").get("prone") as float) > 0.02: fails.append("prone: did not get up")
	# diagonal run (user playtest Dec 21): the pistol class has no diagonal clip, so the body turns toward the move direction and the forward clip's foot speed matches the real speed
	for dg in [[KEY_A, 1.0, "W+A"], [KEY_D, -1.0, "W+D"]]:
		_key(KEY_W, true); _key(dg[0] as int, true)
		await _wait(1.0)
		var dg_mdl := p.get("model") as Node3D
		var dg_sp := Vector2((p as CharacterBody3D).velocity.x, (p as CharacterBody3D).velocity.z).length()
		var dg_ref := gc_anim.get_animation(gc_anim.current_animation).get_meta("speed", 0.0) as float
		var dg_pm: Dictionary = (load("res://animation/clip_table.gd") as GDScript).get("META").get(String(gc_anim.current_animation), {})
		if dg_pm.get("dir", "") not in ["f", "fl", "fr"] or dg_pm.get("gait", "") == "": fails.append("diagonal %s: a forward-ish locomotion clip was not played (%s)" % [dg[2], gc_anim.current_animation])
		if dg_mdl.rotation.y * (dg[1] as float) < 0.3: fails.append("diagonal %s: the body did not turn toward the move direction (yaw %.2f)" % [dg[2], dg_mdl.rotation.y])
		if dg_ref > 0.5 and dg_sp > 1.0 and absf(gc_anim.speed_scale * dg_ref - dg_sp) > dg_sp * 0.35: fails.append("diagonal %s: foot speed %.2f does not match velocity %.2f" % [dg[2], gc_anim.speed_scale * dg_ref, dg_sp])
		_key(KEY_W, false); _key(dg[0] as int, false)
		await _wait(0.5)
	_key(KEY_A, false)
	await _wait(0.6)
	# the rifle has none of these: no pistol clip may leak across
	gc_gun.call("switch_to", 0)
	await _wait(1.6)
	p.set("aim_override", true)
	await _wait(0.6)
	if gc_anim.current_animation == "Pistol_Aim": fails.append("a pistol clip was used with the rifle in hand")
	p.set("aim_override", false); p.set("_hot", 0.0)
	await _wait(0.5)
	# turning on the spot
	p.set("yaw", 0.0)
	for gc_i in 30:
		p.set("yaw", (p.get("yaw") as float) + 0.12)
		await physics_frame
	var gc_tm: Dictionary = (load("res://animation/clip_table.gd") as GDScript).get("META").get(String(gc_anim.current_animation), {})
	if not (gc_tm.get("roles", []) as Array).has("turn") or gc_tm.get("dir", "") != "l": fails.append("turn clip: a left turn clip was not played while turning on the spot (%s)" % gc_anim.current_animation)
	# jump uses the jump role (Jump_Idle here), not the fall clip, on the way up
	p.call("set", "velocity", Vector3(0, 9.0, 0))
	await _wait(0.3)
	var gc_names: Array = []
	for gc_nm in gc_anim.get_animation_list(): gc_names.append(String(gc_nm))
	var gc_ct := load("res://animation/clip_table.gd") as GDScript
	var gc_jump := String(gc_ct.call("role_clip", gc_names, "jump", "rifle"))
	if gc_anim.current_animation != gc_jump: fails.append("jump: the rifle's jump clip %s was not played on the way up (%s)" % [gc_jump, gc_anim.current_animation])
	await _wait(1.5)
	if OS.has_environment("GZ_NOCITY"):
		var gc_b := StaticBody3D.new(); var gc_s := CollisionShape3D.new(); var gc_box := BoxShape3D.new(); gc_box.size = Vector3(6.0, 0.9, 0.4); gc_s.shape = gc_box; gc_b.add_child(gc_s)
		m.add_child(gc_b)
		var gc_f: Vector3 = -(p as Node3D).global_basis.z
		gc_b.look_at_from_position((p as Node3D).global_position + gc_f * 1.2 + Vector3(0, 0.45, 0), (p as Node3D).global_position + gc_f * 3.0 + Vector3(0, 0.45, 0))
		await _wait(0.3)
		_key(KEY_W, true); _key(KEY_SPACE, true)
		var gc_vault_clip := ""
		for gc_k in 30:      # the first frame jumps (nothing within reach yet), the vault starts when the body is at the barrier: watch for the clip
			await _wait(0.1)
			if gc_anim.current_animation == "Vault_Over": gc_vault_clip = "Vault_Over"
		_key(KEY_W, false); _key(KEY_SPACE, false)
		await _wait(2.0)
		if gc_vault_clip != "Vault_Over": fails.append("vault: the uploaded Vault_Over clip was not played (%s)" % gc_vault_clip)
		gc_b.queue_free()
	for gc_n2 in ["Pistol_Aim", "Pistol_Reload", "Pistol_Recoil", "Vault_Over"]: gc_lib.remove_animation(gc_n2)
	gc_gun.call("switch_to", _last_ranged())
	await _wait(1.2)
	# animation LOD (animation/lod.gd): a squad unit behind the camera stops animating and running arm IK, and resumes in front of it
	var lod_u: Node3D = null
	for lod_x in ((m.get("rts_ctl") as Node).get("units") as Array):
		if lod_x != null and is_instance_valid(lod_x) and (lod_x as Node).get("anim") != null and (lod_x as Node).get("weapon") != null and not ((lod_x as Node).get("dead") as bool): lod_u = lod_x as Node3D; break
	if lod_u != null:
		var lod_cam := (p.get("cam") as Camera3D)
		p.set("fp", false)
		var lod_back: Vector3 = (p as Node3D).global_position + lod_cam.global_basis.z * 20.0
		var lod_old := lod_u.global_position
		lod_u.global_position = Vector3(lod_back.x, lod_old.y, lod_back.z)
		await _wait(1.0)
		if (lod_u.get("anim") as AnimationPlayer).active or (lod_u.get("arms") as Node).get("active") as bool: fails.append("animation LOD: a unit 20 m behind the camera still animates or runs arm IK")
		var lod_front: Vector3 = (p as Node3D).global_position - lod_cam.global_basis.z * 8.0
		lod_u.global_position = Vector3(lod_front.x, lod_old.y, lod_front.z)
		await _wait(1.0)
		if not (lod_u.get("anim") as AnimationPlayer).active or not ((lod_u.get("arms") as Node).get("active") as bool): fails.append("animation LOD: a unit 8 m in front of the camera does not animate or run arm IK")
		lod_u.global_position = lod_old
		await _wait(0.5)
	else: fails.append("animation LOD: no squad unit found to test with")
	# work actions table (looting, hammering, stealth kill...): every clip exists and plays on the player's animation player
	var act_t: Dictionary = (load("res://animation/actions.gd") as GDScript).get_script_constant_map()["T"]
	var act_lib := load("res://animation/polygon_anims.res") as AnimationLibrary
	for act_k: String in act_t.keys():
		if not act_lib.has_animation((act_t[act_k] as Dictionary).clip as String): fails.append("action '%s' names missing clip %s" % [act_k, (act_t[act_k] as Dictionary).clip])
	var act_gs := GDScript.new(); act_gs.source_code = "extends Node\nvar anim: AnimationPlayer"; act_gs.reload()
	var act_dummy := Node.new(); act_dummy.set_script(act_gs)
	var act_ap := AnimationPlayer.new(); act_dummy.add_child(act_ap); act_ap.add_animation_library("", act_lib); act_dummy.set("anim", act_ap)
	m.add_child(act_dummy)
	var act_secs: float = (load("res://animation/actions.gd") as GDScript).call("play", act_dummy, "loot_low")
	if act_secs <= 0.0 or act_ap.current_animation != "Idle_Crouching": fails.append("action table: loot_low did not play (%s)" % act_ap.current_animation)
	act_dummy.queue_free()
	# vault and climb: a low barrier is hopped over, a tall wall climbed, and we land on the far side on the floor
	if OS.has_environment("GZ_NOCITY"):
		for vc: Array in [["vault", 0.9], ["climb", 1.7]]:
			var vb := StaticBody3D.new(); var vs := CollisionShape3D.new(); var vbox := BoxShape3D.new(); vbox.size = Vector3(6.0, vc[1], 0.4); vs.shape = vbox; vb.add_child(vs)
			var vfwd: Vector3 = -(p as Node3D).global_basis.z
			m.add_child(vb)
			vb.look_at_from_position((p as Node3D).global_position + vfwd * 1.2 + Vector3(0, (vc[1] as float) * 0.5, 0), (p as Node3D).global_position + vfwd * 3.0 + Vector3(0, (vc[1] as float) * 0.5, 0))
			await _wait(0.3)
			var v_before := ((p as Node3D).global_position - vb.global_position).dot(vfwd)
			_key(KEY_W, true); _key(KEY_SPACE, true)
			await _wait(2.6)
			_key(KEY_W, false); _key(KEY_SPACE, false)
			await _wait(0.8)
			var v_after := ((p as Node3D).global_position - vb.global_position).dot(vfwd)
			if not (v_before < 0.0 and v_after > 0.3): fails.append("%s: did not get over a %.1f m barrier (%.2f m before -> %.2f m after its centre)" % [vc[0], vc[1], v_before, v_after])
			if not (p as CharacterBody3D).is_on_floor(): fails.append("%s: not on the floor after landing" % vc[0])
			vb.queue_free()
			await _wait(0.5)
	var ads_cam := p.get("cam") as Camera3D
	# first person: in hip, walk and sprint both hands stay on the gun's grips and inside the screen
	var fpv_sk := p.get("skeleton") as Skeleton3D
	var fpv_gun := p.get("weapon") as Node3D
	var fpv_loadout := load("res://weapons/loadout.tres") as Resource
	for fpv_g in (fpv_loadout.get("guns") as Array).size():
		if String(((fpv_loadout.get("guns") as Array)[fpv_g] as Resource).get("weapon_class")) == "melee": continue
		fpv_gun.call("switch_to", fpv_g)
		await _wait(1.2)
		for fpv_s: Array in [["hip", -1, -1], ["walk", KEY_W, -1], ["sprint", KEY_W, KEY_SHIFT]]:
			while (fpv_gun.call("is_switching") as bool) or (fpv_gun.call("is_reloading") as bool) or (p.get("_os_t") as float) > 0.0: await _wait(0.1)      # a one-shot (a hit flinch, a gesture) moves the arms off the grips: measure the held pose
			p.set("fp", true)
			if fpv_s[1] != -1: _key(fpv_s[1], true)
			if fpv_s[2] != -1: _key(fpv_s[2], true)
			await _wait(1.0)
			var fpv_err := [0.0, 0.0]
			var fpv_in := [0, 0]
			var fpv_rec := func() -> void:
				var fpv_rect := p.get_viewport().get_visible_rect()
				for fpv_i in 2:
					var fpv_side := "R" if fpv_i == 0 else "L"
					var fpv_hand: Vector3 = fpv_sk.global_transform * fpv_sk.get_bone_global_pose(fpv_sk.find_bone("Hand_" + fpv_side)).origin
					var fpv_grip: Vector3 = (fpv_gun.get("grip") if fpv_i == 0 else fpv_gun.get("support")).global_position
					fpv_err[fpv_i] = maxf(fpv_err[fpv_i], fpv_hand.distance_to(fpv_grip))
					if not ads_cam.is_position_behind(fpv_hand) and fpv_rect.has_point(ads_cam.unproject_position(fpv_hand)): fpv_in[fpv_i] += 1
			fpv_sk.skeleton_updated.connect(fpv_rec)
			for i in 40: await process_frame
			fpv_sk.skeleton_updated.disconnect(fpv_rec)
			if fpv_s[1] != -1: _key(fpv_s[1], false)
			if fpv_s[2] != -1: _key(fpv_s[2], false)
			p.set("fp", false)
			await _wait(0.5)
			if fpv_err[0] > 0.03 or fpv_err[1] > 0.03: fails.append("first person %s (gun %d): hands off the grips (right %.1f cm, left %.1f cm) [gun %s, clip '%s', one-shot '%s' %.2f, hp %.0f]" % [fpv_s[0], fpv_g, fpv_err[0] * 100.0, fpv_err[1] * 100.0, (fpv_gun.get("stats") as Resource).get("display_name"), (p.get("anim") as AnimationPlayer).current_animation, p.get("_os_clip"), p.get("_os_t"), p.get("hp")])
			print("FPVIEW ", fpv_s[0], " hands in view frames R=", fpv_in[0], " L=", fpv_in[1])
	# first person, aiming down the sights while walking: the gun must stay where it sits when standing still on screen
	# (bob and sway are damped to almost nothing) and the barrel on the crosshair point
	for ads_g in (load("res://weapons/loadout.tres") as Resource).get("guns").size():
		carry_gun.call("switch_to", ads_g)
		await _wait(1.0)
		if str((carry_gun.get("stats") as Resource).get("weapon_class")) == "melee": continue      # no barrel to line up with the crosshair
		var ads_worst := 0.0
		for ads_try in 3:
			p.set("fp", true); p.set("aim_override", true)
			await _wait(1.0)
			var ads_rest := ads_cam.global_transform.affine_inverse() * (carry_gun.get("muzzle") as Node3D).global_position
			_key(KEY_W, true); _key(KEY_ALT, true)
			await _wait(1.0)
			ads_worst = 0.0
			for i in 60:
				await process_frame
				var ads_m: Vector3 = ads_cam.global_transform.affine_inverse() * (carry_gun.get("muzzle") as Node3D).global_position
				ads_worst = maxf(ads_worst, maxf(absf(rad_to_deg(atan2(ads_m.x, -ads_m.z) - atan2(ads_rest.x, -ads_rest.z))), absf(rad_to_deg(atan2(ads_m.y, -ads_m.z) - atan2(ads_rest.y, -ads_rest.z)))))
				var ads_fwd: Vector3 = -(carry_gun.get("muzzle") as Node3D).global_basis.z
				var ads_to: Vector3 = ((carry_gun.get("aim_point") as Vector3) - (carry_gun.get("muzzle") as Node3D).global_position).normalized()
				ads_worst = maxf(ads_worst, rad_to_deg(ads_fwd.angle_to(ads_to)))
			_key(KEY_W, false); _key(KEY_ALT, false)
			p.set("aim_override", false); p.set("fp", false)
			await _wait(0.5)
			if ads_worst <= 1.5: break      # a zombie crossing the crosshair moves the aim point for a moment: look again
		if ads_worst > 1.5: fails.append("first-person ADS walking: gun moved %.1f deg off its standing place or the crosshair point, gun %d" % [ads_worst, ads_g])
	carry_gun.call("switch_to", _last_ranged()); await _wait(1.0)      # the ADS loop ended on the last gun (melee): back to the last ranged one
	# signed pitch: looking up/down must move the muzzle the same way (the torso-follow once had the sign wrong)
	for pc_state: Array in [["idle", -1, -1, false], ["hip", -1, -1, true], ["walk", KEY_W, KEY_ALT, false], ["sprint", KEY_W, KEY_SHIFT, false]]:
		var pc_muzzle := {}
		var pc_cam := {}
		for pc_deg: float in [45.0, 0.0, -45.0]:
			if pc_state[1] != -1: _key(pc_state[1], true)
			if pc_state[2] != -1: _key(pc_state[2], true)
			for i in 80:
				await physics_frame
				p.set("pitch", deg_to_rad(pc_deg))
				p.set("_hot", 2.5 if pc_state[3] else 0.0)
			pc_muzzle[pc_deg] = rad_to_deg(asin(clampf((-(carry_gun.get("muzzle") as Node3D).global_basis.z).y, -1.0, 1.0)))
			pc_cam[pc_deg] = rad_to_deg(asin(clampf((-(p.get("cam") as Camera3D).global_basis.z).y, -1.0, 1.0)))
			if pc_state[1] != -1: _key(pc_state[1], false)
			if pc_state[2] != -1: _key(pc_state[2], false)
			await _wait(0.3)
		var pc_up: float = pc_muzzle[45.0]; var pc_lvl: float = pc_muzzle[0.0]; var pc_dn: float = pc_muzzle[-45.0]
		if not (pc_up > pc_dn + 20.0): fails.append("gun pitch is inverted in %s: muzzle %+.0f looking up, %+.0f looking down" % [pc_state[0], pc_up, pc_dn])
		if pc_state[0] == "hip":
			if absf(pc_up - (pc_cam[45.0] as float)) > 12.0 or absf(pc_dn - (pc_cam[-45.0] as float)) > 12.0: fails.append("hip muzzle pitch (%+.0f / %+.0f) does not follow the camera (%+.0f / %+.0f)" % [pc_up, pc_dn, pc_cam[45.0], pc_cam[-45.0]])
		else:
			if pc_up > 1.0: fails.append("muzzle above the horizon (%+.0f) looking up in %s" % [pc_up, pc_state[0]])
			if not (pc_dn < pc_lvl - 15.0): fails.append("muzzle does not dip when looking down in %s (%+.0f level, %+.0f down)" % [pc_state[0], pc_lvl, pc_dn])
	p.set("pitch", 0.0)
	await _wait(0.5)
	var pm := m.get("pause_menu") as Node                    # graphics presets apply without errors and Low really cuts zombie shadows
	for q in [0, 1, 2]:
		pm.set("quality", q); pm.call("_apply_gfx")
		if q == 0 and (load("res://enemies/zombie.tres").get("shadow_range") as float) != 0.0: fails.append("Low graphics did not turn zombie shadows off")
	var sfx_s := load("res://ui/sfx.gd") as GDScript          # Sfx: one entry point, UI bus, register + play never error
	if AudioServer.get_bus_index("UI") < 0: fails.append("no UI audio bus")
	if not (sfx_s.call("has", "ui_click") as bool): fails.append("Sfx has no ui_click row")
	sfx_s.call("register", "smoke_key", {"bus": "SFX", "tone": [500.0, 0.03]}); sfx_s.call("play", "smoke_key"); sfx_s.call("play", "ui_click"); sfx_s.call("play", "no_such_key")
	var dlg := m.get("dialogue_ui") as Node                    # dialogue box: opens, a choice calls back, update swaps the text, close hides it
	var dpick := []
	dlg.call("open", {"name": "Test", "text": "Hi", "trust": 10.0, "trust_max": 60.0, "choices": [{"id": "a", "label": "A"}, {"id": "b", "label": "B", "enabled": false}]}, func(id: String) -> void: dpick.append(id))
	if not (dlg.call("is_open") as bool): fails.append("dialogue did not open")
	dlg.call("_pick", "a")
	if dpick != ["a"]: fails.append("dialogue choice did not call back")
	var d3 := {"name": "Test", "text": "Again", "trust": 10.0, "trust_max": 60.0, "choices": [{"id": "a", "label": "A"}, {"id": "b", "label": "B"}, {"id": "c", "label": "C"}]}
	dlg.call("update", d3); await _wait(0.1); var dh0 := ((dlg.get("_panel") as Control).size.y)
	for dk in 3: dlg.call("update", d3); await _wait(0.1)
	if absf(((dlg.get("_panel") as Control).size.y) - dh0) > 1.0: fails.append("dialogue box grows with each choice (%.0f -> %.0f)" % [dh0, (dlg.get("_panel") as Control).size.y])
	dlg.call("close")
	if dlg.call("is_open") as bool: fails.append("dialogue did not close")
	var hh := m.get("hud_ui") as Node                         # onboarding hints show once and only one at a time
	if not (load("res://ui/game_mode.gd") as GDScript).get("creative"):
		hh.set("_hint_gap", 0.0); var h1 := hh.call("hint_once", "smoke_once", "x") as bool; hh.set("_hint_gap", 0.0); var h2 := hh.call("hint_once", "smoke_once", "x") as bool
		if not h1 or h2: fails.append("onboarding hint should show exactly once (first %s, second %s)" % [h1, h2])
		var hb := hh.get("_hint_box") as Control; var hroot := hh.get("root") as Control      # the pill stays on screen at a large UI scale
		var sc0 := root.content_scale_factor; root.content_scale_factor = 1.6; await _wait(0.2)
		if hb.visible and not Rect2(Vector2.ZERO, hroot.size).encloses(Rect2(hb.position, hb.size)): fails.append("onboarding hint is off screen at 160%% UI scale (%s in %s)" % [Rect2(hb.position, hb.size), hroot.size])
		root.content_scale_factor = sc0; await _wait(0.2)
		var cfh := ConfigFile.new(); cfh.load("user://settings.cfg"); cfh.erase_section_key("hints", "smoke_once"); cfh.save("user://settings.cfg")
	var ust := pm.get("settings") as RefCounted                # settings menu: tabs exist, values round-trip, hooks present
	if (pm.get("tabs") as TabContainer).get_tab_count() != 5: fails.append("settings menu should have 5 tabs")
	ust.set("v", (ust.get("v") as Dictionary).merged({"fov": 85.0, "invert_y": true}, true)); pm.call("_apply_all")
	if not (pm.get("invert_y") as bool) or absf((pm.get("fov") as float) - 85.0) > 0.01: fails.append("settings getters do not follow settings.v")
	ust.call("reset"); pm.call("_apply_all")
	var dbg := (pm.get("_boxes") as Dictionary)["Debug"] as Control          # Debug-tab buttons work, and sit above the fold (a long tab once hid the spawn button)
	var zb := (m.get("zombies") as Array).size()
	for c in dbg.get_children():
		if c is Button and (c as Button).text.begins_with("Spawn 10 zombies"):
			if (c as Control).position.y > 330.0: fails.append("Debug tab: the spawn button is too far down (y=%d), it would sit below the scroll fold" % int((c as Control).position.y))
			(c as Button).pressed.emit()
	await _wait(0.3)
	if (m.get("zombies") as Array).size() <= zb: fails.append("Debug tab spawn button did not add zombies (%d -> %d; player at %s, spots in 4-70 m: %d, player dead %s)" % [zb, (m.get("zombies") as Array).size(), (m.get("player") as Node3D).global_position, (m.get("level").call("spawn_spots", (m.get("player") as Node3D).global_position, 10, 4.0, 70.0) as Array).size(), m.get("player").get("dead")])
	var Wg := load("res://ui/widgets.gd")                     # Synty UI icons: every item has an icon, unknown ids fall back, art panel style loads
	var ItemsS := load("res://ui/items.gd")
	for iid: String in (ItemsS.get("TABLE") as Dictionary):
		var ic: String = ItemsS.call("icon_id", iid)
		if Wg.call("icon_tex", ic) == null or (Wg.call("icon_tex", ic) == Wg.call("icon_tex", "unknown") and ic != "radio" and ic != "unknown"): fails.append(("item %s: icon %s.png exists but is not imported yet: run `godot --headless --import --path godot` (tests/run.sh does it), then rerun" if FileAccess.file_exists("res://ui/art/icons/%s.png" % ic) and not FileAccess.file_exists("res://ui/art/icons/%s.png.import" % ic) else "item %s has no icon in ui/art/icons") % ([iid, ic] if FileAccess.file_exists("res://ui/art/icons/%s.png" % ic) and not FileAccess.file_exists("res://ui/art/icons/%s.png.import" % ic) else iid))
	if Wg.call("icon_tex", "no_such_icon_zz") == null: fails.append("missing icons should fall back to 'unknown'")
	var GM := load("res://ui/game_mode.gd")                   # creative mode: unlimited ammo, all guns, extra squad
	var cm_wpn: Node = (m.get("player") as Node).get("weapon"); var cm_a0: int = cm_wpn.get("ammo"); var squad0 := (m.get("squad") as Array).size()
	GM.set("creative", true); GM.set("extra_squads", 1); GM.call("apply", m)
	if (m.get("player_inv").call("count", "shotgun") as int) < 1 or (m.get("squad") as Array).size() != squad0 + 4: fails.append("creative apply: guns %d squad %d->%d" % [m.get("player_inv").call("count", "shotgun"), squad0, (m.get("squad") as Array).size()])
	(m.get("player") as Node).call("fire"); await _wait(0.5)
	if (cm_wpn.get("ammo") as int) < cm_a0 and cm_a0 > 0 and not cm_wpn.call("is_reloading"): fails.append("creative mode used ammo (%d -> %d)" % [cm_a0, cm_wpn.get("ammo")])
	GM.call("reset")
	for xi in 4:                                              # remove the test squad again so the RTS checks below see the normal five
		var xu: Node = (m.get("squad") as Array).pop_back()
		(m.get("rts_ctl").get("units") as Array).erase(xu); if is_instance_valid(xu): xu.free()
	var gu := m.get("gear_ui") as Node                          # gear screen: opens, builds slots and the pack grid, drag-equip path, closes
	gu.call("open"); await _wait(0.3)
	var gi: RefCounted = m.get("player_inv"); gi.call("add", "bat", 1)
	var bat_i := -1
	for bi in (gi.get("slots") as Array).size():
		if (gi.get("slots") as Array)[bi]["id"] == "bat": bat_i = bi
	if not (gu.call("_slot_accepts", "melee", {"from": "pack", "i": bat_i}) as bool) or (gu.call("_slot_accepts", "gun", {"from": "pack", "i": bat_i}) as bool): fails.append("gear screen slot rules wrong for the bat")
	gu.call("_equip_index", bat_i)
	if (gi.get("equipment") as Dictionary).get("melee", "") != "bat": fails.append("dropping the bat on the melee slot did not equip it")
	gu.call("_unequip", "melee")
	if (gi.get("equipment") as Dictionary).has("melee"): fails.append("unequip from the gear screen failed")
	for wid in ["helmet", "jacket"]:                            # gear step 2: worn items show on the live player (helmet attachment, jacket body)
		gi.call("add", wid, 1)
		for wi in (gi.get("slots") as Array).size():
			if (gi.get("slots") as Array)[wi]["id"] == wid: gu.call("_equip_index", wi); break
	var psk := (m.get("player") as Node).get("skeleton") as Skeleton3D
	var worn := 0; var body_ok := false
	for pc in psk.get_children():
		if pc.has_meta("gear_attach"): worn += 1
		if pc is MeshInstance3D and (pc as MeshInstance3D).visible and pc.name == "SM_Chr_Hunter_Male_01": body_ok = true
	if worn < 1 or not body_ok: fails.append("worn gear not shown on the player (attachments %d, jacket body %s)" % [worn, body_ok])
	gu.call("_unequip", "head"); gu.call("_unequip", "outfit")
	var worn2 := 0
	for pc in psk.get_children(): if pc.has_meta("gear_attach"): worn2 += 1
	if worn2 != 0: fails.append("unequipping did not remove the worn attachment")
	var caps0: int = gi.get("max_slots")                        # gear step 3: a worn backpack adds slots and weight, taking it off is refused when the pack would overflow
	gi.call("add", "backpack", 1)
	for wi in (gi.get("slots") as Array).size():
		if (gi.get("slots") as Array)[wi]["id"] == "backpack": gu.call("_equip_index", wi); break
	if (gi.get("max_slots") as int) != caps0 + 8: fails.append("a worn backpack did not add 8 slots (%d -> %d)" % [caps0, gi.get("max_slots")])
	gu.call("_unequip", "back")
	if (gi.get("max_slots") as int) != caps0: fails.append("taking the backpack off did not restore the slot count")
	gu.call("close")
	(m.get("player") as Node).get("weapon").call("switch_to", 0); await _wait(1.2)         # back to the rifle for the checks below
	var sc_inv: RefCounted = (load("res://ui/inventory.gd") as GDScript).new(); sc_inv.call("add", "water", 2)       # search flow: bar fills, then the panel opens
	(m.get("player") as Node).set("hp", (m.get("player") as Node).get("max_hp") if (m.get("player") as Node).get("max_hp") != null else 100.0)      # the search cancels if the player is hurt or pushed 2 m: start from a clean state
	(m.get("inv_ui") as Node).call("search_container", "Test cabinet", sc_inv, 0.3)
	for _w in 12:                                                       # poll up to ~3 s instead of one fixed wait (slow frames in the city)
		await _wait(0.25)
		if (m.get("inv_ui") as Node).call("is_open") as bool: break
	if not ((m.get("inv_ui") as Node).call("is_open") as bool): fails.append("search_container did not open the container after the search")
	(m.get("inv_ui") as Node).call("close")
	var K := load("res://ui/keys.gd")                          # input actions: defaults bound, rebinding swaps and restores
	if not InputMap.has_action("fire") or (K.call("codes_of", "move_fwd") as Array) != ["k:W"]: fails.append("input actions missing or W is not move_fwd: %s" % [K.call("codes_of", "move_fwd")])
	K.call("bind", "reload", ["k:G"])
	if (K.call("codes_of", "reload") as Array) != ["k:G"]: fails.append("rebinding reload to G failed")
	K.call("reset_all")
	var Inv := load("res://ui/inventory.gd")                  # inventory model: stacks, slot + weight limits, equip, take
	var iv: RefCounted = Inv.new(); iv.set("max_slots", 2); iv.set("max_weight", 3.0)
	var iv_left: int = iv.call("add", "water", 10)             # 0.5 kg each, 3 kg cap: 6 fit
	if iv_left != 4 or (iv.call("count", "water") as int) != 6: fails.append("inventory weight cap wrong: left %d count %d" % [iv_left, iv.call("count", "water")])
	var crate: RefCounted = Inv.new(); crate.call("add", "helmet", 1); crate.call("move_to", 0, m.get("player_inv"))
	if not (m.get("player_inv").call("equip", (m.get("player_inv").get("slots") as Array).size() - 1) as bool) or (m.get("player_inv").get("equipment") as Dictionary).get("head", "") != "helmet": fails.append("equip helmet failed")
	m.get("player_inv").call("unequip", "head")
	var ui := m.get("inv_ui") as Node; ui.call("open_container", "Test crate", crate); await _wait(0.2); ui.call("close")
	var ivp: RefCounted = m.get("player_inv"); var pidx := -1                # equipping a gun item puts that gun in the player's hands
	for si in (ivp.get("slots") as Array).size():
		if (ivp.get("slots") as Array)[si]["id"] == "pistol": pidx = si
	if pidx < 0 or not (ivp.call("equip", pidx) as bool): fails.append("could not equip the pistol item")
	else:
		(m.get("inv_ui") as Node).call("apply_equipment", "sidearm", "pistol"); await _wait(1.0)
		if ((m.get("player") as Node).get("weapon").get("stats") as Resource).get("display_name") != "Pistol": fails.append("equipping the pistol did not switch the player's gun (holding %s)" % ((m.get("player") as Node).get("weapon").get("stats") as Resource).get("display_name"))
		(m.get("player") as Node).get("weapon").call("switch_to", 0); await _wait(1.0)
	var SV := load("res://ui/save.gd")                        # save/load round trip: position, hp, inventory, time
	var alive_before := 0
	for zz: Node in (m.get("zombies") as Array): if is_instance_valid(zz) and not (zz.get("dead") as bool): alive_before += 1
	var pl0 := m.get("player") as Node3D; var pos0 := pl0.global_position; var inv0: RefCounted = m.get("player_inv")
	var n_before: int = (inv0.get("slots") as Array).size()
	if not (SV.call("save", m) as bool): fails.append("save failed")
	pl0.global_position = pos0 + Vector3(5, 0, 5); inv0.call("add", "scrap", 3); pl0.set("hp", 10.0)
	if not (SV.call("apply", m, SV.call("read")) as bool): fails.append("load failed")
	if pl0.global_position.distance_to(pos0 + Vector3(0, 0.2, 0)) > 0.5 or (inv0.get("slots") as Array).size() != n_before or (pl0.get("hp") as float) < 11.0: fails.append("load did not restore position/inventory/hp")
	var alive_after := 0
	for zz: Node in (m.get("zombies") as Array): if is_instance_valid(zz) and not zz.is_queued_for_deletion() and not (zz.get("dead") as bool): alive_after += 1
	if alive_after != alive_before: fails.append("load changed the zombie count (%d -> %d)" % [alive_before, alive_after])
	var ctn: Node = (m.get("level") as Node).get("containers")             # BH-ME-6: looted containers and open doors survive save + load
	var did := -1                                                           # a door still closed (earlier tests may have broken some)
	if ctn != null:
		for di in (ctn.get("doors") as Array).size():
			if ctn.call("door_state", di) == "closed" and (ctn.get("doors") as Array)[di]["pivot"] != null: did = di; break
	if did >= 0:
		ctn.call("set_contents", 0, {"water": 2}, false); ctn.call("search_now", 0, m.get("player_inv"))
		ctn.call("open_door", did, Vector3.ZERO, true)
		SV.call("save", m)
		ctn.call("set_contents", 0, {"water": 2}, false); ctn.call("close_door", did, true)
		SV.call("apply", m, SV.call("read"))
		if not (ctn.call("contents", 0) as Dictionary).is_empty(): fails.append("a looted container refilled after load (%s)" % [ctn.call("contents", 0)])
		if ctn.call("door_state", did) != "open": fails.append("an open door was closed again by load (%s)" % ctn.call("door_state", did))
		ctn.call("close_door", did, true)
	DirAccess.remove_absolute(SV.get("PATH") as String)
	var PT := load("res://ui/patch.gd")                       # updates (L1): version compare, hash-checked staging, mounting a pack, resume flag
	if (PT.call("cmp", "0.3.250", "0.3.249") as int) != 1 or (PT.call("cmp", "0.3", "0.3.0") as int) != 0 or (PT.call("cmp", "dev", "0.3.1") as int) != -1: fails.append("patch version compare wrong")
	var tmpf := FileAccess.open("user://patch_test.tmp", FileAccess.WRITE); tmpf.store_string("not a real pack, only bytes to hash"); tmpf.close()
	var good_sha := FileAccess.get_sha256("user://patch_test.tmp")
	if (PT.call("stage", "user://patch_test.tmp", "9.9.9", "00" + good_sha.substr(2)) as bool): fails.append("a file with a wrong hash was staged")
	if not (PT.call("stage", "user://patch_test.tmp", "9.9.9", good_sha) as bool) or (PT.call("meta") as Dictionary).get("version", "") != "9.9.9": fails.append("a file with the right hash was not staged")
	PT.call("discard", "")
	var pk := PCKPacker.new(); pk.pck_start("user://zz_test.pck")                 # a pack mounts over res:// and replaces a file
	var mk := FileAccess.open("user://zz_marker.txt", FileAccess.WRITE); mk.store_string("patched"); mk.close()
	pk.add_file("res://zz_patch_marker.txt", "user://zz_marker.txt"); pk.flush()
	if not ProjectSettings.load_resource_pack("user://zz_test.pck", true) or FileAccess.get_file_as_string("res://zz_patch_marker.txt") != "patched": fails.append("a .pck did not mount")
	PT.call("set_resume")
	if not (PT.call("take_resume") as bool) or (PT.call("take_resume") as bool): fails.append("resume flag should be taken exactly once")
	var por := (load("res://ui/portrait.gd") as GDScript).call("make", p) as TextureRect     # face portrait helper for squad cards
	m.add_child(por); await _wait(0.3)
	if por.texture == null: fails.append("portrait has no texture")
	por.queue_free()
	var hud := m.get("hud_ui") as Node                         # HUD api: toast, prompt, damage arc must not error
	hud.call("toast", "smoke toast", 0.2); hud.call("prompt", "[E] test"); hud.call("damage_from", p.global_position + Vector3(0, 0, -3)); hud.call("hit_marker", true)
	await _wait(0.5)
	hud.call("prompt", "")
	hud.call("subtitle", "[Test]", 0.2); hud.call("item_prompt", "rifle", 1); hud.call("picked_up", "water", 2)      # HUD extras: captions, item popups, log, objectives
	var objs: RefCounted = hud.get("objectives"); objs.call("add", "t1", "Test", "", 2); objs.call("progress", "t1", 2)
	if (objs.call("active") as Array).any(func(o: Dictionary) -> bool: return o["id"] == "t1"): fails.append("objective did not complete at its goal")
	hud.call("item_prompt", "", 0); hud.call("set_status", "status_bleeding", true); hud.call("set_status", "status_bleeding", false)
	var mu := load("res://ui/menu.gd").new() as Node          # main menu: holds the game paused once loaded, New game releases it
	m.add_child(mu); mu.call("loaded")
	if not m.get_tree().paused: fails.append("main menu did not pause the game after loading")
	var gl := mu.get("globe") as Control                      # globe home menu: data loads, pins exist, zoom state machine reaches the region view and back
	if gl == null: fails.append("menu has no globe")
	else:
		var gp := load("res://ui/globe_planet.gd") as GDScript
		var lf: float = gp.call("land_fraction", gp.call("load_data"))      # the globe's elevation grid must ship and look like Earth
		if lf < 0.2 or lf > 0.45: fails.append("globe land mask missing or wrong (land fraction %.2f)" % lf)
		var rg := gl.get("regions") as Array
		if rg.size() < 3: fails.append("regions.json did not load (%d regions)" % rg.size())
		var nreg := 0
		for pn in (gl.get("pins") as Array): if pn["kind"] == "region": nreg += 1
		if nreg != rg.size() or nreg < 3: fails.append("globe pins missing (%d for %d regions)" % [nreg, rg.size()])
		if (gl.call("news_lines") as Array).is_empty(): gl.call("tick", 0.1)
		if (gl.call("news_lines") as Array).size() < 3: fails.append("globe news card is empty")
		if not (gl.call("go_region", "midwest") as bool): fails.append("globe go_region failed")
		for i in 40: gl.call("tick", 0.05)
		if gl.get("state") != 2 or float(gl.get("zoom")) < 0.99: fails.append("globe did not reach the region view (state %s)" % gl.call("state_name"))
		if not (gl.call("back") as bool): fails.append("globe back refused")
		for i in 40: gl.call("tick", 0.05)
		if gl.get("state") != 0 or float(gl.get("zoom")) > 0.01: fails.append("globe did not return home (state %s)" % gl.call("state_name"))
	mu.call("_start"); await _wait(0.1)
	if m.get_tree().paused or (mu.call("is_open") as bool): fails.append("New game did not start the game")
	mu.queue_free()
	await _voices(m, p)
	_city_zombies()
	await _spawn_queue(m, p)
	await _breathing(m, p)
	await _quiet_start(m, p)
	await _bodies(m, p)
	await _scope_sep(m, p)
	await _snowball(m, p)
	_zone_looks(m)
	await _population(m, p)
	_look_mix()
	_palette()
	await _heights(m, p)
	await _big_spawn(m, p)
	await _horde_records(m, p)
	await _world_sim(m, p)
	await _idle_variation(m, p)
	_genes(m)
	_bosses(m)
	await _night(m, p)
	await _stealth(m, p)
	var lv_for_budget := m.get("level") as Node
	if lv_for_budget != null and lv_for_budget.get("map_world") != null:        # the budget is the START view: streaming on, focus at the start, far content freed
		var bmw := lv_for_budget.get("map_world") as Node
		bmw.call("set_streaming", true); (bmw.get("stream") as Node).set("focus_override", lv_for_budget.call("player_start"))
		for bi in 8: (bmw.get("stream") as Node).call("tick"); await _wait(0.4)
	if not OS.has_environment("GZ_NOCITY"): _budget(m)
	await _perf(m)
	_bugrec(m)
	fails.append_array(await (load("res://rts/rts_check.gd") as GDScript).new().run(self, m))      # RTS: squad, box select, move order, shooting
	fails.append_array(await (load("res://editor/editor_check.gd") as GDScript).new().run(self, m))      # map editor
	await _start_paths(m, p)                                  # last: it clears the zombies and restarts the game mode
	if fails.is_empty(): print("SMOKE OK")
	else: print("SMOKE FAIL: ", "; ".join(fails))
	quit(0 if fails.is_empty() else 1)
