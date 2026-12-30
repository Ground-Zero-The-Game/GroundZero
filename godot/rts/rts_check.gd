extends RefCounted
# RTS smoke check (called from tests/smoke.gd): the squad exists, box-select picks it, a move order
# reaches its target, and a squad member shoots a zombie in range. Returns a list of failures.
const Cmd := preload("res://rts/command.gd")

func _flat(a: Vector3, b: Vector3) -> float: return Vector2(a.x - b.x, a.z - b.z).length()

# A clear, flat 8 m walk on the nav mesh (rays clear at knee and head height): [start, end], or [] if none. Tests that need
# "a unit can walk there" use it, so a wall or a hedge in a random spot cannot make them flaky.
func _open_walk(m: Node, around: Vector3, length: float = 8.0) -> Array[Vector3]:
	var nav: Node = m.get("level").get("nav")
	var sp: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	for cand in m.get("level").call("spawn_spots", around, 30, 4.0, 40.0, 1.5, 4.0):
		for k in 8:
			var d := Vector3(cos(TAU * k / 8.0), 0.0, sin(TAU * k / 8.0))
			var far: Vector3 = cand + d * length
			var onf: Vector3 = nav.call("snap", far)
			var ons: Vector3 = nav.call("snap", cand)
			var omid: Vector3 = nav.call("snap", (cand + far) * 0.5)
			if Vector2(onf.x - far.x, onf.z - far.z).length() > 0.5 or absf(onf.y - ons.y) > 0.08 or absf(omid.y - ons.y) > 0.08: continue
			if not sp.intersect_ray(PhysicsRayQueryParameters3D.create(cand + Vector3(0, 0.5, 0), far + Vector3(0, 0.5, 0), 1)).is_empty(): continue
			if not sp.intersect_ray(PhysicsRayQueryParameters3D.create(cand + Vector3(0, 1.5, 0), far + Vector3(0, 1.5, 0), 1)).is_empty(): continue
			# a body is 0.7 m wide: sweep it along the walk (rays down the centre line miss a corner that snags the shoulder where there is no navmesh)
			var cap := CapsuleShape3D.new(); cap.radius = 0.5; cap.height = 1.4
			var sq := PhysicsShapeQueryParameters3D.new(); sq.shape = cap; sq.collision_mask = 1
			sq.transform = Transform3D(Basis(), cand + Vector3(0, 1.05, 0)); sq.motion = far - cand
			if sp.cast_motion(sq)[0] < 0.999: continue
			return [cand, far]
	return []

func _job_dbg(job: Object) -> String:
	var why := " | job done %s units left %d dropped %s" % [job.get("done"), (job.get("units") as Array).size(), str(job.get("dropped"))]
	var w: Variant = job.get("_worker")
	if w == null or not is_instance_valid(w): return why + " | no worker"
	var u := w as Node3D
	var work: Array = job.get("_work")
	var nx: String = "none" if work.is_empty() else "%s at %s (%.1f m from worker, y %.2f)" % [work[0].kind, work[0].pos, Vector2(work[0].pos.x - u.global_position.x, work[0].pos.z - u.global_position.z).length(), work[0].pos.y - u.global_position.y]
	var wk: Object = u.get("_walk")
	var path: Variant = wk.get("path")
	return why + " | worker %s pos %s cmd %s moving %s blocked %s path %s pi %s done %s stuck %s job_t %s queue %d next %s" % [u.get("unit_name"), u.global_position, (u.get("cmd") as Dictionary).get("type", "-"), u.get("moving"), str(u.get("_blocked")), str(path.size()) if path != null else "?", str(wk.get("pi")), str(wk.get("done")), str(wk.get("_stuck")), str(job.get("_t")), work.size(), nx]

func _pt_hits(sp: PhysicsDirectSpaceState3D, p: Vector3) -> int:
	var q := PhysicsPointQueryParameters3D.new(); q.position = p; q.collision_mask = 1
	return sp.intersect_point(q, 4).size()

