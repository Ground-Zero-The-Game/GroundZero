extends SceneTree
# Walk-through bug hunt (docs/bug-hunt.md): the real player is driven through the real input path along the navmesh into one building of
# each of ~14 types, to a ground-floor room and then to the top floor (stairs). Reports stuck spots, falls and unreachable rooms.
#   godot --headless --fixed-fps 60 --path godot -s res://tests/walk_hunt.gd      (several minutes; loads the real city)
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
	while (not lv.nav.ready_to_use or lv.nav.links.is_empty()) and t < 120.0: await create_timer(0.5).timeout; t += 0.5
	await create_timer(2.0).timeout
	for z in (m.get("zombies") as Array): if is_instance_valid(z): (z as Node).queue_free()      # nothing interferes
	(m.get("zombies") as Array).clear()
	var seen := {}; var n := 0
	for b: Dictionary in lv.interiors.buildings:
		var family := String(b["name"]).get_slice(" (", 0).rstrip("0123456789_")
		if seen.has(family): continue
		seen[family] = true; n += 1
		if n > 16: break
		await _visit(b)
	print("WALK HUNT DONE: %d buildings tried, %d findings" % [n, found.size()])
	quit(0)

func _rooms_of(b: Dictionary) -> Array:
	return lv.interiors.rooms.filter(func(r: Dictionary) -> bool: return r["building"] == b["name"])

func _visit(b: Dictionary) -> void:
	var rooms := _rooms_of(b)
	if rooms.is_empty(): return
	rooms.sort_custom(func(a: Dictionary, c: Dictionary) -> bool: return (a["center"] as Vector3).y < (c["center"] as Vector3).y)
	var low: Vector3 = rooms[0]["center"]; var high: Vector3 = rooms[rooms.size() - 1]["center"]
	var name := String(b["name"])
	var path: PackedVector3Array = lv.path(lv.player_start(), low, 1)
	if path.size() < 2: bug("%s: no walkable path (no vaults) from the start to its ground room %s" % [name, low]); return
	# start 35 m before the end of the path, on the street
	var from := path.size() - 1; var acc := 0.0
	while from > 0 and acc < 35.0: acc += path[from].distance_to(path[from - 1]); from -= 1
	_place(path[from])
	await _walk(path.slice(from), name + " (street to ground room)")
	if absf(high.y - low.y) > 2.0:
		var up: PackedVector3Array = lv.path(p.global_position, high, 1)
		if up.size() < 2: bug("%s: no walkable path from the ground room to the top floor (y %.1f -> %.1f): stairs unusable" % [name, low.y, high.y])
		else: await _walk(up, name + " (stairs to top floor)")

func _place(pos: Vector3) -> void:
	p.global_position = pos + Vector3(0, 0.3, 0); p.velocity = Vector3.ZERO

func _walk(pts: PackedVector3Array, label: String) -> void:
	var i := 1; var frames := 0; var best := 1e9; var since := 0; var doors_opened := 0
	var floor_y := 1e9; var failed := false
	for q in pts: floor_y = minf(floor_y, q.y)
	while i < pts.size() and frames < 60 * 90:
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
			bug("%s: stuck for 3 s at %s heading to waypoint %d/%d %s (%.1f m away)" % [label, p.global_position, i, pts.size(), target, dist]); break
	Input.action_release("move_fwd"); Input.action_release("sprint")
	if i < pts.size() and frames >= 60 * 90: bug("%s: did not finish in 90 s (waypoint %d/%d)" % [label, i, pts.size()])
	elif not failed: print("walk ok: ", label, " in ", frames / 60.0, " s", ("  (opened %d door(s) on the way)" % doors_opened) if doors_opened > 0 else "")
