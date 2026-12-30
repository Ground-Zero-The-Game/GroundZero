extends SceneTree
# Builds the launch map with the editor's own tools and saves it as editor/maps/launch_draft.json (copy to live.json to make it THE map Play Survival loads).
#   godot --headless --path godot -s res://tests/build_launch_map.gd
# Layout (east of the generated city, which stays where it is): start town, police yard north of it, prison south-east, woodland north-east,
# roads, woodland / forest patches, templated POIs (garage camp, farm yard), zones with look pools and surfaces, sandbag lines at the chokepoints.
const SEED := 2207
func _init() -> void:
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(m)
	while m.get("player") == null: await create_timer(0.5).timeout
	await create_timer(3.0).timeout
	var ed: Node = m.get("map_editor"); ed.main = m
	ed.set_active(true); await process_frame
	var pl: RefCounted = ed.pl
	# 1. the two POI templates (props only: the Apocalypse pack has no farm pieces, see docs/missing-assets.md)
	_template(ed, "Garage camp", "Camp", ["garage", "vehicles"], [["SM_Bld_AutoRepair_01", Vector3(0, 0, 0)], ["SM_Prop_Barrel_01", Vector3(11, 0, 3)], ["SM_Prop_Crate_01", Vector3(-9, 0, 5)],
		["SM_Prop_Generator_01", Vector3(-9, 0, -5)], ["SM_Prop_Sandbag_Wall_01", Vector3(0, 0, 12)], ["SM_Prop_Barrel_Water_01", Vector3(12, 0, -4)]], {"count": [3, 4], "min_road_dist": 14.0, "min_poi_dist": 45.0, "slope_max_deg": 12.0})
	_template(ed, "Farm yard", "Farm", ["farm", "water"], [["SM_Bld_WaterTank_01", Vector3(0, 0, 0)], ["SM_Env_Fence_Wood_Straight_01", Vector3(-8, 0, 10)], ["SM_Env_Fence_Wood_Straight_01", Vector3(-3, 0, 10)],
		["SM_Env_Fence_Wood_Straight_01", Vector3(2, 0, 10)], ["SM_Env_Fence_Wood_Straight_01", Vector3(7, 0, 10)], ["SM_Prop_Pallet_01", Vector3(9, 0, -3)], ["SM_Prop_Tractor_Tire_01", Vector3(-6, 0, -4)], ["SM_Prop_Barrel_02", Vector3(6, 0, 4)]], {"count": [3, 3], "min_road_dist": 14.0, "min_poi_dist": 45.0, "slope_max_deg": 10.0})
	_template(ed, "Gas station", "Shop", ["fuel", "road"], [["SM_Bld_Shop_Small_01", Vector3(0, 0, 0)], ["SM_Prop_Gaspump_01", Vector3(-7, 0, 9)], ["SM_Prop_Gaspump_02", Vector3(-3, 0, 9)], ["SM_Prop_Gaspump_Burnt_01", Vector3(1, 0, 9)], ["SM_Prop_Gaspump_Cover_01", Vector3(-3, 0, 9)], ["SM_Prop_GasCan_01", Vector3(5, 0, 6)], ["SM_Prop_Barrel_01", Vector3(8, 0, -3)]], {"count": [2, 2], "min_road_dist": 8.0, "max_road_dist": 60.0, "min_poi_dist": 70.0, "slope_max_deg": 6.0})
	# 2. regions, roads, patches, POIs: fixed regions, seeded patches and POIs
	var disc := _disc()                                                              # usable area: the sea mesh outline (tests/world_disc.json), inset 18 m, east of the city
	var clip := Geometry2D.intersect_polygons(disc, PackedVector2Array([Vector2(335, -450), Vector2(900, -450), Vector2(900, 900), Vector2(335, 900)]))
	if not clip.is_empty(): disc = clip[0]
	var fixed := [["wr.town", 518.0, 112.0], ["wr.police", 520.0, -200.0], ["wr.prison", 440.0, 470.0]]       # the 512 m woodland pack map does not fit the disc: woodland comes from the patches
	var st: Dictionary = ed.RMap.generate(ed.map, ed.cmds, SEED, 800.0, "woodland", pl, Vector2(560, 200), fixed, [Rect2(-360, -360, 720, 720)], 24.0, disc, 8.0)
	print("LAUNCH generated ", st)
	# 2b. flat ground under the patches and POIs (compact cells: no heights; regions bring their own ground), outside the regions and the city
	var no_ground: Array = [Rect2(-360, -360, 720, 720)]
	for fx: Array in fixed: no_ground.append(Rect2(Vector2(float(fx[1]), float(fx[2])) - ed.RMap.Palette.region_size(fx[0] as String) * 0.5, ed.RMap.Palette.region_size(fx[0] as String)))
	var cells := {}
	for id: int in ed.map.objects:
		var o: Dictionary = ed.map.objects[id]
		if not (o["kind"] in ["biome", "building", "prop"]) or (o["extra"] as Dictionary).has("legacy"): continue
		var p: Vector3 = ed.map.pos_of(id); var rr := float((o["extra"] as Dictionary).get("r", 6.0))
		if p.x < 380.0 or not Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), disc): continue
		for dx in [-rr, 0.0, rr]: for dz in [-rr, 0.0, rr]:
			var cx := floorf((p.x + dx) / 128.0) * 128.0 + 64.0; var cz := floorf((p.z + dz) / 128.0) * 128.0 + 64.0
			var covered := false
			for nr: Rect2 in no_ground: if nr.has_point(Vector2(cx, cz)): covered = true; break
			if not covered and Geometry2D.is_point_in_polygon(Vector2(cx, cz), _hull()): cells[Vector2i(int(cx), int(cz))] = true
	var cell_grp: Array = []
	for cv: Vector2i in cells:
		var nid: int = ed.map.call("add", {"kind": "terrain", "art": "terrain.cell", "pos": [float(cv.x), 0.0, float(cv.y)], "pinned": true, "extra": {"size": 128.0, "surface": "grass"}})
		cell_grp.append(["add", (ed.map.call("get_obj", nid) as Dictionary).duplicate(true)])
	if not cell_grp.is_empty(): ed.cmds.group(cell_grp)
	print("LAUNCH ground cells ", cells.size())
	# 2c. make the east buildable (option A, HQ Dec 30): hide the mountain landmarks that stand in the content area (x 440..1500, |z| <= 520; the far ridge stays),
	#     and lay a causeway of flat cells across the bay (x 256..512) under the road from the city edge to the town
	var hid := 0
	for id: int in ed.map.objects.keys():
		var lo: Dictionary = ed.map.objects[id]
		if lo["kind"] != "landmark" or str((lo["extra"] as Dictionary).get("geo", "")) != "mountain": continue
		var lp: Vector3 = ed.map.pos_of(id)
		if lp.x >= 440.0 and lp.x <= 1500.0 and absf(lp.z) <= 520.0:
			var lex := (lo["extra"] as Dictionary).duplicate(true); lex["deleted"] = true; ed.cmds.set_field(id, "extra", lex); hid += 1
	for rid: int in ed.map.objects.keys():                                        # the Town pack map's own west ridge pieces stand in the flat area: cut them (World's extra.cut, region-local centre + size)
		if ed.map.objects[rid]["kind"] == "world_region" and ed.map.objects[rid]["art"] == "wr.town":
			var rex := (ed.map.objects[rid]["extra"] as Dictionary).duplicate(true); rex["cut"] = [[-140, -10, 110, 180], [-106, -113, 163, 160]]; ed.cmds.set_field(rid, "extra", rex)
	var cw_grp: Array = []
	for cx in [320]:                                                          # one column of cells under the causeway: the Town region brings its own ground from x 326 on
		for cz in [-64, 64]:
			var cid: int = ed.map.call("add", {"kind": "terrain", "art": "terrain.cell", "pos": [float(cx), 0.0, float(cz)], "pinned": true, "extra": {"size": 128.0, "surface": "grass"}})
			cw_grp.append(["add", (ed.map.call("get_obj", cid) as Dictionary).duplicate(true)])
	ed.cmds.group(cw_grp)
	print("LAUNCH mountains hidden ", hid, " causeway cells ", cw_grp.size())
	# 2d. the Gas station by hand: on the causeway, beside the road from the city, a few metres off it (no random spot: the strip is all regions)
	var gst: Dictionary = ed.pl.load_template("Gas station")
	if not gst.is_empty(): ed.pl.place_template(gst, Vector3(352.0, 0.0, -26.0), 0.0, null)
	# 3. the road from the city to the town
	ed.cmds.add({"kind": "road", "art": "road.road", "pos": [330.0, 0.0, 0.0], "yaw": 0.0, "scale": 1.0, "pinned": true, "extra": {"pts": [[330.0, 0.0], [448.0, 0.0]], "lanes": 2.0, "width": 20.0}})
	# 4. zones: look pool, surface, value
	for z: Array in [["zone.density_high", [[340, -60], [710, -60], [710, 310], [340, 310]], 0.8, "oddballs", "", ""], ["zone.density_low", [[560, -330], [640, -330], [660, -250], [560, -250]], 0.3, "", "grass", ""],
			["zone.turf", [[320, 340], [570, 340], [570, 590], [320, 590]], 0.7, "", "dirt", "prisoners"], ["zone.safe", [[456, -264], [584, -264], [584, -136], [456, -136]], 0.1, "", "", ""]]:
		ed.tool = "zone"; ed.art = z[0]; ed._zone_value = z[2]; ed._zone_pool = z[3]; ed._zone_surface = z[4]; ed._zone_faction = z[5]
		ed.pts = z[1]; ed.finish_path()
	ed._zone_pool = ""; ed._zone_surface = ""; ed._zone_faction = ""
	# 5. sandbag lines at the chokepoints: the road east of the town, and the police yard gate
	for ln: Array in [[[340.0, -14.0], [340.0, -4.0]], [[340.0, 4.0], [340.0, 14.0]], [[500.0, -130.0], [510.0, -130.0]], [[530.0, -130.0], [540.0, -130.0]]]:
		ed.lt.commit(ed, ln, 0, 0.0, "sandbag")
	# 6. bounds follow the land and regions; save
	ed.set_bounds_mode("auto")
	ed.map.path = OS.get_environment("LAUNCH_OUT") if OS.get_environment("LAUNCH_OUT") != "" else "res://editor/maps/launch_draft.json"      # live.json only once World can stream it inside the perf budget
	print("LAUNCH saved ", ed.save_map(), " objects ", ed.map.objects.size())
	var kinds := {}
	for id: int in ed.map.objects: kinds[ed.map.objects[id]["kind"]] = int(kinds.get(ed.map.objects[id]["kind"], 0)) + 1
	print("LAUNCH kinds ", kinds)
	for n: String in ["Garage camp", "Farm yard"]: pass
	quit(0)

func _template(ed: Node, tname: String, cat: String, tags: Array, specs: Array, rules: Dictionary) -> void:
	var ids: Array = []
	for sp: Array in specs: ids.append(ed.place(sp[0], (sp[1] as Vector3) + Vector3(0, 0, -3000)))
	rules["biomes"] = ["temperate"]; rules["regions"] = []
	ed.pl.save_template(ids, tname, cat, tags, rules)
	for id: int in ids: ed.pl.delete([id])

func _hull() -> PackedVector2Array:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tests/world_disc.json"))
	var out := PackedVector2Array()
	if d is Dictionary: for p: Variant in (d["hull"] as Array): out.append(Vector2(float(p[0]), float(p[1])))
	return out

func _disc() -> PackedVector2Array:        # the hull inset by 30 m
	var inset := Geometry2D.offset_polygon(_hull(), -18.0)
	return inset[0] if not inset.is_empty() else _hull()
