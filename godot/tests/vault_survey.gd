extends SceneTree
# Survey: what can the player vault in the REAL city today? For every prop of a barrier-like kind (fences, barricades, sandbags, walls,
# cars, planters, ...) stand 0.9 m in front of its long face, look at it and ask player/vault.gd. Prints a table by kind.
#   GZ_NOMENU=1 godot --headless --path godot -s res://tests/vault_survey.gd
const Vault := preload("res://player/vault.gd")
const KINDS := ["Barricade", "Barrier", "Fence", "Wall", "Sandbag", "Roadblock", "Car", "Veh_", "Crate", "Planter", "Bench", "Dumpster", "Container", "Truck", "Bus", "Rubble", "Hedge", "Gate", "Railing", "Pallet", "Barrel", "Tyre", "Tire", "Stack", "Table", "Counter"]

func _aabb(n: Node3D) -> AABB:
	var box := AABB(); var first := true
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var c: Node = stack.pop_back(); stack.append_array(c.get_children())
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
			var b := (c as MeshInstance3D).global_transform * (c as MeshInstance3D).get_aabb()
			if first: box = b; first = false
			else: box = box.merge(b)
	return box

func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m)
	while m.get("player") == null: await process_frame
	var p: CharacterBody3D = m.player
	for z in m.zombies: z.global_position += Vector3(0, -300, 0)
	m.set("zombies", [])
	p.set("hp", 1.0e9)
	for i in 120: await process_frame
	var lv = m.get("level")
	var groups: Array[Node] = []
	groups.append(lv.city.get_node("Props"))
	if lv.clutter != null and lv.clutter.get_node_or_null("Props") != null: groups.append(lv.clutter.get_node("Props"))
	var stats := {}      # kind -> {n, ok, reasons{}, heights[]}
	var examples := {}
	for g in groups:
		for n in g.get_children():
			if not (n is Node3D): continue
			var nm := String(n.name)
			var kind := ""
			for k: String in KINDS:
				if nm.contains(k): kind = k; break
			if kind == "": continue
			var box := _aabb(n as Node3D)
			if box.size == Vector3.ZERO: continue
			var long_x := box.size.x >= box.size.z
			var thin_axis := Vector3.BACK if long_x else Vector3.RIGHT
			var c := box.get_center()
			var st: Dictionary = stats.get(kind, {"n": 0, "ok": 0, "why": {}, "h": [], "nocol": 0})
			if n.find_children("*", "CollisionShape3D", true, false).is_empty(): st.nocol += 1      # visual only: nothing to stop or to vault
			var res := {}
			# try both faces: the player stands 0.9 m in front of the face, feet on the ground under the box's lowest point
			var ok := false; var reason := ""
			for sgn in [1.0, -1.0]:
				var stand: Vector3 = c + thin_axis * sgn * (minf(box.size.x, box.size.z) * 0.5 + 0.9)
				stand.y = box.position.y + 0.05
				var space := p.get_world_3d().direct_space_state
				var gd := space.intersect_ray(PhysicsRayQueryParameters3D.create(stand + Vector3(0, 1.5, 0), stand + Vector3(0, -2.0, 0), 1, [p.get_rid()]))
				if not gd.is_empty(): stand.y = (gd.position as Vector3).y
				p.global_position = stand
				var dir: Vector3 = -thin_axis * sgn
				var why: Array = []
				var o: Dictionary = Vault._probe(p, dir, why)
				if not o.is_empty(): ok = true; reason = String(o.cls); break
				reason = String(why[0]) if not why.is_empty() else "unknown"
			st.n += 1
			if ok: st.ok += 1
			else: st.why[reason.split(" (")[0]] = int(st.why.get(reason.split(" (")[0], 0)) + 1; if not examples.has(kind): examples[kind] = "%s h=%.2f size=%s: %s" % [nm, box.size.y, box.size, reason]
			(st.h as Array).append(box.size.y)
			stats[kind] = st
	for k in stats:
		var s: Dictionary = stats[k]
		var hs: Array = s.h; hs.sort()
		print("SURVEY ", k, ": ", s.ok, "/", s.n, " vaultable (", s.nocol, " without a collider); height min/median/max ", snappedf(hs[0], 0.01), "/", snappedf(hs[hs.size() / 2], 0.01), "/", snappedf(hs[-1], 0.01), " fails ", s.why, (" e.g. " + String(examples[k])) if examples.has(k) else "")
	quit()
