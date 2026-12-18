extends RefCounted
# RTS smoke check (called from tests/smoke.gd): the squad exists, box-select picks it, a move order
# reaches its target, and a squad member shoots a zombie in range. Returns a list of failures.
const Cmd := preload("res://rts/command.gd")

func _flat(a: Vector3, b: Vector3) -> float: return Vector2(a.x - b.x, a.z - b.z).length()

func run(tree: SceneTree, m: Node) -> Array[String]:
	var fails: Array[String] = []
	var ctl: Node = m.get("rts_ctl")
	var units: Array = ctl.call("live_units")
	if units.size() != 4: fails.append("rts: squad has %d members, want 4" % units.size()); return fails
	for u: Node3D in units: u.set("hp", 1.0e9); u.set("max_health", 1.0e9); u.set("hold_fire", false)
	# formation: n spots, none on top of another
	var f: Array[Vector3] = Cmd.formation(Vector3.ZERO, 4, Vector3.FORWARD)
	for i in f.size():
		for j in range(i + 1, f.size()):
			if f[i].distance_to(f[j]) < 1.5: fails.append("rts: formation spots %d and %d overlap" % [i, j])
	# RTS view on, box-select everything on screen
	if not (m.get("rts") as bool): m.call("toggle_rts")
	await tree.process_frame; await tree.process_frame
	ctl.set("focus", (units[0] as Node3D).global_position); await tree.process_frame; await tree.process_frame      # the smoke test walked the player elsewhere
	ctl.call("select", [])
	var vp: Vector2 = m.get_viewport().get_visible_rect().size
	var got: Array = ctl.call("units_in_rect", Rect2(Vector2.ZERO, vp))
	if got.size() != 4: fails.append("rts: box over the screen selects %d of 4 (camera does not see the squad)" % got.size())
	ctl.call("select", got)
	if (ctl.call("selected_units") as Array).size() != 4: fails.append("rts: select() did not mark the squad")
	var one: Array = ctl.call("units_in_rect", Rect2(Vector2.ZERO, Vector2(1, 1)))
	if not one.is_empty(): fails.append("rts: a 1px box in the corner selected units")
	# move order: to an open street spot about 20 m away
	var u0: Node3D = units[0]
	var goal := u0.global_position
	var spots: Array[Vector3] = m.get("level").call("spawn_spots", u0.global_position, 1, 14.0, 24.0, 1.0, 2.0)
	if spots.is_empty(): fails.append("rts: no open spot to send the squad to"); return fails
	goal = spots[0]
	ctl.call("order_move", goal)
	var t := 0.0
	var arrived := false
	while t < 25.0 and not arrived:
		await tree.create_timer(0.5).timeout; t += 0.5
		arrived = true
		for u: Node3D in units:
			if _flat(u.global_position, goal) > 3.5: arrived = false
	if not arrived:
		var far := ""
		for u: Node3D in units: far += " %.1f(%s,%s)" % [_flat(u.global_position, goal), u.get("cmd").get("type", "-"), u.get("dead")]
		var u1: Node3D = units[1]
		print("rts dbg: nav ", m.get("level").get("nav").get("ready_to_use"), " path ", u1.get("_path"), " pi ", u1.get("_pi"), " pos ", u1.global_position, " goal ", goal, " vel ", u1.get("velocity"), " stuck ", u1.get("_stuck"), " retries ", u1.get("_retries"))
		fails.append("rts: move order not reached after 25 s (distances to goal:%s)" % far)
	# shooting: a zombie 8 m from a unit, in the open, is fired at
	var shots := [0]
	for u: Node3D in units: (u.get("weapon") as Node).connect("fired", func(_a: Vector3, _b: Vector3, _h: Dictionary) -> void: shots[0] += 1)
	var zs: Array = m.get("zombies")
	for z: Node3D in zs: if is_instance_valid(z): z.global_position = Vector3(0, -50, 0) + Vector3(randf() * 4.0, 0, 0)     # park the others below the map
	var zspot: Array[Vector3] = m.get("level").call("spawn_spots", u0.global_position, 1, 7.0, 10.0, 1.0, 2.0)
	if zspot.is_empty() or zs.is_empty(): fails.append("rts: no spot or zombie for the shooting check"); return fails
	var z0: Node3D = zs[0]
	z0.set("hp", 1.0e9); z0.global_position = zspot[0] + Vector3(0, 0.2, 0)
	await tree.create_timer(5.0).timeout
	if shots[0] < 1: fails.append("rts: no squad member fired at a zombie 7-10 m away in 5 s")
	if m.get("rts") as bool: m.call("toggle_rts")
	return fails
