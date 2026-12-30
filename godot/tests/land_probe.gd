extends SceneTree
# ASCII land map around the city: one vertical ray per cell on layer 1; . = only the invisible y=0 floor (water / nothing), M = mountain mesh, G = low flat ground (|y|<0.5, not floor), h = other high ground,
# c = city. Prints rows of z (north first). Usage: -s res://tests/land_probe.gd -- <half_extent_m> <step_m>
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var half := float(a[0]) if a.size() > 0 else 1600.0; var step := float(a[1]) if a.size() > 1 else 64.0
	var cx0 := float(a[2]) if a.size() > 2 else 0.0; var cz0 := float(a[3]) if a.size() > 3 else 0.0       # centre of the map window
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(m)
	while m.get("player") == null: await create_timer(0.5).timeout
	await create_timer(25.0).timeout
	var space: PhysicsDirectSpaceState3D = (m.get("level") as Node).get_world_3d().direct_space_state
	var z := cz0 - half
	print("LANDMAP x from ", cx0 - half, " to ", cx0 + half, " step ", step)
	while z <= cz0 + half:
		var row := ""
		var x := cx0 - half
		while x <= cx0 + half:
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, 400, z), Vector3(x, -30, z), 1)
			var h := space.intersect_ray(q)
			var ch := "."
			if not h.is_empty():
				var y: float = (h["position"] as Vector3).y; var nm := str((h["collider"] as Node).get_path()) if h.has("collider") else ""
				if absf(x) < 330.0 and absf(z) < 330.0: ch = "c"
				elif "Mountain" in nm or "mountain" in nm: ch = "M"
				elif absf(y) < 0.5 and "Floor" not in nm and "floor" not in nm: ch = "G" if y > -0.4 else "."
				elif absf(y) < 0.05: ch = "."
				else: ch = "h"
			row += ch
			x += step
		print("LANDMAP %5d %s" % [int(z), row])
		z += step
	quit(0)
