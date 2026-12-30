extends SceneTree
# Probe: horizontal rays at knee height across the causeway start, to see what blocks walking east at ground level.
func _init() -> void:
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(m)
	while m.get("player") == null: await create_timer(0.5).timeout
	await create_timer(60.0).timeout
	var sp := root.get_viewport().world_3d.direct_space_state
	for xs in [340.0, 400.0]:
		var line := ""
		for z in range(-40, 41, 4):
			var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(xs, 0.8, z), Vector3(xs + 70, 0.8, z)))
			line += "z%d:%s " % [z, "free" if h.is_empty() else "%.0f/%s" % [(h["position"] as Vector3).x, (h["collider"] as Node).get_parent().name.left(12)]]
		print("PROBE from x=", xs, " ", line)
	quit(0)
