extends SceneTree
# Building audit (I3 step 1): for every furnished building, can you get in, can you walk around inside,
# are there doors/stairs/containers? Prints one AUDIT line per building and a summary.
#   godot --headless --fixed-fps 60 --path godot -s res://world/audit.gd
const CONTAINERS := ["Dresser", "KitchenCabinet", "Kitchen_Fridge", "Freezer", "Bookshelf", "Shelf", "Crate", "Locker", "Cupboard", "Desk", "MedicalBox", "Cabinet", "Shop_Shelf", "ShopFridge", "WorkShelf", "Medical_Shelf", "Suitcase", "Luggage", "Ammo_Box", "Briefcase"]

func _init() -> void:
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	while m.get("player") == null: await create_timer(0.5).timeout
	var lv: Node = m.get("level")
	var t := 0.0
	while (not lv.nav.ready_to_use or lv.nav.links.is_empty()) and t < 90.0: await create_timer(0.5).timeout; t += 0.5
	await create_timer(3.0).timeout
	var space: PhysicsDirectSpaceState3D = (m as Node3D).get_world_3d().direct_space_state
	var doors: Array[Node3D] = []; var stairs: Array[Node3D] = []
	for n in lv.city.get_node("Buildings").get_children():
		var nm := String(n.name)
		if nm.begins_with("SM_Bld_Door") or nm.contains("Diner_Door") or (load("res://world/containers.gd") as GDScript).call("is_door", nm): doors.append(n as Node3D)
		if nm.contains("Stair"): stairs.append(n as Node3D)
	var tot := {"buildings": 0, "enterable": 0, "no_room_reachable": 0, "multi_floor": 0, "no_door": 0, "no_containers": 0}
	for b: Dictionary in lv.interiors.buildings:
		var c: Vector3 = b["center"]; var r: float = b["radius"]
		var rooms: Array = lv.interiors.rooms.filter(func(x: Dictionary) -> bool: return x["building"] == b["name"])
		var base_y := 1e9
		for rm: Dictionary in rooms: base_y = minf(base_y, (rm["center"] as Vector3).y)
		var floors := {}
		for rm: Dictionary in rooms: floors[roundi(((rm["center"] as Vector3).y - base_y) / 3.0)] = true
		var nd := 0; var nbar := 0
		for d in doors:
			if Vector2(d.global_position.x - c.x, d.global_position.z - c.z).length() < r + 2.0:
				nd += 1
				if String(d.name).contains("Barricaded"): nbar += 1
		var ns := 0
		for s in stairs:
			if Vector2(s.global_position.x - c.x, s.global_position.z - c.z).length() < r + 2.0: ns += 1
		# containers = furniture pieces of container types
		var nc := 0
		for rm: Dictionary in rooms:
			for it: String in rm["items"]:
				if (load("res://world/containers.gd") as GDScript).call("_hand", it) != "": nc += 1      # the real rule (containers.gd KINDS), so the audit cannot drift from the game
		# nav: from a street spot outside to each ground-floor room
		var outs: Array = []
		for k in 300:       # a street spot outside the building, on the navmesh (spawn_spots needs a path from its centre, which is indoors)
			var a := randf() * TAU; var rr := randf_range(r + 2.0, r + 40.0)
			var sp: Variant = lv.open_spot(c.x + cos(a) * rr, c.z + sin(a) * rr, 0.6)
			if sp == null: continue
			var on: Vector3 = lv.nav.snap(sp as Vector3)
			if Vector2(on.x - (sp as Vector3).x, on.z - (sp as Vector3).z).length() < 0.8: outs.append(on); break
		var ground := 0; var reach := 0
		if not outs.is_empty():
			for rm: Dictionary in rooms:
				var rc: Vector3 = rm["center"]
				if rc.y - base_y > float(OS.get_environment("AUDIT_MAXH") if OS.has_environment("AUDIT_MAXH") else "1.8"): continue
				ground += 1
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(rc + Vector3(0, 1.0, 0), rc - Vector3(0, 3.0, 0), 1))
				var tgt: Vector3 = (hit.position as Vector3) if not hit.is_empty() else rc
				var p: PackedVector3Array = lv.path(outs[0] as Vector3, tgt, 1)
				if p.size() > 1 and Vector2(p[p.size() - 1].x - tgt.x, p[p.size() - 1].z - tgt.z).length() < 1.6: reach += 1
		tot["buildings"] += 1
		if reach > 0: tot["enterable"] += 1
		else: tot["no_room_reachable"] += 1
		if floors.size() > 1: tot["multi_floor"] += 1
		if nd == 0: tot["no_door"] += 1
		if nc == 0: tot["no_containers"] += 1
		print("AUDIT %-48s %-10s tier=%-4s rooms=%3d floors=%d doors=%d(barr %d) stairs=%d containers=%3d ground_rooms_reachable=%d/%d no_outside_spot=%s" % [b["name"], b["kind"], b["tier"], rooms.size(), floors.size(), nd, nbar, ns, nc, reach, ground, str(outs.is_empty())])
	print("AUDIT summary ", tot)
	quit(0)
