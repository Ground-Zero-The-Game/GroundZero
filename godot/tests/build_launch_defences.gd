extends SceneTree
# Content step to run AFTER tests/build_launch_map.gd (which regenerates launch_draft.json and drops these): draws the launch map's defences with
# the Line tool itself, then saves the map. Everything is placed RELATIVE to the police region, so moving the region moves the defences with it.
# Run: godot --headless --path godot -s res://tests/build_launch_defences.gd   (refuses to run twice; check with `tests/run.sh launch`)
# The police yard wall and wire are HELD until someone has seen them next to the police kit in a real build (QA, Dec 30): GZ_YARD=1 builds them.
func _init() -> void:
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(m)
	while m.get("player") == null: await create_timer(0.5).timeout
	await create_timer(20.0).timeout
	var ed: Node = m.get("map_editor")
	ed.load_map("res://editor/maps/launch_draft.json")
	await create_timer(3.0).timeout
	var police := Vector3.INF; var have_roads := false; var have_yard := false
	for id: int in ed.map.objects:
		var o: Dictionary = ed.map.objects[id]
		if o["kind"] == "line_build" and (o["extra"] as Dictionary).get("profile", "") == "roadblock": have_roads = true
		if o["kind"] == "line_build" and (o["extra"] as Dictionary).get("profile", "") == "fence": have_yard = true
		if o["art"] == "wr.police": police = ed.map.pos_of(id)
	if police == Vector3.INF: print("DEFENCES no police region on the map"); quit(1); return
	var at := func(dx: float, dz: float) -> Array: return [police.x + dx, police.z + dz]
	var lt = ed.lt; var before: int = ed.map.count(); var made: Array = []
	if OS.has_environment("GZ_YARD") and not have_yard:
		# police yard: the kit (world/kit_region.gd _police) puts the station at local x -42..-2, z -28..-8 and a fenced car park at x 16..56, z -29..1.
		# The yard wall goes BEHIND them (north, west, east), clear of both; the south side faces the road.
		made.append(lt.commit(ed, [at.call(-48.0, -13.0), at.call(-48.0, -40.0)], 0, 0.0, "fence"))
		made.append(lt.commit(ed, [at.call(-48.0, -40.0), at.call(61.0, -40.0)], 0, 0.0, "fence"))
		made.append(lt.commit(ed, [at.call(61.0, -40.0), at.call(61.0, -13.0)], 0, 0.0, "fence"))
		lt.cut_gap(ed, Vector3(police.x + 7.0, 0, police.z - 40.0), 7.5)                  # back gate
		made.append(lt.commit(ed, [at.call(-48.0, -42.5), at.call(0.0, -42.5)], 0, 0.0, "barbed"))       # wire outside the back wall, broken at the gate
		made.append(lt.commit(ed, [at.call(14.0, -42.5), at.call(61.0, -42.5)], 0, 0.0, "barbed"))
	if not have_roads:
		# checkpoint on the road south of the station: two staggered thick sandbag barricades (profile roadblock), readable from the driving distance
		made.append(lt.commit(ed, [at.call(-9.0, 32.0), at.call(-2.0, 32.0)], 0, 0.0, "roadblock"))
		made.append(lt.commit(ed, [at.call(2.0, 38.0), at.call(9.0, 38.0)], 0, 0.0, "roadblock"))
		# jersey chicane on the road that leaves the police to the west (road at local z 0)
		made.append(lt.commit(ed, [at.call(-55.0, -10.0), at.call(-55.0, 0.0)], 0, 0.0, "jersey"))
		made.append(lt.commit(ed, [at.call(-64.0, 0.0), at.call(-64.0, 10.0)], 0, 0.0, "jersey"))
		# The trench is OFF the launch map (about 600 bags: with a zombie horde it broke the instance budget, and the draft has no terrain cell there).
		if OS.has_environment("GZ_TRENCH"):
			# a zig-zag trench south-west of the police, west of the road to the prison, clear of the mountain and the region ground (on a terrain cell it is dug in; without one it stands as a parapet)
			made.append(lt.commit(ed, [at.call(-112.0, 40.0), at.call(-106.0, 43.0), at.call(-100.0, 39.0), at.call(-97.0, 41.0)], 0, 0.0, "trench"))
	var cell: int = ed.terrain_cell_at(police.x - 104.0, police.z + 41.0)
	print("DEFENCES made ", made, " objects ", before, " -> ", ed.map.count(), " police ", police, " trench cell ", cell)
	if made.is_empty(): print("DEFENCES already built"); quit(1); return
	print("DEFENCES saved ", ed.map.save())
	quit(0)
