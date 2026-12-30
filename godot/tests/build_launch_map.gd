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
	var st: Dictionary = ed.RMap.generate(ed.map, ed.cmds, SEED, 800.0, "woodland", null, Vector2(560, 200), fixed, [Rect2(-360, -360, 720, 720)], 100000.0, disc, 8.0)   # regions and roads only: no patches or POIs over open water (QA, Dec 30)
	print("LAUNCH generated ", st)
	# 2b. (no flat ground cells under patches/POIs any more: there are none; a 128 m cell over open water is a hard-edged tan block)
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
			var rex := (ed.map.objects[rid]["extra"] as Dictionary).duplicate(true); rex["cut"] = [[-140, -10, 110, 180], [-106, -113, 163, 160], [-106, -205, 130, 60], [166, 46, 110, 110], [270, -65, 110, 110]]       # west and north-west ridges, and the east ridges that stood alone on the water; ed.cmds.set_field(rid, "extra", rex)
	for rid: int in ed.map.objects.keys():                                        # the Town pack map's own ridge pieces stand where the flat area and the water should be: cut them (World's extra.cut, region-local centre + size)
		if ed.map.objects[rid]["kind"] == "world_region" and ed.map.objects[rid]["art"] == "wr.town":
			var rex := (ed.map.objects[rid]["extra"] as Dictionary).duplicate(true); rex["cut"] = [[-140, -10, 110, 180], [-106, -113, 163, 160], [-106, -205, 130, 60], [166, 46, 110, 110], [270, -65, 110, 110]]; rex["clear"] = [[2.0, -95.6, 16.0, 3.0]]; ed.cmds.set_field(rid, "extra", rex)         # clear: the pack's fence line across the Town road (World, Dec 30)
	var bridge_done := false                                                      # the original east bridge span stands over the causeway and its abutment blocks the road: hide it (World, Dec 30)
	for lid: int in ed.map.objects.keys():
		var lo2: Dictionary = ed.map.objects[lid]
		if lo2["kind"] == "landmark" and str((lo2["extra"] as Dictionary).get("legacy", "")) == "Ground/SM_Env_Bridge_01 (1)":
			var bex := (lo2["extra"] as Dictionary).duplicate(true); bex["deleted"] = true; ed.cmds.set_field(lid, "extra", bex); bridge_done = true
	if not bridge_done: ed.cmds.add({"kind": "landmark", "art": "SM_Env_Bridge_01", "pos": [509.2, 9.5, 1.0], "yaw": -1.570793, "scale": 1.0, "pinned": false, "extra": {"deleted": true, "euler": [0.0, -1.570793, 0.0], "geo": "landmark", "legacy": "Ground/SM_Env_Bridge_01 (1)", "scale0": 1.0, "scale3": [1.0, 1.0, 1.0]}})
	# the causeway is the road only (road tiles bring their own deck), with lamps, barriers and two wrecks along it
	var cwp := [["SM_Prop_Streetlamp_01", 345.0, -11.5, 0.0], ["SM_Prop_Streetlamp_01", 345.0, 11.5, PI], ["SM_Prop_Streetlamp_01", 385.0, -11.5, 0.0], ["SM_Prop_Streetlamp_01", 385.0, 11.5, PI], ["SM_Prop_Streetlamp_01", 425.0, -11.5, 0.0], ["SM_Prop_Streetlamp_01", 425.0, 11.5, PI],
		["SM_Prop_Barrier_Concrete_01", 362.0, 4.0, PI / 2], ["SM_Prop_Barrier_Concrete_01", 366.0, -6.0, PI / 2.3], ["SM_Prop_Cone_01", 360.0, 1.0, 0.0], ["SM_Prop_Cone_01", 360.5, -3.0, 0.0], ["SM_Veh_Car_Medium_01", 398.0, 5.0, 0.3], ["SM_Veh_Truck_01", 412.0, -5.0, -0.2]]
	var cw_grp: Array = []
	for cp: Array in cwp:
		var pid: int = ed.map.call("add", {"kind": "prop", "art": cp[0], "pos": [float(cp[1]), 0.0, float(cp[2])], "yaw": float(cp[3]), "scale": 1.0, "pinned": true, "extra": {}})
		cw_grp.append(["add", (ed.map.call("get_obj", pid) as Dictionary).duplicate(true)])
	ed.cmds.group(cw_grp)
	print("LAUNCH mountains hidden ", hid, " causeway props ", cw_grp.size())
	# 3. the road from the city to the town
	ed.cmds.add({"kind": "road", "art": "road.road", "pos": [278.0, 0.0, 0.0], "yaw": 0.0, "scale": 1.0, "pinned": true, "extra": {"pts": [[278.0, 0.0], [448.0, 0.0]], "lanes": 2.0, "width": 20.0}})
	# 4. zones: look pool, surface, value
	for z: Array in [["zone.density_high", [[340, -60], [710, -60], [710, 310], [340, 310]], 0.8, "oddballs", "", ""], ["zone.density_low", [[560, -330], [640, -330], [660, -250], [560, -250]], 0.3, "", "grass", ""],
			["zone.turf", [[320, 340], [570, 340], [570, 590], [320, 590]], 0.7, "", "dirt", "prisoners"], ["zone.safe", [[456, -264], [584, -264], [584, -136], [456, -136]], 0.1, "", "", ""]]:
		ed.tool = "zone"; ed.art = z[0]; ed._zone_value = z[2]; ed._zone_pool = z[3]; ed._zone_surface = z[4]; ed._zone_faction = z[5]
		ed.pts = z[1]; ed.finish_path()
	ed._zone_pool = ""; ed._zone_surface = ""; ed._zone_faction = ""
	# 5. (sandbag lines: no longer drawn here; the Sandbags thread owns the launch defences, tests/build_launch_defences.gd, and each of my four lines cost 63 instances that are never streamed out)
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