func run(tree: SceneTree, m: Node) -> Array[String]:
	var fails: Array[String] = []
	var ctl: Node = m.get("rts_ctl")
	# Earlier tests in smoke.gd give the player normal hp again (and the save/load test sets it to 10), so by now zombies may have killed
	# the player. RTS mode needs a living player (and counts the pilot): bring them back before checking anything.
	var plr: Node3D = m.get("player")
	if plr.get("dead") as bool:
		plr.set("dead", false); (plr.get("arms") as Node).set("active", true); (plr.get("weapon") as Node3D).visible = true
	plr.set("hp", 1.0e9)
	var units: Array = ctl.call("live_units")
	if units.size() != 5:
		var who := ""
		for uu in ctl.get("units"): who += " %s(dead=%s,valid=%s)" % [uu.get("unit_name") if is_instance_valid(uu) else "freed", uu.get("dead") if is_instance_valid(uu) else "-", is_instance_valid(uu)]
		fails.append("rts: %d selectable (4 squad + the player), want 5:%s" % [units.size(), who]); return fails
	for u: Node3D in units: u.set("hp", 1.0e9); u.set("max_health", 1.0e9); u.set("hold_fire", false)
	(m.get("player") as Node3D).global_position = (units[0] as Node3D).global_position + Vector3(1.5, 0.3, 1.5)      # earlier smoke tests walked the player far off
	await tree.process_frame
	# formation: n spots, none on top of another
	var f: Array[Vector3] = Cmd.formation(Vector3.ZERO, 4, Vector3.FORWARD)
	for i in f.size():
		for j in range(i + 1, f.size()):
			if f[i].distance_to(f[j]) < 1.5: fails.append("rts: formation spots %d and %d overlap" % [i, j])
	# RTS view on, box-select everything on screen
	if not (m.get("rts") as bool): m.call("toggle_rts")
	await tree.process_frame; await tree.process_frame
	ctl.set("focus", (units[0] as Node3D).global_position); await tree.process_frame; await tree.process_frame      # the smoke test walked the player elsewhere
	# zombies must be drawn from the RTS camera: in its view, every mesh on, none culled by a visibility range
	var zlist: Array = m.get("zombies")
	var zv: Node3D = null
	for zc in zlist:
		if is_instance_valid(zc) and not (zc.get("dead") as bool): zv = zc; break
	if zv == null:      # earlier smoke tests killed them all
		m.call("spawn_zombies", 1, (units[0] as Node3D).global_position, 12.0, 20.0)
		zv = (m.get("zombies") as Array).back()
	if zv != null:
		zv.set("hp", 1.0e9)
		zv.global_position = (units[0] as Node3D).global_position + Vector3(0, 0.2, -6)
		await tree.process_frame; await tree.create_timer(1.0).timeout      # the horde manager retiers on its next tick
		if not (m.get("rts_cam") as Camera3D).is_position_in_frustum(zv.global_position + Vector3(0, 1.0, 0)): fails.append("rts: a zombie beside the squad is outside the RTS camera view")
		var drawn := 0
		for mi in (zv.get("_meshes") as Array):
			var g := mi as GeometryInstance3D
			if g.is_visible_in_tree() and g.visibility_range_end == 0.0 and g.visibility_range_begin == 0.0: drawn += 1
		if drawn == 0: fails.append("rts: a zombie in the RTS view has no visible, uncullable mesh")
	ctl.call("select", [])
	var vp: Vector2 = m.get_viewport().get_visible_rect().size
	var got: Array = ctl.call("units_in_rect", Rect2(Vector2.ZERO, vp))
	if got.size() != 5: fails.append("rts: box over the screen selects %d of 5 (camera does not see the squad)" % got.size())
	ctl.call("select", got)
	if (ctl.call("selected_units") as Array).size() != 5: fails.append("rts: select() did not mark the squad")
	var one: Array = ctl.call("units_in_rect", Rect2(Vector2.ZERO, Vector2(1, 1)))
	if not one.is_empty(): fails.append("rts: a 1px box in the corner selected units")
	# move order: to an open street spot about 20 m away. Deterministic: fixed seed, every zombie parked out of the way
	# (chasing zombies used to shove the squad off its route), and we wait on the orders finishing, not on a clock.
	seed(20261218)
	for z in m.get("zombies"):
		if is_instance_valid(z): z.global_position = Vector3(0, -50, 0); z.set("state", &"idle"); z.set("tgt", null)
	var u0: Node3D = units[0]
	var u0_start := u0.global_position
	var goal := u0.global_position
	# The route is a clear, flat 14 m walk: the check is about move orders, not about the nav mesh over every kerb in the city
	# (a stress run found mesh paths up 0.5-1.2 m ledges that a unit cannot climb: that is a nav data problem, reported to World).
	var mw := _open_walk(m, u0.global_position, 14.0)
	if mw.is_empty(): fails.append("rts: no open spot to send the squad to"); return fails
	for uu in units: if uu != ctl.get("pilot"): (uu as Node3D).global_position = mw[0] + Vector3(randf_range(-0.8, 0.8), 0.3, randf_range(-0.8, 0.8))
	(ctl.get("pilot").get("player") as Node3D).global_position = mw[0] + Vector3(0.0, 0.3, 1.2)
	await tree.process_frame
	goal = mw[1]
	var pl: Node3D = m.get("player")
	var p_start := pl.global_position
	ctl.call("order_move", goal)
	var t := 0.0
	var arrived := false
	var reissues := 0
	while t < 40.0 and not arrived:
		await tree.create_timer(0.5).timeout; t += 0.5
		arrived = true
		var gave_up := false
		for u: Node3D in units:
			if _flat(u.global_position, goal) > 8.0 or not (u.get("cmd") as Dictionary).is_empty(): arrived = false
			if _flat(u.global_position, goal) > 8.0 and (u.get("cmd") as Dictionary).is_empty(): gave_up = true
		if gave_up and reissues < 2:           # a unit that gave up on a snag mid-way is ordered again, as a player would; a real fault still fails after two tries
			reissues += 1; ctl.call("select", ctl.call("live_units")); ctl.call("order_move", goal)
	if not arrived:
		var far := ""
		for u: Node3D in units: far += " %.1f(%s,%s)" % [_flat(u.global_position, goal), u.get("cmd").get("type", "-"), u.get("dead")]
		for u: Node3D in units:
			if not (u.get("cmd") as Dictionary).is_empty() and u.has_method("route"):
				var wk: Object = u.get("_walk")
				far += " | %s pos=%s dest=%s moving=%s vel=%s avoid=%s walk.done=%s path=%d pi=%d near_t=%.1f stuck=%.1f vault=%s blocked=%.1f" % [u.get("unit_name"), u.global_position, u.get("dest"), u.get("moving"), u.get("velocity"), u.get("avoid"), wk.get("done"), (wk.get("path") as PackedVector3Array).size(), wk.get("pi"), wk.get("_near_t"), wk.get("_stuck"), not (u.get("_vault") as Dictionary).is_empty(), u.get("_blocked")]
		fails.append("rts: move order not reached after 40 s (distances to goal:%s; goal %s, first unit started at %s now %s, nav %s)" % [far, goal, u0_start, u0.global_position, str(m.get("level").get("nav") != null)])
	if _flat(p_start, goal) > 6.0 and _flat(p_start, pl.global_position) < 3.0: fails.append("rts: the player did not move on the order")
	await tree.create_timer(1.5).timeout            # let the squad settle, then nobody stands on a mate
	for i in units.size():
		for j in range(i + 1, units.size()):
			if _flat((units[i] as Node3D).global_position, (units[j] as Node3D).global_position) < 0.45: fails.append("rts: %s and %s stand on top of each other" % [units[i].get("unit_name"), units[j].get("unit_name")])
	# every living zombie gets a marker, whatever its distance (the overlay reads rts.enemy_points(), not what is on screen)
	m.call("spawn_zombies", 80, u0.global_position, 10.0, 60.0)
	var alive := 0
	for z in m.get("zombies"): if is_instance_valid(z) and not (z.get("dead") as bool): alive += 1
	var pts: Array = ctl.call("enemy_points")
	if pts.size() != alive: fails.append("rts: %d zombie markers for %d living zombies" % [pts.size(), alive])
	# fog of war: sight around the squad, nothing far away, memory after leaving, enemies out of sight hidden
	var fog: Node = ctl.get("fog")
	fog.call("update_mask")
	var u0p := (units[0] as Node3D).global_position
	if (fog.call("seen_at", u0p) as float) < 0.9: fails.append("rts fog: the ground under a unit is not in sight")
	var far := u0p + Vector3(150, 0, 0)
	if (fog.call("seen_at", far) as float) > 0.0 or (fog.call("explored_at", far) as bool): fails.append("rts fog: ground 150 m away is already revealed")
	var drawn_out: Array = []
	var fog_was_on: bool = fog.get("on")
	if not fog_was_on: fog.call("enter")                                   # the rule only runs while the fog is on (other systems hide sleeping zombies on their own)
	fog.call("update_mask"); fog.call("_hide_enemies")
	await tree.process_frame; await tree.process_frame
	fog.call("_hide_enemies")                                              # the mask may have been rebuilt in the last frame: apply the rule once more against it
	for z in m.get("zombies"):
		if is_instance_valid(z) and not (z.get("dead") as bool) and (fog.call("seen_at", z.global_position) as float) > 0.5 and (fog.get("_hidden") as Dictionary).has(z): fails.append("rts fog: a zombie in sight is still hidden by the fog")
		elif is_instance_valid(z) and (fog.call("seen_at", z.global_position) as float) <= 0.5 and z.visible: drawn_out.append(z)
	await tree.process_frame                                                # one that woke after the fog ran gets one frame of grace; staying drawn is the fault
	for z in drawn_out:
		if is_instance_valid(z) and z.visible and (fog.call("seen_at", z.global_position) as float) <= 0.5: fails.append("rts fog: a zombie out of sight stays drawn"); break
	if not fog_was_on: fog.call("leave")
	# creative mode: extra squads spawn as selectable members; then remove them again so the rest of the check is unchanged
	var n_before: int = (ctl.get("units") as Array).size()
	ctl.call("spawn_extra_squads", 1)
	var n_after: int = (ctl.get("units") as Array).size()
	if n_after != n_before + 4: fails.append("rts: spawn_extra_squads(1) added %d units, want 4" % (n_after - n_before))
	for k in range(n_after - 2, n_before - 2, -1):                  # the new units sit just before the pilot (last)
		var xu: Node = (ctl.get("units") as Array)[k]
		(m.get("squad") as Array).erase(xu); (ctl.get("units") as Array).erase(xu); xu.queue_free()
	# recruit hook: someone joins, someone leaves; a squad of one (just the player) still takes orders
	var rc_before: int = (ctl.get("units") as Array).size()
	var rec: Node3D = ctl.call("recruit", {"name": "Test Recruit"})
	if (ctl.get("units") as Array).size() != rc_before + 1 or not (m.get("squad") as Array).has(rec): fails.append("rts: recruit() did not add a squad member")
	ctl.call("dismiss", rec)
	await tree.process_frame
	if (ctl.get("units") as Array).size() != rc_before: fails.append("rts: dismiss() did not remove the member")
	ctl.call("select", [ctl.get("pilot")])
	var solo: Array = (ctl.get("preview") as Node).call("compute", (units[0] as Node3D).global_position + Vector3(6, 0, 0), Vector3.ZERO, false)
	if solo.size() != 1: fails.append("rts: a squad of one gets %d spots" % solo.size())
	ctl.call("select", ctl.call("live_units"))
	# order preview: a held right-click shows one ghost per selected unit; commit gives each a move order (facing and cover data on it)
	var prev: Node = ctl.get("preview")
	prev.call("begin", goal)
	await tree.process_frame
	var plan_n := (prev.get("plan") as Array).size()
	if plan_n != 5: fails.append("rts: order preview plans %d spots for 5 units" % plan_n)
	var vis := 0
	for gh in prev.get("_ghosts"): if (gh as Node3D).visible: vis += 1
	if vis != 5: fails.append("rts: %d ghost outlines shown, want 5" % vis)
	prev.call("cancel")
	for gh in prev.get("_ghosts"): if (gh as Node3D).visible: fails.append("rts: ghost outlines stay after cancel")
	if not OS.has_environment("GZ_NOCITY"):         # the city has cars, walls and corners: cover must turn up somewhere near the street
		var found := 0
		var cv: Script = load("res://rts/cover.gd")
		for sp: Vector3 in m.get("level").call("spawn_spots", goal, 12, 5.0, 40.0, 1.0, 3.0):
			found += (cv.call("find", m.get_world_3d(), m.get("level").get("nav"), sp, Vector3(1, 0, 0), 6.0) as Array).size()
		if found == 0: fails.append("rts: no cover spots found near 12 street spots")
	# shooting: a zombie 8 m from a unit, in the open, is fired at
	var shots := [0]
	for u: Node3D in units: (u.get("weapon") as Node).connect("fired", func(_a: Vector3, _b: Vector3, _h: Dictionary) -> void: shots[0] += 1)
	var zs: Array = m.get("zombies")
	for z in zs: if is_instance_valid(z) and z != zv: z.global_position = Vector3(0, -50, 0) + Vector3(randf() * 4.0, 0, 0)     # park the others below the map
	var zspot: Array[Vector3] = m.get("level").call("spawn_spots", u0.global_position, 30, 7.0, 10.0, 1.0, 1.0)
	if zs.is_empty(): fails.append("rts: no zombie for the shooting check"); return fails
	var z0: Node3D = zv
	var sp: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var clear_spot := Vector3.INF
	for cand in zspot:                                  # a spot the squad can see (no wall between): a blocked one would test nothing
		if sp.intersect_ray(PhysicsRayQueryParameters3D.create(u0.global_position + Vector3(0, 1.4, 0), cand + Vector3(0, 1.2, 0), 1)).is_empty(): clear_spot = cand; break
	if clear_spot == Vector3.INF: fails.append("rts: no visible spot 7-10 m from the squad for the shooting check (%d candidates)" % zspot.size()); return fails
	zspot = [clear_spot]
	z0.set("hp", 1.0e9); z0.global_position = zspot[0] + Vector3(0, 0.2, 0)
	await tree.create_timer(5.0).timeout
	if shots[0] < 1: fails.append("rts: no squad member fired at a zombie 7-10 m away in 5 s")
	# attack order: the whole selection (squad and player) goes after a zombie and kills it
	ctl.call("order_hold")
	for u: Node3D in units:
		if (u.get("cmd") as Dictionary).get("type", &"") != &"hold": fails.append("rts: hold order not taken by %s" % u.get("unit_name"))
	z0.set("hp", 3.0)
	ctl.call("order_attack", z0)
	t = 0.0
	while t < 10.0 and not (z0.get("dead") as bool):
		await tree.create_timer(0.5).timeout; t += 0.5
	if not (z0.get("dead") as bool):
		var who := ""
		for u: Node3D in units: who += " %s:%.1fm,tgt=%s,hold=%s,moving=%s,ammo=%s" % [u.get("unit_name"), u.global_position.distance_to(z0.global_position), u.get("tgt") == z0, u.get("hold_fire"), u.get("moving"), u.get("weapon").get("ammo")]
		fails.append("rts: attack order did not kill the zombie in 10 s (zombie %s hp %.0f shots %d |%s)" % [z0.global_position, z0.get("hp"), shots[0], who])
	# stealth: slower and quiet, ranged units hold fire, a takedown order kills a zombie with no shot fired
	ctl.call("select", ctl.call("live_units"))
	ctl.call("set_stance", &"stealth")
	if not ctl.call("all_stealth"): fails.append("rts: stealth stance not applied to the selection")
	if (u0.get("speed_mult") as float) >= 1.0 or not (u0.get("hold_fire") as bool): fails.append("rts: stealth does not slow the unit and hold its fire")
	m.call("spawn_zombies", 1, u0.global_position, 6.0, 9.0)
	var zt: Node3D = (m.get("zombies") as Array).back()
	var nav: Node = m.get("level").get("nav")
	var tw := _open_walk(m, u0.global_position)                         # the zombie stands at the end of a clear 8 m walk from the unit
	if tw.is_empty(): fails.append("rts: no open walk for the takedown check")
	else:
		u0.global_position = tw[0] + Vector3(0, 0.2, 0); zt.global_position = tw[1] + Vector3(0, 0.2, 0)
		for uu in units: if uu != u0 and uu != ctl.get("pilot"): (uu as Node3D).global_position = tw[0] + Vector3(randf_range(-1.5, 1.5), 0.2, randf_range(-1.5, 1.5))      # the others stand with it, not nearer the zombie
		await tree.process_frame
	zt.set("hp", 3.0); zt.set_physics_process(false)                      # stands still: the test is about the order, not zombie AI
	var shots_before: int = shots[0]
	ctl.call("order_takedown", zt)
	t = 0.0
	while t < 20.0 and not (zt.get("dead") as bool):
		await tree.create_timer(0.5).timeout; t += 0.5
	if not (zt.get("dead") as bool):
		var info := ""
		for u: Node3D in units: info += " %s:%.1f:%s" % [u.get("unit_name"), u.global_position.distance_to(zt.global_position), (u.get("cmd") as Dictionary).get("type", "-")]
		for u: Node3D in units:
			if (u.get("cmd") as Dictionary).get("type", &"") == &"takedown":
				var wk: Object = u.get("_walk")
				info += " | %s moving=%s vel=%.1f walk.done=%s path=%d pi=%d vault=%s lock=%s stance=%s nav=%s zombie=%s ztier_solid=%s" % [u.get("unit_name"), u.get("moving"), (u.get("velocity") as Vector3).length(), wk.get("done"), (wk.get("path") as PackedVector3Array).size(), wk.get("pi"), not (u.get("_vault") as Dictionary).is_empty(), u.get("action_lock"), u.get("stance"), nav.get("ready_to_use"), zt.global_position, zt.get("_solid")]
		fails.append("rts: takedown order did not kill the zombie in 20 s (%s)" % info)
	if shots[0] != shots_before: fails.append("rts: stealth takedown made %d gunshots" % (shots[0] - shots_before))
	ctl.call("set_stance", &"defensive")
	# vault: a 0.9 m barrier 60 m wide lies across a clear 8 m walk that the nav mesh knows nothing about. Walking round is
	# impossible inside the time limit, so the unit must hop over it. Deterministic: a fixed straight walk on open ground.
	var vu: Node3D = units[1]
	var vnav: Node = m.get("level").get("nav")
	var vsp: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	if not ((load("res://rts/cover_map.gd") as GDScript).get("baked") as bool): ctl.call("bake_cover")      # the walk search below keeps the cover test's wall away from real obstacles
	var vstart := Vector3.INF; var vdest := Vector3.INF
	for cand in m.get("level").call("spawn_spots", (units[0] as Node3D).global_position, 30, 4.0, 40.0, 1.5, 4.0):
		for k in 8:
			var dirv := Vector3(cos(TAU * k / 8.0), 0.0, sin(TAU * k / 8.0))
			var vfar: Vector3 = cand + dirv * 8.0
			var onf: Vector3 = vnav.call("snap", vfar)
			var ons: Vector3 = vnav.call("snap", cand)
			var omid: Vector3 = vnav.call("snap", (cand + vfar) * 0.5)
			if Vector2(onf.x - vfar.x, onf.z - vfar.z).length() > 0.5 or absf(onf.y - ons.y) > 0.08 or absf(omid.y - ons.y) > 0.08: continue      # flat ground: no curbs for the probe to trip on
			if not vsp.intersect_ray(PhysicsRayQueryParameters3D.create(cand + Vector3(0, 0.5, 0), vfar + Vector3(0, 0.5, 0), 1)).is_empty(): continue
			if not vsp.intersect_ray(PhysicsRayQueryParameters3D.create(cand + Vector3(0, 1.5, 0), vfar + Vector3(0, 1.5, 0), 1)).is_empty(): continue
			var clr := PhysicsShapeQueryParameters3D.new(); var csph := CylinderShape3D.new(); csph.radius = 4.5; csph.height = 1.6; clr.shape = csph; clr.collision_mask = 1
			clr.transform = Transform3D(Basis(), vfar + Vector3(0, 1.9, 0))                 # the cover check later puts a wall at vfar: nothing else of the city may stand near it
			if not vsp.intersect_shape(clr, 1).is_empty(): continue
			var crowded := false                                                         # no other cover spot near the test wall, so the check is about the wall
			for cdir: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
				if not (load("res://rts/cover_map.gd") as GDScript).call("query", vfar, cdir, 3.5).is_empty(): crowded = true
			if crowded: continue
			vstart = cand; vdest = vfar; break
		if vstart != Vector3.INF: break
	if vstart == Vector3.INF: fails.append("rts: no open 8 m walk found for the vault check")
	else:
		var vmid := (vstart + vdest) * 0.5
		var wcen := Vector3(vmid.x, vstart.y + 0.45, vmid.z)
		var wallbody: StaticBody3D = null
		var wray_q := PhysicsRayQueryParameters3D.create(vstart + Vector3(0, 0.45, 0), vdest + Vector3(0, 0.45, 0), 1, [vu.get_rid()])
		for attempt in 4:      # the body gets its final place BEFORE it enters the tree, and the check waits until a ray really hits it (a body that was moved after creation was sometimes missing from queries in the city: the flaky 'did not vault')
			if is_instance_valid(wallbody): wallbody.free()
			wallbody = StaticBody3D.new(); var wcs := CollisionShape3D.new(); var wbx := BoxShape3D.new(); wbx.size = Vector3(60.0, 0.9, 0.5)
			wcs.shape = wbx; wallbody.add_child(wcs); wallbody.collision_layer = 1
			wallbody.transform = Transform3D(Basis.looking_at(vdest - vstart, Vector3.UP), wcen)      # long side across the walk
			m.add_child(wallbody)
			var seen := false
			for _i in 90:
				await tree.physics_frame
				if not vsp.intersect_ray(wray_q).is_empty(): seen = true; break
			if seen: break
			if attempt == 3: fails.append("rts: the vault wall never showed up in physics queries (4 tries)")
		for z in m.get("zombies"): if is_instance_valid(z): z.global_position = Vector3(0, -50, 0)
		vu.global_position = vstart + Vector3(0, 0.2, 0)
		await tree.create_timer(0.3).timeout
		ctl.call("select", [vu])
		vu.call("order", Cmd.move(vdest, false))      # straight to the goal: the order preview would stop the spot short of the unseen wall
		var saw_vault := false
		t = 0.0
		var reissue := 0.0
		var _vtrace := ""; var _vmin := 99.0
		while t < 30.0:
			await tree.create_timer(0.05).timeout; t += 0.05; reissue += 0.05
			_vmin = minf(_vmin, _flat(vu.global_position, vdest))
			if int(t * 20.0) % 10 == 0 and _vtrace.length() < 600: _vtrace += "%.1f:%.1f,%.2f,%s,%.1f " % [t, _flat(vu.global_position, vdest), vu.global_position.y, vu.get("moving"), vu.get("_blocked")]      # 0.05 s: a quick hop can start and end inside a 0.25 s poll (the flaky 'did not vault')
			if not (vu.get("_vault") as Dictionary).is_empty(): saw_vault = true
			if saw_vault and (vu.get("_vault") as Dictionary).is_empty(): break
			if (vu.get("cmd") as Dictionary).is_empty() and not saw_vault and reissue > 2.0:      # it gave up against the wall before the hop fired: order again
				reissue = 0.0; ctl.call("select", [vu]); vu.call("order", Cmd.move(vdest, false))      # straight to the goal: the order preview would stop the spot short of the unseen wall
		await tree.create_timer(1.0).timeout
		if not saw_vault:
			var vprobe: Dictionary = (load("res://player/vault.gd") as GDScript).call("probe", vu, (vdest - vu.global_position).normalized())
			var wray := vsp.intersect_ray(PhysicsRayQueryParameters3D.create(vstart + Vector3(0, 0.45, 0), vdest + Vector3(0, 0.45, 0), 1, [vu.get_rid()]))      # is the wall really in the physics world?
			fails.append("rts: wallbody valid %s intree %s pos %s mid %s space_ok %s layer %s; wall_hit %s min_dist %.2f trace %s" % [is_instance_valid(wallbody), is_instance_valid(wallbody) and wallbody.is_inside_tree(), wallbody.global_position if is_instance_valid(wallbody) else Vector3.ZERO, vmid, is_instance_valid(wallbody) and PhysicsServer3D.body_get_space(wallbody.get_rid()) == m.get_world_3d().space, wallbody.collision_layer if is_instance_valid(wallbody) else -1, not wray.is_empty(), _vmin, _vtrace.substr(0, 200)])
			fails.append("rts: a unit blocked by a 0.9 m barrier did not vault (at %s, dest %s, probe %s, blocked %.1f, moving %s, vel %s, floor %s)" % [vu.global_position, vdest, "empty" if vprobe.is_empty() else "ok", vu.get("_blocked"), vu.get("moving"), vu.get("velocity"), (vu as CharacterBody3D).is_on_floor()])
		elif _flat(vu.global_position, vdest) > 5.0: fails.append("rts: the unit vaulted but ended %.1f m short of its goal" % _flat(vu.global_position, vdest))
		wallbody.queue_free()
		# a nav link across a barrier: a unit at one end whose next waypoint is the other end gets a hop onto that far end
		var lnav: Node = m.get("level").get("nav")
		var lk_a: Vector3 = vstart.lerp(vdest, 0.45); var lk_b: Vector3 = vstart.lerp(vdest, 0.55)
		(lnav.get("links") as Array).append({"a": lk_a, "b": lk_b, "cls": "vault"})
		vu.global_position = lk_a + Vector3(0, 0.1, 0); vu.set("dest", lk_b)
		var hop: Dictionary = vu.call("_link_hop")
		if hop.is_empty() or (hop.land as Vector3).distance_to(lk_b) > 0.1: fails.append("rts: a unit at a nav link end heading for the other end got no hop")
		(lnav.get("links") as Array).pop_back()
	# ledge: a 0.43 m kerb is above a unit's step (0.4) and below the vault range (0.45): it used to wedge a unit for good
	if vstart != Vector3.INF:
		var ledge := StaticBody3D.new(); var lcs := CollisionShape3D.new(); var lbx := BoxShape3D.new(); lbx.size = Vector3(60.0, 0.43, 0.6)
		lcs.shape = lbx; ledge.add_child(lcs); m.add_child(ledge); ledge.collision_layer = 1
		var lmid := (vstart + vdest) * 0.5
		ledge.global_position = Vector3(lmid.x, vstart.y + 0.215, lmid.z)
		ledge.look_at(Vector3(vdest.x, ledge.global_position.y, vdest.z))
		for z in m.get("zombies"): if is_instance_valid(z): z.global_position = Vector3(0, -50, 0)
		vu.global_position = vstart + Vector3(0, 0.2, 0)
		for _i in 4: await tree.physics_frame                  # let the new static body register with the physics server
		await tree.create_timer(0.3).timeout
		ctl.call("select", [vu])
		vu.call("order", Cmd.move(vdest, false))      # straight to the goal: the order preview would stop the spot short of the unseen wall
		t = 0.0
		while t < 20.0 and (_flat(vu.global_position, vdest) > 3.0 or not (vu.get("cmd") as Dictionary).is_empty()):
			await tree.create_timer(0.25).timeout; t += 0.25
		if _flat(vu.global_position, vdest) > 3.0: fails.append("rts: a unit wedged against a 0.43 m kerb (%.1f m short of its goal)" % _flat(vu.global_position, vdest))
		ledge.queue_free()
	# line move (R6): 3 units, a simulated drag press -> release; spots evenly spaced on the line, ends at press and release
	if vstart != Vector3.INF:
		for z in m.get("zombies"): if is_instance_valid(z): z.global_position = Vector3(0, -50, 0)
		ctl.call("select", [units[0], units[1], units[2]])
		var pv: Node = ctl.get("preview")
		pv.call("begin", vstart, false)                                  # cover snapping off: the ends must land exactly
		pv.call("update", 1.0, vdest)
		var lp: Array = pv.get("plan")
		if not (pv.get("line_mode") as bool) or lp.size() != 3: fails.append("rts: a drag with 3 units selected did not make a line plan (%d spots)" % lp.size())
		else:
			var spots_l: Array[Vector3] = []
			for e: Dictionary in lp: spots_l.append(e.pos as Vector3)
			spots_l.sort_custom(func(a: Vector3, b: Vector3) -> bool: return (a - vstart).dot(vdest - vstart) < (b - vstart).dot(vdest - vstart))
			if spots_l[0].distance_to(vstart) > 0.05 or spots_l[2].distance_to(vdest) > 0.05: fails.append("rts: line ends are not at the press and release points")
			if absf(spots_l[0].distance_to(spots_l[1]) - spots_l[1].distance_to(spots_l[2])) > 0.05: fails.append("rts: line spots are not evenly spaced")
			if spots_l[1].distance_to(vstart.lerp(vdest, 0.5)) > 0.05: fails.append("rts: the middle unit is not midway along the line")
			# the ghosts ease toward a moved line instead of snapping: one frame moves them part of the way, half a second all of it
			var gh0: Node3D = (pv.get("_ghosts") as Array)[0]
			var before_e: Vector3 = gh0.global_position
			pv.call("update", 1.0, vdest + (vdest - vstart).rotated(Vector3.UP, PI * 0.5).normalized() * 3.0)
			var tgt_e: Vector3 = (pv.get("_gt_pos") as Array)[0]
			var full_e := before_e.distance_to(tgt_e)
			pv.call("tick", 1.0 / 60.0)
			var step_e := before_e.distance_to(gh0.global_position)
			if full_e > 0.5 and (step_e <= 0.0 or step_e > full_e * 0.5): fails.append("rts: ghosts snapped instead of easing (moved %.2f of %.2f m in one frame)" % [step_e, full_e])
			pv.call("tick", 0.6)
			if gh0.global_position.distance_to(tgt_e) > 0.08: fails.append("rts: ghosts did not settle on their spots (%.2f m off)" % gh0.global_position.distance_to(tgt_e))
			pv.call("update", 1.0, vdest)
			(pv.get("_ghosts") as Array)[0].global_position = (pv.get("_gt_pos") as Array)[0]
			pv.call("commit", false)
			for i in 3:
				var cm: Dictionary = (([units[0], units[1], units[2]][i] as Node).get("cmd") as Dictionary)
				if cm.get("type", &"") != &"move": fails.append("rts: a line order did not give a move order"); break
		pv.call("cancel")
		# freehand curve: units spread by arc length along a drawn half circle
		ctl.call("select", [units[0], units[1], units[2]])
		pv.call("begin", vstart, false)
		var cc := vstart.lerp(vdest, 0.5); var ax := (vdest - vstart).normalized(); var ay := Vector3(-ax.z, 0, ax.x)
		var hr := vstart.distance_to(vdest) * 0.5
		for k in 1:                                                       # (one pass; kept as a loop so the arc is easy to resample)
			for step in range(0, 25):
				var ang := PI * step / 24.0
				pv.call("sample", cc - ax * cos(ang) * hr + ay * sin(ang) * hr)
		pv.call("update", 1.0, vdest)
		var cp: Array = pv.get("plan")
		var cv: PackedVector3Array = pv.get("curve")
		if cp.size() != 3 or cv.size() < 10: fails.append("rts: a drawn curve did not make a 3-spot plan (%d spots, %d samples)" % [cp.size(), cv.size()])
		else:
			var sp3: Array[Vector3] = []
			for e: Dictionary in cp: sp3.append(e.pos as Vector3)
			sp3.sort_custom(func(a: Vector3, b: Vector3) -> bool: return (a - vstart).dot(vdest - vstart) < (b - vstart).dot(vdest - vstart))
			var mid_off := absf((sp3[1] - vstart).cross(vdest - vstart).y) / maxf(vstart.distance_to(vdest), 0.1)
			var by_pos: Array = cp.duplicate()                               # all-round security: the ends watch along the line, the middle watches across it
			by_pos.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return ((a.pos as Vector3) - vstart).dot(vdest - vstart) < ((b.pos as Vector3) - vstart).dot(vdest - vstart))
			var fa: Vector3 = (by_pos[0].face as Vector3).normalized(); var fc: Vector3 = (by_pos[2].face as Vector3).normalized(); var fm: Vector3 = (by_pos[1].face as Vector3).normalized()
			var t0 := (cv[0] - cv[1]).normalized(); var t1 := (cv[cv.size() - 1] - cv[cv.size() - 2]).normalized()      # outward along the line at each end
			if fa.dot(t0) < 0.9 or fc.dot(t1) < 0.9: fails.append("rts: the ends of a line do not watch outward along it")
			if absf(fm.dot((vdest - vstart).normalized())) > 0.6: fails.append("rts: the middle of a line does not watch across it")
			if mid_off < hr * 0.5: fails.append("rts: the middle unit stands on the chord (%.1f m off), not on the drawn arc" % mid_off)
			if sp3[0].distance_to(vstart) > 0.6 or sp3[2].distance_to(vdest) > 0.6: fails.append("rts: the ends of the drawn curve are not at its first and last point")
			if absf(sp3[0].distance_to(sp3[1]) - sp3[1].distance_to(sp3[2])) > hr * 0.25: fails.append("rts: spots on a symmetric arc are not evenly spaced")
		pv.call("cancel")
		# a short drag is still a plain click: no line
		pv.call("begin", vstart); pv.call("update", 1.0, vstart + (vdest - vstart).normalized() * 1.0)
		if pv.get("line_mode") as bool: fails.append("rts: a 1 m drag became a line")
		pv.call("cancel")
	# cover by default: a 1.2 m wall in the way of a move order. A click beside it puts a unit hugging the wall, crouched, the ghost is a
	# flat silhouette (not a cylinder) and a shorter one for the crouch; with cover off (Alt) the spot stays where it was.
	if vstart != Vector3.INF:
		var cw := StaticBody3D.new(); var ccs := CollisionShape3D.new(); var cbx := BoxShape3D.new(); cbx.size = Vector3(10.0, 1.2, 0.4)
		ccs.shape = cbx; cw.add_child(ccs); m.add_child(cw); cw.collision_layer = 1
		var cwp := vdest + Vector3(0, 0.6, 0)
		cw.global_position = cwp
		cw.look_at(Vector3(vstart.x, cwp.y, vstart.z))                             # the wall's long side faces the squad's side
		(load("res://rts/cover_map.gd") as GDScript).call("add_body", cw)         # runtime bodies join the baked cover map
		for _i in 4: await tree.physics_frame                                       # the wall must be in the physics server before any ray or shape query
		await tree.process_frame
		(units[0] as Node3D).global_position = vstart + Vector3(0, 0.2, 0)         # the squad comes from the near side, so the wall lies ahead of it
		for _i in 2: await tree.physics_frame
		for zz in m.get("zombies"):                                                 # the threat lies beyond the wall: one zombie stands on its far side
			if is_instance_valid(zz): (zz as Node3D).global_position = vdest + (vdest - vstart).normalized() * 14.0 + Vector3(0, 0.3, 0); break
		ctl.call("select", [units[0]])
		var pv2: Node = ctl.get("preview")
		var click := vdest + (vstart - vdest).normalized() * 1.5                 # 1.5 m on the near side of the wall; the squad comes from vstart's side
		pv2.call("begin", click, true)
		var pl2: Array = pv2.get("plan")
		if pl2.is_empty() or not (pl2[0].cover as bool): fails.append("rts: a click 1.5 m from a wall did not take cover by default (%d candidates, plan %d, click %s wall %s start %s)" % [(pv2.get("cands") as Array).size(), pl2.size(), click, vdest, vstart])
		else:
			var cd := absf(((pl2[0].pos as Vector3) - vdest).dot((vstart - vdest).normalized()))          # distance from the wall's centre plane (spots sit every ~1.4 m along the face)
			if cd > 1.1: fails.append("rts: the cover spot is %.2f m from the wall, not hugging it (spot %s wall %s click %s, %d candidates)" % [cd, pl2[0].pos, vdest, click, (pv2.get("cands") as Array).size()])
			var gh0: Node3D = (pv2.get("_ghosts") as Array)[0]
			var ghost_script: GDScript = load("res://rts/ghost.gd")
			var gm: Mesh = (gh0 as MeshInstance3D).mesh
			if gm == null or gm.get_surface_count() == 0: fails.append("rts: the ghost has no body mesh")
			elif gm != ghost_script.call("mesh_for", &"crouch"): fails.append("rts: the ghost behind low cover is not the crouched body")
			if (gh0 as MeshInstance3D).material_override != ghost_script.call("material"): fails.append("rts: ghosts do not share one material")
			print("RTS ghost poses: baked from clips %d; heights stand %.2f crouch %.2f peek %.2f" % [ghost_script.get("baked_from_clips"), (ghost_script.call("mesh_for", &"stand") as Mesh).get_aabb().size.y, (ghost_script.call("mesh_for", &"crouch") as Mesh).get_aabb().size.y, (ghost_script.call("mesh_for", &"peek_l") as Mesh).get_aabb().size.y])
			if (ghost_script.call("mesh_for", &"crouch") as Mesh).get_aabb().size.y > (ghost_script.call("mesh_for", &"stand") as Mesh).get_aabb().size.y - 0.25 or (ghost_script.call("mesh_for", &"stand") as Mesh).get_aabb().size.y < 1.6: fails.append("rts: ghost body heights are wrong (stand %.2f, crouch %.2f)" % [(ghost_script.call("mesh_for", &"stand") as Mesh).get_aabb().size.y, (ghost_script.call("mesh_for", &"crouch") as Mesh).get_aabb().size.y])
			var pk_l: StringName = ghost_script.call("pose_of", true, &"high", -1.0)
			if pk_l != &"peek_l": fails.append("rts: a corner on the left does not give the left peek pose")
		pv2.call("cancel")
		pv2.call("begin", click, false)
		var pl3: Array = pv2.get("plan")
		if not pl3.is_empty() and (pl3[0].cover as bool): fails.append("rts: cover snapping stays on with it switched off")
		pv2.call("cancel")
		cw.queue_free()
	# roofs: a unit inside a building makes its roof fade (within 1 s); out again, the roof is back
	if not OS.has_environment("GZ_NOCITY"):
		var rf: Node = ctl.get("roofs")
		rf.call("_build_index")
		var idx: Array = rf.get("_index")
		if idx.is_empty(): fails.append("rts: no roofed buildings indexed")
		else:
			var e: Dictionary = idx[idx.size() / 2]
			var box: AABB = e.box
			var ru: Node3D = units[1]
			ru.set_physics_process(false)
			ru.global_position = Vector3(box.get_center().x, box.position.y + 0.6, box.get_center().z)
			await tree.create_timer(1.2).timeout
			var parts: Array = e.parts
			var roof_part: Dictionary = parts[parts.size() - 1] if not parts.is_empty() else {}
			if roof_part.is_empty() or (roof_part.alpha as float) > 0.2: fails.append("rts: a unit inside %s did not fade the roof (%s)" % [e.node.name, "no parts" if roof_part.is_empty() else "alpha %.2f" % (roof_part.alpha as float)])
			elif parts.size() > 1 and (parts[0].alpha as float) < 0.95: fails.append("rts: the ground floor faded with the unit standing on it")
			ru.global_position = Vector3(box.end.x + 12.0, 0.3, box.end.z + 12.0)
			await tree.create_timer(1.2).timeout
			for pt: Dictionary in parts:
				if (pt.alpha as float) < 0.95: fails.append("rts: a floor did not come back after the unit left (alpha %.2f)" % (pt.alpha as float)); break
			ru.set_physics_process(true)
	# building orders (city only: the flat level has no rooms): a squad given "barricade" clears, loots and boards up a small building
	if not OS.has_environment("GZ_NOCITY"):
		var bl: Object = ctl.get("buildings")
		if not (bl.call("ready", m.get("level")) as bool): fails.append("rts: building data not available")
		else:
			var pick_name := ""; var pick_n := 99
			for bn: String in bl.call("names"):
				var rn := ((bl.call("get_building", bn) as Dictionary).rooms as Array).size()
				var sweep_o: Object = m.get("level").get("sweep")
				var has_cont := sweep_o == null                       # with World's sweep data the test building must hold a real container
				if sweep_o != null:
					rn = 0
					for sr: Dictionary in sweep_o.call("rooms", bn):
						rn += 1                                       # the job walks World's sweep rooms, so those are what the size means
						if not (sr.containers as Array).is_empty(): has_cont = true
				if has_cont and rn >= 2 and rn < pick_n: pick_n = rn; pick_name = bn
			if pick_name == "": fails.append("rts: no building with 2+ walkable rooms")
			else:
				var bdata: Dictionary = bl.call("get_building", pick_name)
				var door_spot: Vector3 = (bdata.rooms as Array)[0].pos
				var k := 0
				for u: Node3D in units:                                 # stand the squad in the first room (the test is the work, not the walk there)
					if u == ctl.get("pilot"): continue
					u.global_position = door_spot + Vector3(k * 0.8, 0.3, 0); k += 1
				await tree.process_frame
				for z in m.get("zombies"): if is_instance_valid(z): z.global_position = Vector3(0, -50, 0)
				ctl.call("select", ctl.call("live_units"))
				var planks_before := (ctl.get("planks") as Array).size()
				var loot_before := (ctl.get("loot_log") as Array).size()
				ctl.call("order_building", pick_name, &"outpost")
				var job: Object = ctl.get("_job")
				if job == null: fails.append("rts: the building order made no job")
				else:
					t = 0.0
					while t < 150.0 and ctl.call("job_active"):
						await tree.create_timer(0.5).timeout; t += 0.5
						for z in m.get("zombies"): if is_instance_valid(z): z.global_position = Vector3(0, -50, 0)      # the street population keeps spawning round the squad; a fight pauses the job by design and this check is about the work
					var st: Dictionary = (ctl.get("building_state") as Dictionary).get(pick_name, {})
					if not st.get("barricaded", false): fails.append("rts: barricade job on %s (%d rooms) did not finish in 150 s (phase %s, room %d)%s" % [pick_name, pick_n, job.get("_phase"), job.get("_i"), _job_dbg(job)])
					var ro: Array = job.get("room_order")
					var planned: Array = job.get("rooms")
					if ro.size() != planned.size(): fails.append("rts: %d of %d rooms were cleared" % [ro.size(), planned.size()])
					else:
						for ri in ro.size():
							if (ro[ri] as Vector3) != (planned[ri] as Vector3): fails.append("rts: rooms were not cleared in the planned order"); break
					if (job.get("searched") as Array).is_empty() or (ctl.get("loot_log") as Array).size() <= loot_before: fails.append("rts: no container was searched")
					for slot_key in (job.get("slot_stage") as Dictionary):
						if (job.get("slot_stage") as Dictionary)[slot_key] != 2: fails.append("rts: a window slot was left half planked"); break
					if (ctl.get("planks") as Array).size() <= planks_before: fails.append("rts: barricade put up no planks")
					var ops: Dictionary = ctl.get("outposts")
					if not ops.has(pick_name) or (ops[pick_name].level as int) != 1 or not is_instance_valid(ops[pick_name].node): fails.append("rts: the outpost job did not claim %s" % pick_name)
					else:
						ctl.call("order_building", pick_name, &"outpost")                      # ordered again: an upgrade, no new job
						if (ops[pick_name].level as int) != 2: fails.append("rts: ordering an outpost again did not upgrade it")
						for _u in 12: ctl.call("order_building", pick_name, &"outpost")
						if (ops[pick_name].level as int) != 10: fails.append("rts: outpost level is not capped at 10 (%d)" % (ops[pick_name].level as int))
						# save/load round trip through real JSON: the claim, its level and the building's state survive
						var saved: Dictionary = JSON.parse_string(JSON.stringify(ctl.call("to_data")))
						ctl.call("from_data", {})
						if not (ctl.get("outposts") as Dictionary).is_empty(): fails.append("rts: loading an empty state kept the old outposts")
						ctl.call("from_data", saved)
						var ops2: Dictionary = ctl.get("outposts")
						if not ops2.has(pick_name) or (ops2[pick_name].level as int) != 10 or (ops2[pick_name].pos as Vector3).distance_to(ops[pick_name].pos) > 0.05: fails.append("rts: the outpost did not survive a save/load round trip")
						elif not ((ctl.get("building_state") as Dictionary).get(pick_name, {}) as Dictionary).get("barricaded", false): fails.append("rts: the building state did not survive a save/load round trip")
					var inv: Object = m.get("player_inv")
					if m.get("level").get("containers") != null:
						var any_state := false
						for lg: Dictionary in (ctl.get("loot_log") as Array): if lg.has("container") and m.get("level").get("containers").call("state_of", lg.container) != "closed": any_state = true
						if not any_state: fails.append("rts: no real container was marked searched")
					elif inv != null and (inv.get("slots") as Array).is_empty(): fails.append("rts: looting gave no items to the inventory")
				if ctl.call("building_at", door_spot) != pick_name: fails.append("rts: a click on a room does not pick its building")
	# live tuning: a changed rts.tres value reaches the running game through data_reload.reloaded (fog grid depends on fog_cell)
	var dr: Node = m.get("data_reload")
	if dr == null: fails.append("rts: main has no data_reload")
	else:
		var st_res: Resource = ctl.get("stats"); var fg: Object = ctl.get("fog")
		var cell0: float = st_res.get("fog_cell"); var w0: int = fg.get("w")
		st_res.set("fog_cell", cell0 * 2.0); dr.emit_signal("reloaded", ["res://rts/rts.tres"])
		if (fg.get("w") as int) >= w0: fails.append("rts: a reload of rts.tres did not rebuild the fog grid (%d -> %d)" % [w0, fg.get("w")])
		st_res.set("fog_cell", cell0); dr.emit_signal("reloaded", ["res://rts/rts.tres"])
		if (fg.get("w") as int) != w0: fails.append("rts: restoring fog_cell did not restore the grid")
	# horde in the RTS view (user complaints: skipping zombies, no red dots): 150 zombies around the squad with the fog on. Every zombie in
	# sight or drawn has a red dot, and none jumps more than JUMP_MAX metres between two frames; the frame time is reported for the Zombies thread.
	if not OS.has_environment("GZ_NOCITY"):
		var hz_fog_on: bool = fog.get("on")
		if not hz_fog_on: fog.call("enter")
		var hz_before: int = (m.get("zombies") as Array).size()
		m.call("spawn_zombies", 150, u0.global_position, 10.0, 45.0)
		t = 0.0
		while t < 12.0 and (m.get("zombies") as Array).size() < hz_before + 120:      # a big batch is built a few per frame
			await tree.create_timer(0.25).timeout; t += 0.25
		var hprev := {}; var worst := 0.0; var worst_id := ""; var ft_sum := 0.0; var ft_max := 0.0; var frames := 0
		var last_us := Time.get_ticks_usec()
		for hf in 240:
			await tree.process_frame
			var now_us := Time.get_ticks_usec(); var ft := (now_us - last_us) / 1000.0; last_us = now_us
			if hf > 5: ft_sum += ft; ft_max = maxf(ft_max, ft); frames += 1
			for z in m.get("zombies"):
				if not is_instance_valid(z) or (z.get("dead") as bool): continue
				var zp: Vector3 = (z as Node3D).global_position
				if hprev.has(z):
					var d := Vector2(zp.x - (hprev[z] as Vector3).x, zp.z - (hprev[z] as Vector3).z).length()
					if d > worst: worst = d; worst_id = str(z.name)
				hprev[z] = zp
		print("RTS HORDE: zombies %d, frame mean %.1f ms max %.1f ms (headless), biggest single-frame move %.2f m (%s)" % [(m.get("zombies") as Array).size(), ft_sum / maxf(frames, 1), ft_max, worst, worst_id])
		if worst > 2.0: fails.append("rts horde: a zombie moved %.2f m in one frame (%s): it is skipping" % [worst, worst_id])
		ctl.call("_marker_points")
		var dots: Array = ctl.call("_marker_points")
		var missing := 0
		for z in m.get("zombies"):
			if not is_instance_valid(z) or (z.get("dead") as bool): continue
			var zp2: Vector3 = (z as Node3D).global_position
			if (fog.call("seen_at", zp2) as float) > 0.5 or (z as Node3D).is_visible_in_tree():
				var has := false
				for dp: Vector3 in dots: if dp.distance_to(zp2) < 0.5: has = true; break
				if not has: missing += 1
		if missing > 0: fails.append("rts horde: %d zombies in sight or drawn have no red dot" % missing)
		if not hz_fog_on: fog.call("leave")
	# drag-to-build (sandbag wall): a simulated drag shows a ghost with the exact cost, release sends the squad to lay the bags, the wall gets
	# merged colliders on layer 1 (a ray along the squad's side sees it), cover class, health per segment
	var bw := _open_walk(m, (units[0] as Node3D).global_position, 8.0)
	if bw.is_empty(): fails.append("rts: no open walk for the sandbag wall check")
	else:
		var lo: Node = ctl.get("line_order")
		ctl.call("grant_sandbags")
		var inv_b: Object = m.get("player_inv")
		var sb_before: int = inv_b.call("count", "sandbag")
		if sb_before < 20: fails.append("rts: no sandbag stock for building (%d)" % sb_before)
		for bz in m.get("zombies"): if is_instance_valid(bz): bz.global_position = Vector3(0, -50, 0)
		var builders: Array[Node3D] = []
		for bu: Node3D in units: if bu != ctl.get("pilot") and builders.size() < 3: builders.append(bu)
		for bi in builders.size(): builders[bi].global_position = bw[0] + Vector3(0.0, 0.3, 1.0 + bi * 0.9)
		await tree.process_frame
		ctl.call("select", builders)
		var a3: Vector3 = bw[0]; var b3: Vector3 = bw[0].lerp(bw[1], 0.3)                      # about 2.4 m: short, so the builders finish quickly (a bag takes a few seconds)
		var gsp: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
		var grounded := func(p: Vector3) -> Vector3:                       # what ground_under gives the real drag: the physics surface, not the navmesh height
			var h := gsp.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 2.0, 0), p + Vector3(0, -2.0, 0), 1))
			return h.position if not h.is_empty() else p
		lo.call("begin", grounded.call(a3 + Vector3(0, 0.0, -1.5)))
		var steps := 10
		for si in steps + 1: lo.call("update", grounded.call((a3 + Vector3(0, 0.0, -1.5)).lerp(b3 + Vector3(0, 0.0, -1.5), si / float(steps))))
		var ghost_res: Dictionary = lo.get("result")
		if ResourceLoader.exists("res://editor/line_build.gd") and (load("res://rts/line_gen.gd") as GDScript).call("real") == null: fails.append("rts: the real line generator exists but the adapter does not use it")
		if ghost_res.is_empty() or (ghost_res.count as int) < 8: fails.append("rts: dragging a line produced no ghost bags (%s)" % str(ghost_res.get("count", 0)))
		else:
			if (ghost_res.cost.sandbag as int) != (ghost_res.count as int): fails.append("rts: the line cost does not match its bag count")
			var data: Dictionary = lo.call("confirm")
			var lj: Object = ctl.call("order_line", data)
			if lj == null: fails.append("rts: confirming a drawn line made no build job")
			else:
				t = 0.0
				while t < 300.0 and not (lj.get("done") as bool):
					await tree.create_timer(0.5).timeout; t += 0.5
				var total: int = ghost_res.count
				if (lj.get("placed_count") as int) != total: fails.append("rts: builders placed %d of %d bags in 300 s (assign %s, units %d, inv sandbags %d, first builder cmd %s at %s, first bag %s)" % [lj.get("placed_count"), total, lj.get("_assign").values(), (lj.get("units") as Array).size(), inv_b.call("count", "sandbag"), builders[0].get("cmd"), builders[0].global_position, (ghost_res.bags as Array)[0].origin])
				if (inv_b.call("count", "sandbag") as int) != sb_before - (lj.get("placed_count") as int): fails.append("rts: the bags were not paid for from the inventory (%d before, %d now, %d placed)" % [sb_before, inv_b.call("count", "sandbag"), lj.get("placed_count")])
				await tree.physics_frame; await tree.physics_frame                  # the last collider was added this frame
				var wsp: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
				var mid_pt: Vector3 = (ghost_res.colliders as Array)[0].center
				var cyaw: float = (ghost_res.colliders as Array)[0].yaw
				var side: Vector3 = Vector3(sin(cyaw), 0, cos(cyaw)) * 3.0             # across the wall, whichever way it runs
				var ray := wsp.intersect_ray(PhysicsRayQueryParameters3D.create(mid_pt - side + Vector3(0, 0.1, 0), mid_pt + side + Vector3(0, 0.1, 0), 1))
				var rtry := 0
				while ray.is_empty() and rtry < 10:                                  # a loaded machine can be slow to register new bodies
					rtry += 1; await tree.create_timer(0.5).timeout
					ray = wsp.intersect_ray(PhysicsRayQueryParameters3D.create(mid_pt - side + Vector3(0, 0.1, 0), mid_pt + side + Vector3(0, 0.1, 0), 1))
				if ray.is_empty(): fails.append("rts: the finished wall has no collision (center %s size %s yaw %.2f, body shapes %d, seg_left %s, body at %s layer %d, point_hits %d, down_ray %s, in_tree %s)" % [mid_pt, (ghost_res.colliders as Array)[0].size, cyaw, (lj.get("body") as Node).get_child_count(), lj.get("seg_left"), (lj.get("body") as Node3D).global_position, (lj.get("body") as CollisionObject3D).collision_layer, _pt_hits(wsp, mid_pt), str(wsp.intersect_ray(PhysicsRayQueryParameters3D.create(mid_pt + Vector3(0, 2, 0), mid_pt - Vector3(0, 1, 0), 1)).get("position", "none")), (lj.get("body") as Node).is_inside_tree()])
				var cover_class: StringName = lj.get("cover")
				if cover_class != &"low" and cover_class != &"high": fails.append("rts: the wall has no cover class")
				if not (lj.call("damage_segment", 0, 1e6) as bool): fails.append("rts: a segment could not be destroyed")
				await tree.physics_frame; await tree.physics_frame
				var ray2 := wsp.intersect_ray(PhysicsRayQueryParameters3D.create(mid_pt - side + Vector3(0, 0.1, 0), mid_pt + side + Vector3(0, 0.1, 0), 1))
				if not ray2.is_empty() and ray2.collider == (lj.get("body") as Object): fails.append("rts: a destroyed segment still blocks")
				# a second drag that starts near the end of the first one extends it
				lo.call("begin", b3 + Vector3(0, 0.0, -1.2))
				var pts_now: PackedVector3Array = lo.get("pts")
				if pts_now.size() < 2: fails.append("rts: a drag near the old line's end did not extend it")
				lo.call("cancel")
				lj.call("free_all")
	if not (ctl.get("lines") as Array).is_empty(): (ctl.get("lines") as Array).clear()
	# baked cover: a row of cars in a street gives cover points on BOTH sides (whichever way the threat lies), at the right height class
	var cm: GDScript = load("res://rts/cover_map.gd")
	if not (cm.get("baked") as bool): ctl.call("bake_cover")
	var cw2 := _open_walk(m, (units[0] as Node3D).global_position, 14.0)
	if cw2.is_empty(): fails.append("rts: no open spot for the cover cars check")
	else:
		var cars: Array[StaticBody3D] = []
		for ci in 3:
			var car := StaticBody3D.new(); car.collision_layer = 1; var ccs2 := CollisionShape3D.new(); var cbx2 := BoxShape3D.new(); cbx2.size = Vector3(4.2, 1.5, 1.9)
			ccs2.shape = cbx2; car.add_child(ccs2); m.add_child(car)
			car.global_position = cw2[0] + Vector3(ci * 5.5, 0.75, 0.0) + (cw2[1] - cw2[0]).normalized().rotated(Vector3.UP, PI * 0.5) * 3.0
			cars.append(car); cm.call("add_body", car)
		var before_pts: int = cm.get("count")
		var mid_car: Vector3 = cars[1].global_position
		var north: Array = cm.call("query", mid_car, Vector3(0, 0, 1), 7.0)      # threat from +z: spots on the -z faces
		var south: Array = cm.call("query", mid_car, Vector3(0, 0, -1), 7.0)
		if north.size() < 3 or south.size() < 3: fails.append("rts: cars produced too few cover points (threat +z: %d, -z: %d)" % [north.size(), south.size()])
		var near_n := false; var near_s := false
		var HL: float = cm.get_script_constant_map()["HUG_LOW"]                    # where the map puts crouch points off a face
		for r: Dictionary in north: if absf((r.pos as Vector3).z - (mid_car.z - 0.95 - HL)) < 0.35 and r.kind == &"low": near_n = true
		for r: Dictionary in south: if absf((r.pos as Vector3).z - (mid_car.z + 0.95 + HL)) < 0.35 and r.kind == &"low": near_s = true
		if not near_n or not near_s: fails.append("rts: a car has no crouch-cover point right behind each long side (north %s south %s)" % [near_n, near_s])
		print("RTS cover: %d points in the level (cars included)" % before_pts)
		for car in cars: car.queue_free()
	# routes go AROUND obstacles (city only): for two spots with a solid thing between them, the navmesh path's segments are all free of colliders
	if not OS.has_environment("GZ_NOCITY") and (m.get("level").get("nav").get("ready_to_use") as bool):
		var rn: Node = m.get("level").get("nav")
		var rsp: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
		var door_rids: Array[RID] = []                                                # the navmesh goes through doorways on purpose: a unit opens a closed door
		var conts: Object = m.get("level").get("containers")
		if conts != null:
			for dr_: Dictionary in conts.get("doors"):
				for dn: Variant in [dr_.get("node"), dr_.get("pivot")]:
					if dn is Node:
						if dn is CollisionObject3D: door_rids.append((dn as CollisionObject3D).get_rid())
						for cb: Node in (dn as Node).find_children("*", "CollisionObject3D", true, false): door_rids.append((cb as CollisionObject3D).get_rid())
		var settle := 0.0                                                             # earlier checks break doors: the navmesh rebakes 2 s later. Read routes only from a settled mesh.
		while settle < 60.0 and rn.has_method("settled") and not (rn.call("settled") as bool):
			await tree.create_timer(0.5).timeout; settle += 0.5
		await tree.physics_frame
		var tested := false
		seed(20261223)                                                                # the same street spots every run
		var spots_r: Array = m.get("level").call("spawn_spots", Vector3.ZERO, 40, 6.0, 45.0, 1.5, 4.0)      # a fixed centre: the squad may be anywhere by now
		for ia in mini(spots_r.size(), 20):
			for ib in range(ia + 1, mini(spots_r.size(), 20)):
				var pa: Vector3 = spots_r[ia]; var pb: Vector3 = spots_r[ib]
				if pa.distance_to(pb) < 15.0: continue
				if rsp.intersect_ray(PhysicsRayQueryParameters3D.create(pa + Vector3(0, 1.2, 0), pb + Vector3(0, 1.2, 0), 1)).is_empty(): continue     # straight line is clear: not interesting
				var rp: PackedVector3Array = rn.call("path", pa, pb)
				if rp.size() < 3: continue
				tested = true
				var bad := 0; var hit_name := ""
				for q in range(1, rp.size()):
					var hq := PhysicsRayQueryParameters3D.create(rp[q - 1] + Vector3(0, 1.2, 0), rp[q] + Vector3(0, 1.2, 0), 1); hq.exclude = door_rids
					var hr_ := rsp.intersect_ray(hq)
					if not hr_.is_empty(): bad += 1; hit_name = "%s at %s" % [str((hr_.collider as Node).get_path()), hr_.position]
				if bad > 0: fails.append("rts: a navmesh route from %s to %s crosses a solid obstacle in %d of %d segments (%s; nav settled %s after %.1f s wait, %d polygons)" % [pa, pb, bad, rp.size() - 1, hit_name, rn.call("settled"), settle, rn.get("polygons")])
				break
			if tested: break
		if not tested: fails.append("rts: the route check found no pair of street spots with something between them (seed or map changed)")
	# selection and order feedback: a newly selected unit's ring pops (starts bigger than normal) and the interface sounds play
	var snd: Node = ctl.get("sounds")
	ctl.call("select", [])
	await tree.create_timer(0.15).timeout
	var pl0: int = snd.get("plays")
	ctl.call("select", [units[0]])
	var ring_u: Node3D = units[0].get("_ring")
	if ring_u.scale.x < 1.2: fails.append("rts: a newly selected unit's ring did not pop (scale %.2f)" % ring_u.scale.x)
	snd.call("play", &"order"); snd.call("play", &"cancel")
	if (snd.get("plays") as int) < pl0 + 2: fails.append("rts: interface sounds did not play (%d -> %d)" % [pl0, snd.get("plays")])
	var sfx: GDScript = load("res://ui/sfx.gd")
	for sk: String in ["rts_select", "rts_move_ack", "rts_build", "ui_back"]:
		if not (sfx.call("has", sk) as bool): fails.append("rts: sound key %s is not registered with Sfx" % sk)
	# job edge cases (city only): an unknown building is refused without a job; a second order replaces the first cleanly; a unit that dies
	# mid-job drops out and the job still ends (nobody left = done) without script errors.
	if not OS.has_environment("GZ_NOCITY"):
		var jb: Object = ctl.get("buildings")
		var job_before: Object = ctl.get("_job")
		ctl.call("select", ctl.call("live_units"))
		ctl.call("order_building", "NoSuchBuilding", &"clear")
		if ctl.get("_job") != job_before: fails.append("rts: an order on an unknown building started a job")
		var jnames: Array = jb.call("names")
		if jnames.size() >= 2:
			var tgt: String = ""
			for jn: String in jnames:
				if not (ctl.get("outposts") as Dictionary).has(jn) and not ((ctl.get("building_state") as Dictionary).get(jn, {}) as Dictionary).get("cleared", false): tgt = jn; break
			if tgt != "":
				ctl.call("select", ctl.call("live_units"))
				ctl.call("order_building", tgt, &"clear")
				var first_job: Object = ctl.get("_job")
				ctl.call("order_building", tgt, &"loot")
				var second_job: Object = ctl.get("_job")
				if first_job != null and first_job == second_job: fails.append("rts: a second building order did not replace the first job")
				for ju: Node3D in ctl.call("live_units"):                       # kill every unit but the player: the job must end, not hang or error
					if ju != ctl.get("pilot"): ju.set("hp", 0.0); ju.call("damage", 9999.0)
				t = 0.0
				while t < 10.0 and ctl.call("job_active"):
					await tree.create_timer(0.25).timeout; t += 0.25
				if ctl.call("job_active"): fails.append("rts: the job did not end after its units died")
	# survival start: alone with only the player; survivors are placed; winning one over takes a gift and several talks, then they join
	ctl.call("start_alone")
	await tree.process_frame
	if (ctl.call("live_units") as Array).size() != 1 or not (ctl.call("is_alone") as bool): fails.append("rts: start_alone left %d squad members" % (ctl.call("live_units") as Array).size())
	var rec_node: Object = ctl.get("recruiting")
	var sv: Array = rec_node.get("survivors")
	if sv.is_empty(): fails.append("rts: no survivors were placed for survival mode")
	else:
		var sur: Node3D = sv[0]
		var msg1: String = rec_node.call("talk", sur)
		if (sur.get("trust") as float) <= 0.0: fails.append("rts: talking earned no trust")
		if not (rec_node.call("talk", sur) as String).contains("doesn't want to talk yet"): fails.append("rts: a survivor can be talked at without a cooldown")
		var inv2: Object = m.get("player_inv")
		var need_id := ""                                            # an item the player does not carry, so "no item" is a real state
		for iid: String in (load("res://ui/items.gd") as GDScript).get_script_constant_map()["TABLE"]:
			if (inv2.call("count", iid) as int) == 0 and (((load("res://ui/items.gd") as GDScript).call("def", iid) as Dictionary)["weight"] as float) < 1.0: need_id = iid; break
		(rec_node.get("rules") as Resource).set("need_item", need_id)
		if not (rec_node.call("gift", sur) as String).contains("needs"): fails.append("rts: a gift was accepted without the item")
		inv2.call("add", need_id, (rec_node.get("rules") as Resource).get("need_count") as int)
		var trust_before := sur.get("trust") as float
		rec_node.call("gift", sur)
		if (sur.get("trust") as float) <= trust_before: fails.append("rts: a gift earned no trust")
		var joined := false
		var dlg: Node = m.get("dialogue_ui")
		if dlg == null: fails.append("rts: main has no dialogue_ui")
		var units_before: int = (ctl.get("units") as Array).size()
		for k in 8:
			if not (rec_node.get("survivors") as Array).has(sur): joined = true; break          # recruited survivors leave the list (the node frees at frame end)
			sur.set("cooldown", 0.0); dlg.call("open_survivor", rec_node, sur); dlg.call("_pick", "join")      # join through the talk box
			if not (rec_node.get("survivors") as Array).has(sur):                # recruited: the box says so and shows the trust bar full
				var tb: ProgressBar = dlg.get("_trust")
				if not String((dlg.get("_text") as Label).text).contains("joins your squad") or tb.value < tb.max_value or not (tb.get_parent() as Control).visible: fails.append("rts: the talk box does not show the recruited state")
			dlg.call("close")
		if not (rec_node.get("survivors") as Array).has(sur): joined = true
		if not joined or (ctl.get("units") as Array).size() != units_before + 1: fails.append("rts: a survivor with enough trust did not join the squad")
	# the real input path: standing beside a survivor and holding the interact key for the hold time starts a conversation
	if m.get("rts") as bool: m.call("toggle_rts")
	var plr2: Node3D = m.get("player")
	var s2: Node3D = rec_node.call("spawn_survivor", plr2.global_position + Vector3(1.5, 0.0, 0.0), 1)
	await tree.create_timer(0.4).timeout                             # the proximity scan runs 10 times a second
	Input.action_press("interact")
	await tree.create_timer(2.4).timeout
	Input.action_release("interact")
	var dlg2: Node = m.get("dialogue_ui")
	if not (dlg2.call("is_open") as bool): fails.append("rts: holding interact beside a survivor did not open the talk box")
	else:
		dlg2.call("_pick", "join")                                            # the first choice: a talk
		if (s2.get("trust") as float) <= 0.0: fails.append("rts: choosing Join in the talk box earned no trust")
		dlg2.call("close")
		if dlg2.call("is_open") as bool: fails.append("rts: the talk box did not close")
	rec_node.get("survivors").erase(s2); s2.queue_free()
	if m.get("rts") as bool: m.call("toggle_rts")
	# the recruit end to end: the one who joined follows the player and fights what attacks (third person, no orders), and the recruited
	# squad plus the survivors still waiting survive a save/load round trip through real JSON
	var rj: Node3D = null
	for ru: Node3D in ctl.get("units"): if ru.has_meta("recruit_art_key"): rj = ru
	if rj == null: fails.append("rts: no recruited unit to test following and fighting")
	else:
		var rwalk: Array[Vector3] = []
		if OS.has_environment("GZ_NOCITY") or (m.get("level").get("nav").get("ready_to_use") as bool): rwalk = _open_walk(m, plr2.global_position, 25.0)
		if rwalk.is_empty(): fails.append("rts: no open walk for the recruit follow check")
		else:
			for z in m.get("zombies"): if is_instance_valid(z): z.global_position = Vector3(0, -50, 0)
			rj.global_position = rwalk[0] + Vector3(0, 0.3, 0); plr2.global_position = rwalk[0] + Vector3(1.0, 0.3, 0)
			await tree.create_timer(0.5).timeout
			plr2.global_position = rwalk[1] + Vector3(0, 0.3, 0)                    # the player walks off 25 m
			t = 0.0
			while t < 45.0 and _flat(rj.global_position, plr2.global_position) > 10.0:       # the way round buildings can be well over the 25 m straight line
				await tree.create_timer(0.5).timeout; t += 0.5
			if _flat(rj.global_position, plr2.global_position) > 10.0:
				var fmsg := "rts: the recruit did not follow the player (%.1f m behind after 45 s; recruit %s player %s walk %s -> %s, cmd %s, moving %s)" % [_flat(rj.global_position, plr2.global_position), rj.global_position, plr2.global_position, rwalk[0], rwalk[1], rj.get("cmd"), rj.get("moving")]
				fmsg += " | dest %s post %s vel %s avoid %s blocked %.1f returning %s vault %s stance %s tgt %s" % [rj.get("dest"), rj.get("post"), rj.get("velocity"), rj.get("avoid"), rj.get("_blocked"), rj.get("_returning"), rj.get("_vault"), rj.get("stance"), rj.get("tgt")]
				fails.append(fmsg)
			var hz_spot := Vector3.INF                                           # the recruit shoots what it can see: pick a direction with a clear line of sight
			var hz_sp: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
			for hzk in 8:
				var hzc := rj.global_position + Vector3(cos(TAU * hzk / 8.0), 0.0, sin(TAU * hzk / 8.0)) * 7.0 + Vector3(0, 0.3, 0)
				var hzo: Vector3 = m.get("level").get("nav").call("snap", hzc)
				if Vector2(hzo.x - hzc.x, hzo.z - hzc.z).length() > 0.5 or absf(hzo.y - rj.global_position.y) > 0.3: continue
				if hz_sp.intersect_ray(PhysicsRayQueryParameters3D.create(rj.global_position + Vector3(0, 1.4, 0), hzo + Vector3(0, 1.2, 0), 1)).is_empty(): hz_spot = hzo + Vector3(0, 0.3, 0); break
			if hz_spot == Vector3.INF: hz_spot = rj.global_position + Vector3(7.0, 0.3, 0.0)
			var zf: Node3D = m.call("spawn_zombie_at", hz_spot)
			var zhp0: float = zf.get("hp")
			t = 0.0
			while t < 25.0 and is_instance_valid(zf) and not (zf.get("dead") as bool) and (zf.get("hp") as float) >= zhp0:
				await tree.create_timer(0.5).timeout; t += 0.5
			if is_instance_valid(zf) and not (zf.get("dead") as bool) and (zf.get("hp") as float) >= zhp0: fails.append("rts: the recruit did not shoot a zombie that came at the squad in 25 s (zombie %s state %s asleep %s hp %.0f, recruit %s tgt %s stance %s hold_fire %s ammo %s, player %s)" % [zf.global_position, zf.get("state"), zf.get("_asleep"), zf.get("hp"), rj.global_position, rj.get("tgt"), rj.get("stance"), rj.get("hold_fire"), rj.get("weapon").get("ammo") if rj.get("weapon") != null else "-", plr2.global_position])
			if is_instance_valid(zf): zf.queue_free()
		var rname: String = rj.get("unit_name")
		var surv_n: int = (rec_node.get("survivors") as Array).size()
		var saved2: Dictionary = JSON.parse_string(JSON.stringify(ctl.call("to_data")))
		ctl.call("from_data", saved2)
		await tree.process_frame
		var found := false
		for ru: Node3D in ctl.get("units"): if ru.has_meta("recruit_art_key") and ru.get("unit_name") == rname: found = true
		if not found: fails.append("rts: the recruited squad member did not survive a save/load round trip")
		if (rec_node.get("survivors") as Array).size() != surv_n: fails.append("rts: waiting survivors did not survive a save/load round trip (%d -> %d)" % [surv_n, (rec_node.get("survivors") as Array).size()])
	return fails
