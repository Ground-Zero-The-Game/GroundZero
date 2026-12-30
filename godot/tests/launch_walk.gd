extends SceneTree
# Launch-map walk check: the real player is driven through the real input path from the city start across the causeway to the Town
# along the road route (the physics ground must be there the whole way). Fails on: no path, a fall, a stuck spot, or not arriving.
#   (no env: loads live.json, which is what Play Survival loads; GZ_MAP_FILE=res://editor/maps/launch_draft.json for the draft) godot --headless --fixed-fps 60 --path godot -s res://tests/launch_walk.gd   (a few minutes)
var m: Node
var p: CharacterBody3D
var lv: Node
var found: Array[String] = []
func bug(s: String) -> void: found.append(s); print("WALK BUG: ", s)

func _init() -> void:
	m = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(m)
	while m.get("player") == null: await create_timer(0.5).timeout
	p = m.get("player") as CharacterBody3D; lv = m.get("level")
	var t := 0.0
	while (not lv.nav.ready_to_use or lv.nav.links.is_empty()) and t < 180.0: await create_timer(0.5).timeout; t += 0.5
	await create_timer(30.0).timeout                       # regions stream in; their nav joins the map
	for z in (m.get("zombies") as Array): if is_instance_valid(z): (z as Node).queue_free()
	(m.get("zombies") as Array).clear()
	var ed: Node = m.get("map_editor")
	print("LAUNCH WALK map ", ed.map.path if ed != null else "?")
	var sp := root.get_viewport().world_3d.direct_space_state
	var route := [[290.0, 0.0], [340.0, 0.0], [345.0, 22.0], [400.0, 22.0], [440.0, 0.0], [440.0, -200.0], [520.0, -200.0], [520.0, 18.0]]      # from the bridge stump (the deck ends at x≈270, 3 m above the sea floor), causeway, road to the police yard, then the Town road up to the Town's own north fence (a fence post stands on the road at z≈16: Town content)
	var pts := PackedVector3Array()
	for i in route.size() - 1:
		var q0 := Vector2(route[i][0], route[i][1]); var q1 := Vector2(route[i + 1][0], route[i + 1][1])
		for j in int(q0.distance_to(q1) / 4.0):
			var q := q0.lerp(q1, j / float(int(q0.distance_to(q1) / 4.0)))
			var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(q.x, 1.2, q.y), Vector3(q.x, -10, q.y)))
			if h.is_empty(): bug("no ground at (%.0f, %.0f) on the road route" % [q.x, q.y]); continue
			pts.append(h["position"] as Vector3)
	if pts.size() > 1:
		_place(pts[0]); await _walk(pts, "bridge stump to the Town by the road")
		var end: Vector3 = pts[pts.size() - 1]
		if Vector2(p.global_position.x - end.x, p.global_position.z - end.z).length() > 6.0: bug("the player did not arrive at the Town (at %s)" % p.global_position)
	print("LAUNCH WALK DONE: %d findings" % found.size())
	quit(1 if found.size() > 0 else 0)

func _place(pos: Vector3) -> void:
	p.global_position = pos + Vector3(0, 0.3, 0); p.velocity = Vector3.ZERO

func _walk(pts: PackedVector3Array, label: String) -> void:
	var i := 1; var frames := 0; var best := 1e9; var since := 0; var doors_opened := 0
	var floor_y := 1e9; var failed := false
	for q in pts: floor_y = minf(floor_y, q.y)
	while i < pts.size() and frames < 60 * 300:
		var target := pts[i]; var pos := p.global_position
		var d := Vector2(target.x - pos.x, target.z - pos.z)
		if d.length() < 0.7 and absf(target.y - pos.y) < 1.6: i += 1; best = 1e9; since = 0; continue
		p.yaw = atan2(-d.x, -d.y)
		Input.action_press("move_fwd"); Input.action_press("sprint")
		await physics_frame; frames += 1
		var dist := Vector2(target.x - p.global_position.x, target.z - p.global_position.z).length()
		if dist < best - 0.15: best = dist; since = 0
		else: since += 1
		if p.global_position.y < floor_y - 3.0:
			failed = true
			bug("%s: fell through the world at %s (lowest path y %.1f)" % [label, p.global_position, floor_y]); break
		if since == 45:                                    # a closed door in the way is normal play: open it like E does
			var did: int = lv.containers.nearest_door(p.global_position, 2.8)
			if did >= 0 and lv.containers.door_state(did) == "closed":
				lv.containers.open_door(did, p.global_position, true); doors_opened += 1; since = 0; continue
		if since == 100: Input.action_press("jump")        # a low ledge: jump / vault like the player would
		if since == 110: Input.action_release("jump")
		if since > 60 * 3:
			failed = true
			bug("%s: stuck for 3 s at %s (blocker: %s) heading to waypoint %d/%d %s (%.1f m away)" % [label, p.global_position, _blocker(), i, pts.size(), target, dist]); break
	Input.action_release("move_fwd"); Input.action_release("sprint")
	if i < pts.size() and frames >= 60 * 300: bug("%s: did not finish in 300 s (waypoint %d/%d)" % [label, i, pts.size()])
	elif not failed: print("walk ok: ", label, " in ", frames / 60.0, " s", ("  (opened %d door(s) on the way)" % doors_opened) if doors_opened > 0 else "")

func _blocker() -> String:
	var sp := root.get_viewport().world_3d.direct_space_state
	var d := Vector3(-sin(p.yaw), 0, -cos(p.yaw))
	var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(p.global_position + Vector3(0, 0.8, 0), p.global_position + Vector3(0, 0.8, 0) + d * 3.0))
	if h.is_empty(): return "none"
	var c := h["collider"] as Node; var ch := c.get_parent()
	return "%s / %s at %s hit %s" % [c.name, ch.name if ch else "", str((ch as Node3D).global_position) if ch is Node3D else "", h["position"]]
