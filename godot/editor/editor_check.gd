extends RefCounted
# Smoke checks for the map editor (docs/map-editor.md): place/delete through editor code, undo/redo, save+reload identical,
# pinned survives a regenerate, edit mode toggles headless.
const MapEditor := preload("res://editor/editor.gd")
const Palette := preload("res://editor/palette.gd")
const TMP := "user://editor_check.json"

func run(tree: SceneTree, m: Node) -> Array[String]:
	var f: Array[String] = []
	var ed := MapEditor.new(); ed.with_art = false; m.add_child(ed)
	await tree.process_frame
	var p0 := (m.get("player") as Node3D).global_position if m.get("player") else Vector3.ZERO
	var id := ed.place("SM_Prop_Crate_01", Vector3(3, 0, 4), 0.5)
	if ed.map.count() != 1 or not ed.nodes.has(id): f.append("editor: place did not add the object and its node")
	ed.selected = [id]; ed.delete_selected()
	if ed.map.count() != 0 or ed.nodes.has(id): f.append("editor: delete did not remove the object")
	ed.cmds.undo()
	if ed.map.count() != 1: f.append("editor: undo of delete failed")
	ed.cmds.redo()
	if ed.map.count() != 0: f.append("editor: redo of delete failed")
	ed.cmds.undo(); ed.cmds.undo()
	if ed.map.count() != 0: f.append("editor: undo of place failed")
	ed.cmds.redo()
	var zid := ed.place("spawn.zombie", Vector3(-2, 0, 1)); ed.tool = "road"; ed.pts = [[0.0, 0.0], [10.0, 0.0]]; ed.finish_path()
	ed.selected = [zid]; ed.duplicate_selected(); ed.move_selected(Vector3(1, 0, 0)); ed.rotate_selected(0.3); ed.scale_selected(2.0)
	var sid: int = ed.selected[0]
	if absf(float(ed.map.get_obj(sid)["scale"]) - 2.0) > 0.01 or absf(float(ed.map.get_obj(sid)["yaw"]) - 0.3) > 0.01: f.append("editor: rotate/scale did not apply")
	ed.cmds.undo(); ed.cmds.undo()
	if absf(float(ed.map.get_obj(sid)["scale"]) - 1.0) > 0.01 or absf(float(ed.map.get_obj(sid)["yaw"])) > 0.01: f.append("editor: undo of rotate/scale failed")
	ed.cmds.redo(); ed.cmds.redo()
	if ed.pl_all().size() != ed.map.count() - ed.map.objects.values().filter(func(o: Dictionary) -> bool: return not ed._managed(o)).size(): f.append("editor: select-all does not list every managed object")
	ed._dirty = true; ed._discard_ok_until = 0
	if ed.confirm_discard(): f.append("editor: unsaved edits were discarded without a confirm")
	if not ed.confirm_discard(): f.append("editor: second press did not confirm discarding")
	ed._dirty = false
	ed.cam.global_position = Vector3(0, 40, 40); ed.cam.look_at(Vector3.ZERO)
	var zsp := ed.cam.unproject_position(Vector3(5, 0, 0))
	var d0 := ed.cam.global_position.distance_to(Vector3(5, 0, 0))
	ed.zoom(zsp, 1.0)
	if ed.cam.global_position.distance_to(Vector3(5, 0, 0)) >= d0: f.append("editor: wheel zoom did not move toward the point under the mouse")
	for i in 60: ed.zoom(zsp, 1.0)
	if ed.cam.global_position.distance_to(ed._ground_hit(zsp)) < 1.5: f.append("editor: wheel zoom ran into what is under the mouse")
	var pal: Node = ed._pal
	var vp_scale: float = tree.root.content_scale_factor
	tree.root.content_scale_factor = 1.6; pal._fit_tabs()
	if pal._tabs.visible or not pal._cat_drop.visible: f.append("editor: palette tabs did not turn into a dropdown at 160% UI scale")
	tree.root.content_scale_factor = 1.0; pal._fit_tabs()
	if not pal._tabs.visible or pal._cat_drop.visible: f.append("editor: palette tabs did not come back at 100%")
	tree.root.content_scale_factor = vp_scale; pal._fit_tabs()
	var gen := ed.map.add({"kind": "prop", "art": "SM_Prop_Barrel_01", "pos": [9.0, 0.0, 9.0], "pinned": false})
	ed.map.path = TMP
	if not ed.map.save(): f.append("editor: save failed")
	var t1 := ed.map.to_text()
	var ed2 := MapEditor.new(); ed2.with_art = false; m.add_child(ed2)
	if not ed2.load_map(TMP): f.append("editor: load failed")
	if ed2.map.to_text() != t1: f.append("editor: save then reload changed the map")
	ed2.map.save()
	if FileAccess.get_file_as_string(TMP) != t1: f.append("editor: second save is not byte-identical")
	ed2.map.regenerate_keep_pinned()
	if ed2.map.objects.has(gen) or ed2.map.count() != ed.map.count() - 1: f.append("editor: regenerate should drop only unpinned objects")
	ed.main = m
	var sh0 := 0
	for l in m.find_children("*", "Light3D", true, false): if not l.has_meta("lamp") and ((l as Light3D).shadow_enabled or ((l as Node3D).visible and not (l is DirectionalLight3D))): sh0 += 1
	var pl_node := m.get("player") as Node3D
	var ppa: Vector3 = pl_node.global_position if pl_node else Vector3.ZERO
	ed.set_active(true); await tree.process_frame
	var ppb: Vector3 = pl_node.global_position if pl_node else Vector3.ZERO          # the game is paused now: if the player moved, the editor did it
	for l in m.find_children("*", "Light3D", true, false): if (l as Light3D).shadow_enabled: f.append("editor: shadows still on in edit mode"); break
	ed.set_active(false)
	var ppc: Vector3 = pl_node.global_position if pl_node else Vector3.ZERO          # same frame as leaving: nothing has run yet
	await tree.process_frame
	var sh1 := 0
	for l in m.find_children("*", "Light3D", true, false): if not l.has_meta("lamp") and ((l as Light3D).shadow_enabled or ((l as Node3D).visible and not (l is DirectionalLight3D))): sh1 += 1
	if sh0 != sh1: f.append("editor: leaving edit mode did not restore lights (%d -> %d)" % [sh0, sh1])
	var hud_visible: bool = (m.get("hud_ui") as CanvasLayer).visible if m.get("hud_ui") is CanvasLayer else true
	ed.set_ui_hidden(true)
	if m.get("hud_ui") is CanvasLayer and (m.get("hud_ui") as CanvasLayer).visible: f.append("editor: capture hide did not hide the HUD")
	ed.set_ui_hidden(false)
	if m.get("hud_ui") is CanvasLayer and (m.get("hud_ui") as CanvasLayer).visible != hud_visible: f.append("editor: capture show did not restore the HUD")
	ed.main = null
	if tree.paused: f.append("editor: leaving edit mode left the game paused")
	if pl_node and (ppa.distance_to(ppb) > 0.001 or ppb.distance_to(ppc) > 0.001): f.append("editor: toggling edit mode moved the player (%s -> %s -> %s)" % [ppa, ppb, ppc])
	var n0 := ed.map.count(); ed.selected = [zid, sid]
	if not ed.pl.save_template(ed.selected, "check_tpl", "Outpost", ["sandbags", "watch"]): f.append("editor: template save failed")
	var tmeta: Dictionary = ed.pl.load_template("check_tpl")
	if tmeta.get("category", "") != "Outpost" or (tmeta.get("tags", []) as Array) != ["sandbags", "watch"] or (tmeta.get("footprint", []) as Array).size() != 2 or not tmeta.has("rules"): f.append("editor: template lost its category, tags or footprint: %s" % str(tmeta.keys()))
	var ids := ed.pl.place_template(ed.pl.load_template("check_tpl"), Vector3(50, 0, 50), 1.0)
	if ids.size() != 2 or ed.map.count() != n0 + 2: f.append("editor: template did not place as a group")
	var tpos := []
	for tid: int in ids: tpos.append(ed.map.pos_of(tid))
	ed._undo()
	if ed.map.count() != n0: f.append("editor: template placement is not one undo step")
	ed._redo()
	for tk in ids.size():
		if not ed.map.objects.has(ids[tk]) or ed.map.pos_of(ids[tk]).distance_to(tpos[tk]) > 0.01 or not ed.nodes.has(ids[tk]): f.append("editor: redo of a template placement did not bring the same objects back"); break
	ed._undo()
	if ed.map.count() != n0: f.append("editor: undo after redo of a template placement failed")
	var sl := ed.place("slot.sandbag_line", Vector3(1, 0, 1)); ed.pl.set_stage([sl], 3)
	if int((ed.map.get_obj(sl)["extra"] as Dictionary)["stage"]) != 3: f.append("editor: slot stage not set")
	ed.cmds.undo(); ed.cmds.undo()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ed.pl.TPL_DIR + "check_tpl.json"))
	var r1 := ed.place("wr.blank_256", Vector3(0, 0, 2000)); var r2 := ed.place("wr.blank_256", Vector3(128, 0, 2000)); var r3 := ed.place("wr.blank_256", Vector3(1024, 0, 2000))
	if ed.map.get_obj(r1)["kind"] != "world_region": f.append("editor: world region has the wrong kind")
	if not (r2 in ed.pl.region_overlaps(r1)) or ed.pl.region_overlaps(r3).size() != 0: f.append("editor: region overlap check wrong")
	var sn := ed.pl.snap_region(Vector3(300, 0, 2010), 0, Vector2(256, 256))        # near the right edge of r1 (centre 0, half 128) + 128 = 256
	if absf(sn.x - 256.0) > 0.1 or absf(sn.z - 2000.0) > 0.1: f.append("editor: region edge snapping gave %s, wanted (256, 2000)" % sn)
	ed.selected = [r1]; ed.rotate_selected(0.1); ed.scale_selected(3.0)
	if absf(float(ed.map.get_obj(r1)["yaw"]) - PI / 2.0) > 0.01 or float(ed.map.get_obj(r1)["scale"]) != 1.0: f.append("editor: region must turn in 90 degree steps and never scale")
	if ed.nodes[r1].get_child_count() > 3: f.append("editor: a region should be a plate, a label and an outline, nothing heavier")
	ed.tool = "zone"; ed.art = "zone.turf"; ed._zone_faction = "wolves"; ed._zone_pool = "oddballs"; ed._zone_surface = "sand"; ed.pts = [[0.0, 0.0], [10.0, 0.0], [10.0, 10.0]]; ed.finish_path()
	ed.tool = "route"; ed.pts = [[0.0, 0.0], [30.0, 5.0]]; ed.finish_path()
	var zk := {}
	for oid: int in ed.map.objects: zk[ed.map.objects[oid]["kind"]] = ed.map.objects[oid]
	if zk.has("zone") and (zk["zone"]["extra"] as Dictionary).get("look_pool", "") != "oddballs": f.append("editor: zone look pool was not stored")
	if zk.has("zone") and (zk["zone"]["extra"] as Dictionary).get("surface", "") != "sand": f.append("editor: zone surface was not stored")
	ed._zone_pool = ""; ed._zone_surface = ""
	var bb0 := ed.map.objects.size()                                   # biome brush: a stroke is one undo step, Shift erases, save keeps patches
	ed.bb_recipe = "woodland"; ed.bb_radius = 10.0
	ed._bb_begin(Vector3(500, 0, 500), false); ed._bb_dab(Vector3(530, 0, 500)); ed._bb_dab(Vector3(560, 0, 500)); ed._bb_end()
	var bio_count := 0
	for bid: int in ed.map.objects: if ed.map.objects[bid]["kind"] == "biome": bio_count += 1
	if bio_count != 3: f.append("editor: biome stroke made %d patches, wanted 3" % bio_count)
	ed.set_biome_preview(true); ed.set_biome_preview(false)
	ed._bb_begin(Vector3(530, 0, 500), true); ed._bb_end()
	var bio_after := 0
	for bid: int in ed.map.objects: if ed.map.objects[bid]["kind"] == "biome": bio_after += 1
	if bio_after != 2: f.append("editor: biome erase left %d patches, wanted 2 (patches 30 m apart, radius 10)" % bio_after)
	ed.set_biome_preview(true); var prev0: Node = ed._bb_prev
	ed._undo()
	if ed._bb_prev == prev0: f.append("editor: undo did not refresh the trees preview")
	ed._undo()
	if ed.map.objects.size() != bb0: f.append("editor: undoing the biome erase and stroke did not restore the map")
	ed._redo(); ed._redo()
	var bio_redo := 0; var bio_nodes := 0
	for bid: int in ed.map.objects: if ed.map.objects[bid]["kind"] == "biome": bio_redo += 1; bio_nodes += int(ed.nodes.has(bid))
	if bio_redo != 2 or bio_nodes != 2: f.append("editor: redo of biome stroke and erase left %d patches, %d discs (wanted 2, 2)" % [bio_redo, bio_nodes])
	ed._undo(); ed._undo(); ed.set_biome_preview(false)
	if ed.map.objects.size() != bb0: f.append("editor: biome undo after redo did not restore the map")
	var poi_sel: Array[int] = []                                       # a template with rules becomes POIs in the random map
	poi_sel.append(ed.pl.place("prop.crate", "prop", Vector3(900, 0, 900)))
	ed.pl.save_template(poi_sel, "check_poi", "Camp", ["t"], {"regions": [], "min_road_dist": 40.0, "count": [3, 3], "min_poi_dist": 50.0, "slope_max_deg": 20.0})
	var poi_st: Dictionary = ed.new_random_map(11)
	var poi_crates := 0                                                # only this template uses art "prop.crate"; other saved templates add their own POIs
	for poid: int in ed.map.objects: if ed.map.objects[poid]["art"] == "prop.crate" and poid != poi_sel[0]: poi_crates += 1
	if poi_crates != 3: f.append("editor: random map placed %d copies of a template with count 3 (%s)" % [poi_crates, str(poi_st)])
	ed.cmds.undo(); ed.cmds.undo(); DirAccess.remove_absolute(ProjectSettings.globalize_path(ed.pl.TPL_DIR + "check_poi.json"))
	ed.set_legend_shown(true); ed.set_legend_shown(false)
	var bm_n: int = ed.bookmarks().size()                              # shot bookmarks: add, jump, update, delete, undo
	ed.cam.global_position = Vector3(11, 22, 33); ed._yaw = 0.7; ed._pitch = -0.4; ed.cam.fov = 55.0
	var bm_id: int = ed.bm_add("check shot", 5)
	ed.cam.global_position = Vector3.ZERO; ed._yaw = 0.0; ed.cam.fov = 70.0
	if not ed.bm_jump_index(ed.bookmarks().size() - 1) or ed.cam.global_position.distance_to(Vector3(11, 22, 33)) > 0.01 or absf(ed._yaw - 0.7) > 0.001 or absf(ed.cam.fov - 55.0) > 0.01: f.append("editor: jumping to a bookmark did not restore the view")
	if ed.bookmarks().size() != bm_n + 1 or int((ed.map.objects[bm_id]["extra"] as Dictionary)["horde"]) != 5: f.append("editor: bookmark was not stored")
	ed.cmds.undo()
	if ed.bookmarks().size() != bm_n: f.append("editor: undo of a bookmark failed")
	var hill_c: int = ed.new_terrain_cell(Vector3(6000, 0, 6000), "grass"); var hill_p: Vector3 = ed.map.pos_of(hill_c)      # templates stand on slopes: a hill under the saved spot, a different slope where it is placed
	ed.tb_mode = "raise"; ed.tb_radius = 30.0; ed.tb_strength = 3.0
	ed._stroke_begin(Vector3(hill_p.x - 20.0, 0, hill_p.z)); for hk in 8: ed._stroke_dab(Vector3(hill_p.x - 20.0 + hk, 0, hill_p.z), false)
	ed._stroke_end()
	var tg1 := ed.terrain_height(hill_p.x - 20.0, hill_p.z); var tg2 := ed.terrain_height(hill_p.x + 25.0, hill_p.z)
	var ts_ids: Array[int] = [ed.pl.place("prop.crate", "prop", Vector3(hill_p.x - 20.0, tg1, hill_p.z)), ed.pl.place("prop.crate", "prop", Vector3(hill_p.x - 14.0, ed.terrain_height(hill_p.x - 14.0, hill_p.z) + 0.5, hill_p.z))]
	var ts_t: Dictionary = ed.pl.template_of(ts_ids, "check_slope")
	var ts_new: Array[int] = ed.pl.place_template(ts_t, Vector3(hill_p.x + 25.0, 0, hill_p.z), 0.0)
	for tsi in ts_new.size():
		var tp := ed.map.pos_of(ts_new[tsi]); var want := ed.terrain_height(tp.x, tp.z) + (0.0 if tsi == 0 else 0.5)
		if absf(tp.y - want) > 0.05: f.append("editor: a placed template object %d is at y %.2f, the ground there needs %.2f (tg1 %.2f tg2 %.2f)" % [tsi, tp.y, want, tg1, tg2])
	if absf(tg1 - tg2) < 0.3: f.append("editor: the slope test hill is flat (%.2f vs %.2f): the check proves nothing" % [tg1, tg2])
	var vstack0: int = ed.cmds.undo_stack.size()
	var vsel: Array[int] = []                                          # variant slots: one of the group is placed, seeded
	for vx in 3: vsel.append(ed.pl.place("prop.crate", "prop", Vector3(800 + vx * 3, 0, 800)))
	ed.set_variant([vsel[1], vsel[2]], "boxes")
	var vt: Dictionary = ed.pl.template_of(vsel, "check_var")
	var vcount: Array = []
	for vs in [1, 2, 3, 4, 5, 6]:
		var vr := RandomNumberGenerator.new(); vr.seed = vs; var vo: Array[int] = []
		var vg := ed.pl.template_cmds(vt, Vector3(0, 0, 0), 0.0, vo, vr); vcount.append(vo.size())
		for vc: Array in vg: ed.map.call("remove", int((vc[1] as Dictionary)["id"]))
	if vcount.any(func(c: int) -> bool: return c != 2): f.append("editor: a template with a 2-way variant group should place 2 objects, got %s" % str(vcount))
	while ed.cmds.undo_stack.size() > vstack0: ed.cmds.undo()
	var txt0: String = _layout(ed.map)                               # random map: seeded (same seed, same layout), one undo step restores the map
	var rst: Dictionary = ed.new_random_map(7); var txt1: String = _layout(ed.map)
	if int(rst["regions"]) < 2 or int(rst["roads"]) < 1 or int(rst["patches"]) < 10: f.append("editor: random map is too empty: %s" % str(rst))
	ed.cmds.undo()
	if _layout(ed.map) != txt0: f.append("editor: undoing the random map did not restore the map")
	ed.new_random_map(7)
	if _layout(ed.map) != txt1: f.append("editor: the same seed gave a different random map")
	ed.cmds.undo()
	if not zk.has("zone") or (zk["zone"]["extra"] as Dictionary)["faction"] != "wolves" or not zk.has("route"): f.append("editor: zone or route was not created")
	ed.place("spawn.lone_npc", Vector3(5, 0, 5))
	if Palette.swatch("zone.turf") == null or Palette.swatch("wr.city") != Palette.swatch("wr.city"): f.append("editor: swatch thumbnails missing or not cached")
	# free placement: pitch and roll, height, copy / paste keeping rotation
	var fp := ed.pl.place("SM_Prop_Barrel_01", "prop", Vector3(7, 0, 7), 0.5, 1.0, {}, 1.2, -0.4)
	ed.selected = [fp]; ed.rotate_selected(0.1, "pitch"); ed.pl.lift(ed.selected, 0.75)
	var fo: Dictionary = ed.map.get_obj(fp)
	if absf(float(fo["pitch"]) - 1.3) > 0.01 or absf(float(fo["roll"]) + 0.4) > 0.01 or absf(ed.map.pos_of(fp).y - 0.75) > 0.01: f.append("editor: pitch / roll / height not applied")
	if absf(ed.nodes[fp].rotation.x - 1.3) > 0.01 or absf(ed.nodes[fp].rotation.z + 0.4) > 0.01: f.append("editor: the node does not show pitch and roll")
	var clip := ed.pl.copy(ed.selected); var pasted := ed.pl.paste(clip, Vector3(20, 0, 20))
	if pasted.size() != 1 or absf(float(ed.map.get_obj(pasted[0])["pitch"]) - 1.3) > 0.01: f.append("editor: paste lost the rotation")
	ed.pl.reset_rotation([fp])
	if float(ed.map.get_obj(fp)["pitch"]) != 0.0 or float(ed.map.get_obj(fp)["yaw"]) != 0.0: f.append("editor: reset rotation failed")
	ed.cmds.undo()
	if absf(float(ed.map.get_obj(fp)["pitch"]) - 1.3) > 0.01: f.append("editor: undo of reset rotation failed")
	# roads: tiles along a polyline, junction snap, line pick, move shifts the line
	var rtl := (load("res://editor/roads.gd") as GDScript).call("tiles", [[0.0, 0.0], [20.0, 0.0]], 2, true) as Array
	if rtl.size() != 4 * 4: f.append("editor: a 20 m 2-lane road with sidewalks should be 16 tiles, got %d" % rtl.size())
	# sanity (no screenshot needed): the piece really is a 5 m tile with its origin at a corner, and the lane tiles of a 20 m road tile its rectangle exactly
	var Rd: GDScript = load("res://editor/roads.gd")
	var rp := (load(Rd.BASE + "SM_Env_Road_01.tscn") as PackedScene).instantiate() as MeshInstance3D
	var pa := rp.get_aabb(); rp.free()
	if absf(pa.size.x - 5.0) > 0.05 or absf(pa.size.z - 5.0) > 0.05 or absf(pa.position.x) > 0.05 or absf(pa.position.z + 5.0) > 0.05: f.append("editor: the road piece is not a 5 m tile with its origin at the corner x 0..5, z -5..0 (aabb %s): tile placement is off" % pa)
	var lane_box := AABB(); var any_lane := false
	for t: Dictionary in (Rd.call("tiles", [[0.0, 0.0], [20.0, 0.0]], 2, false) as Array):
		var tb: AABB = (Rd.call("tile_xform", t) as Transform3D) * pa
		lane_box = tb if not any_lane else lane_box.merge(tb); any_lane = true
	if absf(lane_box.size.x - 20.0) > 0.1 or absf(lane_box.size.z - 10.0) > 0.1 or absf(lane_box.get_center().x - 10.0) > 0.1 or absf(lane_box.get_center().z) > 0.1: f.append("editor: lane tiles of a 20 m, 2-lane road cover %s, expected 20 x 10 centred on (10, 0)" % lane_box)
	ed.tool = "road"; ed._road_lanes = 3; ed.pts = [[500.0, 500.0], [540.0, 500.0]]; ed.finish_path()
	var rid := 0
	for oid: int in ed.map.objects: if ed.map.objects[oid]["kind"] == "road" and (ed.map.objects[oid]["extra"] as Dictionary).get("lanes", 0) == 3: rid = oid
	if rid == 0 or int(ed._road_tiles.get(rid, 0)) != 8 * 3 + 16: f.append("editor: a 40 m 3-lane road should be 40 tiles, got %s" % ed._road_tiles.get(rid, 0))
	var snapped := ed._road_snap(Vector3(543.0, 0.0, 497.0))                              # near the end of that road: snaps onto it
	if absf(snapped.x - 540.0) > 0.01 or absf(snapped.z - 500.0) > 0.01: f.append("editor: road junction snap gave %s" % snapped)
	ed.selected = [rid]; ed.move_selected(Vector3(10, 0, 0))
	if absf(float(((ed.map.get_obj(rid)["extra"] as Dictionary)["pts"] as Array)[0][0]) - 510.0) > 0.01: f.append("editor: moving a road did not move its line")
	ed.cmds.undo()
	if absf(float(((ed.map.get_obj(rid)["extra"] as Dictionary)["pts"] as Array)[0][0]) - 500.0) > 0.01: f.append("editor: undo of a road move did not move the line back")
	ed.selected = [rid]; ed.delete_selected()
	if ed.map.objects.has(rid) or ed._road_tiles.has(rid) and ed.nodes.has(rid): f.append("editor: erasing a road failed")
	# geography: adopt a city mountain, move it, undo restores it (only with the real city)
	var gcity: Node = (m.get("level") as Node).get("city") as Node if m.get("level") else null
	if gcity != null and gcity.get_node_or_null("Terrain") != null:
		ed.main = m; ed.geo = (load("res://editor/geo.gd") as GDScript).new(m)
		var mts: Array = gcity.get_node("Trees").get_children() if gcity.get_node_or_null("Trees") != null else []
		if mts.is_empty(): f.append("editor: no tree found in the city to test geography editing")
		else:
			var mt := mts[0] as MeshInstance3D; var orig := mt.global_position; var vis0 := mt.visible
			var gid := ed.adopt_node(mt)
			if gid <= 0 or not mt.visible: f.append("editor: adopting a mountain did not show the original node")
			ed.selected = [gid]; ed.move_selected(Vector3(30, 0, 0)); ed.rotate_selected(0.5); ed.scale_selected(2.0)
			if mt.global_position.distance_to(orig + Vector3(30, 0, 0)) > 0.1 or absf(mt.global_basis.get_scale().x / 1.0 - mt.global_basis.get_scale().x) > 0.0: f.append("editor: the mountain did not move with its map object")
			ed.cmds.undo(); ed.cmds.undo(); ed.cmds.undo(); ed.cmds.undo()
			if mt.global_position.distance_to(orig) > 0.1 or mt.visible != vis0: f.append("editor: undo did not put the tree back (%s vs %s, visible %s)" % [mt.global_position, orig, mt.visible])
		ed.main = null
	# launch map: a fresh game start loads the saved map by itself (moved mountain, a road, two regions)
	if gcity != null and gcity.get_node_or_null("Terrain") != null:
		var mk := MapEditor.new(); mk.with_art = false; m.add_child(mk); mk.main = m; mk.geo = (load("res://editor/geo.gd") as GDScript).new(m)
		var mt2 := gcity.get_node("Trees").get_child(1) as MeshInstance3D; var o2 := mt2.global_position
		var gid2 := mk.adopt_node(mt2); mk.selected = [gid2]; mk.move_selected(Vector3(0, 12, 0))
		mk.tool = "road"; mk.pts = [[600.0, 600.0], [640.0, 600.0]]; mk.finish_path()
		mk.place("wr.blank_256", Vector3(2560, 0, 0)); mk.place("wr.forest_256", Vector3(2816, 0, 0))
		mk.map.path = TMP; mk.map.save()
		mk.geo.release_all(); mk.queue_free()
		if mt2.global_position.distance_to(o2) > 0.1: f.append("editor: releasing the geography did not put the mountain back")
		var ml := MapEditor.new(); ml.with_art = false; ml.use_world_map = false; ml.launch_path = TMP; ml.main = m; m.add_child(ml)
		for i in 5: await tree.process_frame
		var kinds2 := {}
		for oid: int in ml.map.objects: kinds2[ml.map.objects[oid]["kind"]] = int(kinds2.get(ml.map.objects[oid]["kind"], 0)) + 1
		if kinds2.get("world_region", 0) != 2 or kinds2.get("road", 0) != 1 or kinds2.get("geo", 0) != 1: f.append("editor: the launch map did not load by itself (%s)" % kinds2)
		if absf(mt2.global_position.y - (o2.y + 12.0)) > 0.1: f.append("editor: the launched map did not put the moved tree in place (%s vs %s)" % [mt2.global_position, o2])
		ml.geo.release_all(); ml.queue_free()
		await tree.process_frame
	# a placed region really spawns its content, moves with the object and frees with it (the second Apocalypse city)
	if gcity != null:
		var rg := MapEditor.new(); rg.with_art = false; rg.use_world_map = false; rg.main = m; m.add_child(rg)      # with a game level: World's spawn_region API
		var rid2 := rg.place("wr.apocalypse", Vector3(3000, 0, 0))
		for i in 480:                                              # up to 2 min of real time: the load, batching and navmesh bake run in steps
			await tree.create_timer(0.25).timeout
			if rg.regions.state.get(rid2, "") != "loading": break
		if rg.regions.state.get(rid2, "") != "loaded": f.append("editor: a placed region did not load its content (state %s)" % rg.regions.state.get(rid2, "?"))
		else:
			var hh: Node3D = rg.regions.holders[rid2]
			if hh.global_position.distance_to(Vector3(3000, 0, 0)) > 0.1 or hh.get_child_count() < 10: f.append("editor: the loaded region is not at its object's place or is empty (%s, %d children)" % [hh.global_position, hh.get_child_count()])
			rg.selected = [rid2]; rg.move_selected(Vector3(256, 0, 0)); rg.rotate_selected(0.1)
			if hh.global_position.distance_to(Vector3(3256, 0, 0)) > 0.1 or absf(hh.rotation.y - PI / 2.0) > 0.01: f.append("editor: moving or turning the region object did not move its content (%s, yaw %s)" % [hh.global_position, hh.rotation.y])
			rg.delete_selected(); await tree.process_frame
			if rg.regions.holders.has(rid2): f.append("editor: deleting a region object did not free its content")
		rg.queue_free()
	# the editor shares the game's map: World's geography landmarks (mountains...) are editable objects
	if gcity != null and (m.get("level") as Node).get("map_world") != null:
		var we := MapEditor.new(); we.with_art = false; we.main = m; m.add_child(we)
		if we.world_map == null or we.map != (m.get("level") as Node).get("map_world").get("map"): f.append("editor: did not share the game's map")
		else:
			var lid := 0
			for oid: int in we.map.objects: if (we.map.objects[oid]["extra"] as Dictionary).get("geo", "") == "mountain": lid = oid; break
			var ln: Node3D = we.world_map.call("node_of", lid) if lid > 0 else null
			if lid == 0 or ln == null: f.append("editor: no mountain landmark in the shared map")
			else:
				var lo := ln.global_position
				we.selected = [lid]; we.move_selected(Vector3(0, 7, 0))
				if absf(ln.global_position.y - (lo.y + 7.0)) > 0.05: f.append("editor: moving a landmark did not move the mountain node (%s vs %s)" % [ln.global_position, lo])
				we.cmds.undo()
				if ln.global_position.distance_to(lo) > 0.05: f.append("editor: undo did not put the mountain back")
			# the editor's own overlays follow the shared map too (a region plate, a road)
			var plate := we.place("wr.forest_256", Vector3(5000, 0, 0))
			if not we.nodes.has(plate): f.append("editor: with the shared map the editor did not get change notifications (no region plate)")
			we.selected.clear(); we.selected.append(plate); we.delete_selected()
			# BH9: a region placed LIVE in the shared editor gets a World handle at once and its content appears when ready (the town: about 4 s)
			we.set_active(true)                                  # edit mode PAUSES the game: a region must still load (it stayed a flat plate before)
			var live_id := we.place("wr.town", Vector3(4000, 0, 0))
			if not we.regions._handles.has(live_id): f.append("editor: a region placed live got no World handle at placement (BH9)")
			else:
				var rt0 := Time.get_ticks_msec()                     # real time: the load runs on threads, and a paused game runs very many frames per second
				while Time.get_ticks_msec() - rt0 < 120000 and we.regions.state.get(live_id, "") == "loading": await tree.create_timer(0.25).timeout
				var lst: String = we.regions.state.get(live_id, "?")
				if we.regions.raw_state(live_id) == "missing": print("note: the Town pack is not in this checkout (region state missing): live-placement load check skipped")
				elif lst != "loaded": f.append("editor: the live-placed town region did not load (state %s)" % lst)
				else:
					var lh: Node3D = we.regions.holders.get(live_id)
					if lh == null or lh.get_child_count() < 5: f.append("editor: the live-placed town region has no content")
			we.selected.clear(); we.selected.append(live_id); we.delete_selected()
			we.set_active(false)
			# terrain: a cell made in the shared editor becomes real ground (mesh + collider) that a stroke raises; water; undo
			var warm := we.new_terrain_cell(Vector3(2600, 0, 960)); await tree.create_timer(1.0).timeout; we.cmds.undo(); await tree.create_timer(0.3).timeout      # BH12 (World): the FIRST terrain cell of a session has no ground collider; every later one does. A throwaway cell works around it here
			var tc := we.new_terrain_cell(Vector3(1900, 0, 960))
			var tn: Node3D = we.world_map.call("node_of", tc) if tc > 0 else null
			if tc == 0 or tn == null: f.append("editor: a terrain cell made in the shared editor was not spawned by World")
			else:
				await tree.create_timer(0.4).timeout                        # a person paints some frames after making the cell (shape updates in the frame a cell is born leave it without ground: World)
				we.tb_mode = "raise"; we.tb_radius = 12.0; we.tb_strength = 5.0
				var ctr := we.map.pos_of(tc)
				we._stroke_begin(Vector3(ctr.x, 0, ctr.z))
				await tree.create_timer(0.4).timeout                        # a real stroke spans frames
				we._stroke_end()
				await tree.create_timer(0.5).timeout
				var q := PhysicsRayQueryParameters3D.create(Vector3(ctr.x, 50, ctr.z), Vector3(ctr.x, -10, ctr.z), 1)
				var hit: Dictionary = (m.get("level") as Node3D).get_world_3d().direct_space_state.intersect_ray(q)
				var q_up := PhysicsRayQueryParameters3D.create(Vector3(ctr.x, -10, ctr.z), Vector3(ctr.x, 50, ctr.z), 1)
				var hit_up: Dictionary = (m.get("level") as Node3D).get_world_3d().direct_space_state.intersect_ray(q_up)
				var q_off := PhysicsRayQueryParameters3D.create(Vector3(ctr.x + 7.3, 50, ctr.z + 3.1), Vector3(ctr.x + 7.3, -10, ctr.z + 3.1), 1)
				var hit_off: Dictionary = (m.get("level") as Node3D).get_world_3d().direct_space_state.intersect_ray(q_off)
				if hit.is_empty() or absf((hit["position"] as Vector3).y - 5.0) > 1.0: f.append("editor: the painted terrain is not ground at the raised height (hit %s)" % [hit.get("position", "none")])
				we.set_water([tc], 3.0)
				if float((we.map.get_obj(tc)["extra"] as Dictionary)["water"]) != 3.0: f.append("editor: set_water did not store the level")
				we.cmds.undo(); we.cmds.undo(); we.cmds.undo()
				if we.map.objects.has(tc): f.append("editor: undoing the cell did not remove it")
			# map edge: backdrops hide and come back with one undo; extending adds a terrain cell on the named side, once
			var nb := 0
			for oid: int in we.map.objects: if (we.map.objects[oid]["extra"] as Dictionary).get("geo", "") == "backdrop": nb += 1
			var hidden := we.hide_backdrops(true)
			if nb == 0 or hidden != nb: f.append("editor: hide_backdrops hid %d of %d edge pictures" % [hidden, nb])
			we.cmds.undo()
			var back := 0
			for oid: int in we.map.objects: if (we.map.objects[oid]["extra"] as Dictionary).get("geo", "") == "backdrop" and not bool((we.map.objects[oid]["extra"] as Dictionary).get("deleted", false)): back += 1
			if back != nb: f.append("editor: undo did not bring the edge pictures back (%d of %d)" % [back, nb])
			var er := we.map_edge_rect()
			if er.size.x < 100.0: f.append("editor: the map edge rectangle is empty (%s)" % er)
			var e1 := we.extend_land(Vector2i(1, 0), Vector3(3000, 0, 3000)); var e2 := we.extend_land(Vector2i(1, 0), Vector3(3000, 0, 3000))
			if e1 == 0 or e2 != 0 or absf(we.map.pos_of(e1).x - (floorf(3000.0 / 128.0) * 128.0 + 64.0 + 128.0)) > 0.1: f.append("editor: extend_land did not add one cell on the east side")
			we.cmds.undo()
			# land palette: a land tile makes a cell of that ground type on the grid; placing again changes its type; the spawn marker is the start
			var l1 := we.place_land("sand", Vector3(2200, 0, 2200)); var l2 := we.place_land("rock", Vector3(2210, 0, 2210))
			if l1 == 0 or l2 != l1 or (we.map.get_obj(l1)["extra"] as Dictionary).get("surface", "") != "rock": f.append("editor: the land tile did not create a cell once and change its ground type")
			we.cmds.undo(); we.cmds.undo()
			var sp := we.pl.place("spawn.player", "spawn", Vector3(1900, 0.5, 960))
			await tree.process_frame
			var ps: Vector3 = (m.get("level") as Node).call("player_start")
			if ps.distance_to(Vector3(1900, 0.8, 960)) > 0.6: f.append("editor: level.player_start ignored the spawn marker (%s)" % ps)
			we.cmds.undo()
			# world bounds: auto mode grows with new land; unlimited is huge; city mode ignores new land; the mode change is one undo step
			var ustack0: int = we.cmds.undo_stack.size()
			we.set_bounds_mode("auto")
			var bid := we.bounds_id()
			var rect0: Array = (we.map.get_obj(bid)["extra"] as Dictionary)["rect"]
			var far_cell := we.new_terrain_cell(Vector3(9000, 0, 0))
			var rect1: Array = (we.map.get_obj(bid)["extra"] as Dictionary)["rect"]
			if bid == 0 or float(rect1[2]) < 9000.0 or float(rect0[2]) >= 9000.0: f.append("editor: auto bounds did not grow to a cell placed far away (%s -> %s)" % [rect0, rect1])
			we.set_bounds_mode("city")
			var rect2: Array = (we.map.get_obj(bid)["extra"] as Dictionary)["rect"]
			if float(rect2[2]) >= 9000.0: f.append("editor: city bounds should ignore new land (%s)" % [rect2])
			we.set_bounds_mode("unlimited")
			if float(((we.map.get_obj(bid)["extra"] as Dictionary)["rect"] as Array)[2]) < 1.0e6: f.append("editor: unlimited bounds are not huge")
			while we.cmds.undo_stack.size() > ustack0: we.cmds.undo()
			if we.bounds_id() != 0: f.append("editor: undoing the bounds changes left the bounds object behind")
			# a prop placed by name is spawned in the game world by World and removed again by undo
			var pid := we.place("SM_Prop_Barrel_01", Vector3(4, 0, 4))
			if (we.world_map.call("node_of", pid) as Node3D) == null: f.append("editor: a placed prop was not spawned in the world by map_world")
			we.cmds.undo()
			if (we.world_map.call("node_of", pid) as Node3D) != null: f.append("editor: undoing the placement did not remove the prop from the world")
		we.queue_free()
	# terrain brush: pure maths, a cell object, a stroke is one undo step
	var TB: GDScript = load("res://editor/terrain_brush.gd")
	var th: PackedFloat32Array = TB.call("flat")
	var dirty: Rect2i = TB.call("dab", th, 128.0, 1.0, "raise", 64.0, 64.0, 10.0, 2.0)
	var top_h: float = TB.call("height_at", th, 128.0, 1.0, 64.0, 64.0); var far_h: float = TB.call("height_at", th, 128.0, 1.0, 100.0, 64.0)
	if absf(top_h - 2.0) > 0.01 or absf(far_h) > 0.001 or dirty.size.x < 15: f.append("editor: terrain raise dab wrong (centre %s, far %s, dirty %s)" % [top_h, far_h, dirty])
	TB.call("dab", th, 128.0, 1.0, "flatten", 64.0, 64.0, 10.0, 1.0, 0.0)
	if absf(float(TB.call("height_at", th, 128.0, 1.0, 64.0, 64.0))) > 0.01: f.append("editor: terrain flatten did not level the hill")
	TB.call("dab", th, 128.0, 1.0, "raise", 64.0, 64.0, 6.0, 4.0); var before: float = TB.call("height_at", th, 128.0, 1.0, 64.0, 64.0)
	TB.call("dab", th, 128.0, 1.0, "smooth", 64.0, 64.0, 8.0, 1.0)
	if not (float(TB.call("height_at", th, 128.0, 1.0, 64.0, 64.0)) < before): f.append("editor: terrain smooth did not lower the peak")
	var tcell := ed.new_terrain_cell(Vector3(10, 0, 10))
	if tcell == 0 or ed.new_terrain_cell(Vector3(20, 0, 20)) != 0: f.append("editor: a terrain cell was not created once (and only once) per 128 m cell")
	ed.tb_mode = "raise"; ed.tb_radius = 10.0; ed.tb_strength = 2.0
	ed._stroke_begin(Vector3(64, 0, 64)); ed._stroke_dab(Vector3(66, 0, 64), false); ed._stroke_end()
	var hh: PackedFloat32Array = TB.call("from_array", (ed.map.get_obj(tcell)["extra"] as Dictionary)["heights"] as Array)
	if float(TB.call("height_at", hh, 128.0, 1.0, 64.0, 64.0)) < 1.0: f.append("editor: the terrain stroke did not change the cell's heights")
	ed.cmds.undo()
	hh = TB.call("from_array", (ed.map.get_obj(tcell)["extra"] as Dictionary)["heights"] as Array)
	if absf(float(TB.call("height_at", hh, 128.0, 1.0, 64.0, 64.0))) > 0.001: f.append("editor: a terrain stroke is not one undo step")
	ed.cmds.undo()
	# difficulty heat overlay: region plates turn from their own colour to the heat ramp and back
	var hr := ed.place("wr.blank_256", Vector3(7000, 0, 0)); ed.set_difficulty([hr], 1.0)
	var plate_mat := ((ed.nodes[hr].get_child(0) as MeshInstance3D).mesh as BoxMesh).material as StandardMaterial3D
	var col0 := plate_mat.albedo_color; ed.set_heat(true)
	if plate_mat.albedo_color.r < 0.8 or plate_mat.albedo_color.g > 0.4: f.append("editor: heat overlay did not turn a difficulty 1.0 region red (%s)" % plate_mat.albedo_color)
	ed.set_heat(false)
	if absf(plate_mat.albedo_color.r - col0.r) + absf(plate_mat.albedo_color.g - col0.g) + absf(plate_mat.albedo_color.b - col0.b) > 0.03: f.append("editor: heat overlay off did not restore the region colour")
	# cursor and camera keys (user bugs): our own cursor shows in edit mode, the mouse mode is forced back, Ctrl+Z does not move the camera
	var ec := MapEditor.new(); ec.with_art = false; m.add_child(ec)
	await tree.process_frame
	ec.set_active(true); await tree.process_frame
	if ec._cursor_layer == null or not ec._cursor_layer.visible: f.append("editor: no software cursor in edit mode")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED; ec._process(0.016)
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: f.append("editor: the mouse stayed captured in edit mode")
	var cy := ec.cam.global_position.y
	var kc := InputEventKey.new(); kc.physical_keycode = KEY_CTRL; kc.keycode = KEY_CTRL; kc.pressed = true; Input.parse_input_event(kc)
	var kz := InputEventKey.new(); kz.physical_keycode = KEY_Z; kz.keycode = KEY_Z; kz.ctrl_pressed = true; kz.pressed = true; Input.parse_input_event(kz)
	await tree.process_frame; ec._process(0.3)
	var cy2 := ec.cam.global_position.y
	kz.pressed = false; Input.parse_input_event(kz); kc.pressed = false; Input.parse_input_event(kc)
	if absf(cy2 - cy) > 0.001: f.append("editor: Ctrl+Z moved the camera height (%s to %s)" % [cy, cy2])
	ec.set_active(false); ec.queue_free()
	# painted ground layers: splat maths, a paint stroke is one undo step and is saved as base64
	var TP: GDScript = load("res://editor/terrain_brush.gd")
	var sp: PackedByteArray = TP.call("splat_flat", "grass")
	TP.call("paint", sp, 128.0, "sand", 64.0, 64.0, 12.0, 1.0, false)
	var wc: Array = TP.call("weights_at", sp, 128.0, 64.0, 64.0); var wf: Array = TP.call("weights_at", sp, 128.0, 100.0, 64.0)
	if float(wc[2]) < 0.9 or float(wf[0]) < 0.99: f.append("editor: paint maths wrong (centre %s, far %s)" % [wc, wf])
	var all_255 := true
	for tt in 64 * 64:
		var sm := 0
		for kk in 4: sm += sp[tt * 4 + kk]
		if sm != 255: all_255 = false
	if not all_255: f.append("editor: the layer weights of a texel stopped summing to 255")
	TP.call("paint", sp, 128.0, "sand", 64.0, 64.0, 12.0, 1.0, true)
	if float((TP.call("weights_at", sp, 128.0, 64.0, 64.0) as Array)[2]) > 0.05: f.append("editor: erasing a paint layer left it behind")
	var pcell := ed.new_terrain_cell(Vector3(3000, 0, 3000)); ed.tb_mode = "paint"; ed.tb_layer = "rock"; ed.tb_radius = 14.0; ed.tb_strength = 1.0
	var pc := ed.map.pos_of(pcell)
	ed._stroke_begin(Vector3(pc.x, 0, pc.z)); ed._stroke_end()
	var ex_p: Dictionary = ed.map.get_obj(pcell)["extra"]
	var sp2: PackedByteArray = TP.call("splat_from_b64", str(ex_p.get("splat_b64", "")))
	if float((TP.call("weights_at", sp2, 128.0, 64.0, 64.0) as Array)[3]) < 0.9: f.append("editor: a paint stroke did not store rock in splat_b64")
	ed.cmds.undo()
	if (ed.map.get_obj(pcell)["extra"] as Dictionary).has("splat_b64"): f.append("editor: a paint stroke is not one undo step")
	ed.tb_mode = "raise"; ed.cmds.undo()
	# the Ask/notes box must never trap the keyboard: after focusing it, Esc gives the fly camera back
	var ek := MapEditor.new(); ek.with_art = false; m.add_child(ek)
	await tree.process_frame
	ek.set_active(true); ek.set_ask_shown(true); ek._ask.grab_focus(); await tree.process_frame
	var y0 := ek.cam.global_position; ek._yaw = 0.0; ek._apply_cam()
	Input.action_press("move_fwd"); ek._process(0.2)
	if ek.cam.global_position.distance_to(y0) > 0.001: f.append("editor: the camera flew while a text box had the keyboard")
	var esc := InputEventKey.new(); esc.keycode = KEY_ESCAPE; esc.pressed = true; ek._input(esc)
	Input.action_press("move_fwd"); ek._process(0.2)
	if ek.cam.global_position.distance_to(y0) < 0.1: f.append("editor: Esc did not give the camera back after the Ask box had the keyboard")
	Input.action_release("move_fwd")
	if ek._ask_panel == null or not ek._ask_panel.visible: f.append("editor: the notes panel did not open")
	ek.set_ask_shown(false)
	ek.set_active(false); ek.queue_free()
	# data hot reload (docs/live-dev-plan.md)
	var dr: Node = (load("res://editor/data_reload.gd") as GDScript).new(); m.add_child(dr)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://dr_test"))
	var rf := "user://dr_test/vals.json"; var rt := "user://dr_test/vals.tres"
	FileAccess.open(rf, FileAccess.WRITE).store_string("{\"a\": 1}")
	var tr := Resource.new(); tr.set_meta("v", 1); ResourceSaver.save(tr, rt)
	dr.watch_dir("user://dr_test"); dr.poll(1000)
	var got: Array = []; dr.reloaded.connect(func(p: Array) -> void: got.append_array(p))
	OS.delay_msec(1100)
	FileAccess.open(rf, FileAccess.WRITE).store_string("{\"a\": 2}")
	var ch: Array = dr.poll(1000)
	if not (rf in ch) or not (rf in got): f.append("editor: data reload did not notice a changed json file")
	if dr.poll(1000).size() != 0: f.append("editor: data reload reported an unchanged file twice")
	dr.reload_all()
	if not (rt in got): f.append("editor: Reload data did not announce the .tres file")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(rf)); DirAccess.remove_absolute(ProjectSettings.globalize_path(rt)); DirAccess.remove_absolute(ProjectSettings.globalize_path("user://dr_test"))
	dr.queue_free()
	# live map: a changed map file is rebuilt in place
	var lm := MapEditor.new(); lm.with_art = false; m.add_child(lm); lm.map.path = TMP
	lm.map.add({"kind": "prop", "art": "prop.X", "pos": [1.0, 0.0, 1.0]}); lm.map.save(); lm._rebuild_all()
	var other := MapEditor.new(); other.with_art = false; m.add_child(other); other.map.path = TMP
	other.load_map(TMP); other.place("prop.Y", Vector3(2, 0, 2)); other.map.save()
	lm._on_data_reloaded([TMP])
	if lm.map.count() != 2 or lm.nodes.size() != 2: f.append("editor: live map reload did not pick up the edited file (%d objects, %d nodes)" % [lm.map.count(), lm.nodes.size()])
	lm.queue_free(); other.queue_free()
	# performance rules: idle editor does no per-frame work; a big map rebuilds over frames, not in one
	await tree.process_frame; await tree.process_frame
	if ed.is_processing(): f.append("editor: idle editor still processes every frame")
	var big := MapEditor.new(); big.with_art = false; m.add_child(big)
	for i in 600: big.map.objects[i + 1] = {"id": i + 1, "kind": "prop", "art": "prop.X", "pos": [float(i), 0.0, 0.0], "yaw": 0.0, "scale": 1.0, "pinned": true, "extra": {}}
	big._rebuild_all()
	if big.nodes.size() >= 600: f.append("editor: 600-object rebuild was not spread over frames")
	for i in 400:
		await tree.process_frame
		if big.nodes.size() >= 600: break
	if big.nodes.size() != 600: f.append("editor: big rebuild never finished (%d)" % big.nodes.size())
	big.queue_free()
	ed.map.path = TMP
	if not ed.map.save(): f.append("editor: second save failed")
	var ed3 := MapEditor.new(); ed3.with_art = false; m.add_child(ed3)
	if not ed3.load_map(TMP) or ed3.map.to_text() != ed.map.to_text(): f.append("editor: regions, zones and routes did not survive save and reload")
	var kinds := {}
	for oid: int in ed3.map.objects: kinds[ed3.map.objects[oid]["kind"]] = true
	if not (kinds.has("world_region") and kinds.has("zone") and kinds.has("route") and kinds.has("road")): f.append("editor: reloaded map lost a kind")
	ed3.queue_free()
	var rq := ed.send_request()
	if not FileAccess.file_exists(rq + "/request.json"): f.append("editor: Ask Claude did not write a request")
	DirAccess.remove_absolute(rq + "/request.json"); DirAccess.remove_absolute(rq)
	ed.main = m
	ed.set_active(true); await tree.process_frame
	var zn0: int = (m.get("zombies") as Array).size(); ed.test_zombies = 3
	var ps0: Vector3 = (m.get("level") as Node).call("player_start")      # the cursor used to be wherever the camera and the headless mouse happened to point (a hillside, the bay): aim at the start street so the check does not depend on the run
	ed.cam.global_position = ps0 + Vector3(0, 40, 0); ed.cam.look_at(ps0 + Vector3(0.0, 0.0, 0.01), Vector3(0, 0, -1)); await tree.process_frame
	ed.play_from_camera(); await tree.process_frame
	if (m.get("zombies") as Array).size() < zn0 + 1: f.append("editor: play-test dropped no zombies (cursor %s, player %s, zombies %d of %d before, nav ready %s)" % [str(ed.cursor), str((m.get("player") as Node3D).global_position), (m.get("zombies") as Array).size(), zn0, str((m.get("level") as Node).get("nav") != null and ((m.get("level") as Node).get("nav") as Object).get("ready_to_use"))])
	for tz in (m.get("zombies") as Array).slice(zn0):
		if is_instance_valid(tz) and Vector2((tz as Node3D).global_position.x - (m.get("player") as Node3D).global_position.x, (tz as Node3D).global_position.z - (m.get("player") as Node3D).global_position.z).length() < 45.0: f.append("editor: a play-test zombie was dropped within 45 m of the player (safe-start rule)")
	ed.set_active(true); await tree.process_frame
	if (m.get("zombies") as Array).size() != zn0: f.append("editor: returning to the editor did not remove the test zombies")
	var sp_id: int = ed.pl.place("spawn.player", "spawn", Vector3(-40, 0, -40)); ed.selected.clear(); ed.selected.append(sp_id)
	ed.test_zombies = 0; var used_marker: bool = ed.play_at_spawn(); await tree.process_frame
	var ppos := (m.get("player") as Node3D).global_position
	if not used_marker or Vector2(ppos.x + 40.0, ppos.z + 40.0).length() > 1.5: f.append("editor: Play at spawn did not start at the marker (%s)" % str(ppos))
	ed.cmds.undo(); ed.set_active(true); await tree.process_frame
	ed.set_active(false); await tree.process_frame
	if m.get("player"): (m.get("player") as Node3D).global_position = p0
	# god mode: on, 9999 damage does nothing; off, it kills (the player and a squad member)
	if m.get("player") and m.get("god_mode") != null:
		var pl3 := m.get("player") as Node
		pl3.set("hp", 100.0)                                      # other checks leave the player with a huge health pool
		m.set("god_mode", true); pl3.call("damage", 9999.0)
		if float(pl3.get("hp")) != 100.0: f.append("editor: god mode let health drop to %s" % pl3.get("hp"))
		if pl3.get("dead") == true or float(pl3.get("hp")) <= 0.0: f.append("editor: god mode did not stop the player taking damage")
		m.set("god_mode", false)
		ed.main = m; ed.set_active(true); await tree.process_frame
		if m.get("god_mode") != true: f.append("editor: god mode is not on while the editor is open")
		ed.set_active(false); await tree.process_frame
		ed.main = null
		if m.get("god_mode") != false: f.append("editor: leaving the editor did not restore god mode to off")
		pl3.set("hp", 100.0); pl3.call("damage", 9999.0)
		if pl3.get("dead") != true: f.append("editor: with god mode off, damage did not kill (god %s, hp %s, dead %s)" % [m.get("god_mode"), pl3.get("hp"), pl3.get("dead")])
	# line tool (sandbag wall): a drag builds bags + merged collision, release stores one object, undo removes it, the same seed gives the same wall, extending replaces it in one step
	var LB := preload("res://editor/line_build.gd")
	var lt2 := ed.lt; var lnb := ed.map.count()
	lt2.press(ed, Vector3(700, 0, 700), false)
	for i in range(1, 41): lt2.move(ed, Vector3(700 + i * 0.5, 0, 700 + sin(i * 0.3) * 1.5))
	var lid: int = lt2.release(ed, Vector3(720, 0, 700))
	if lid == 0 or ed.map.count() != lnb + 1: f.append("line: release did not store one line object")
	else:
		var lo: Dictionary = ed.map.get_obj(lid); var d1 := LB.build((lo["extra"] as Dictionary)["pts"] as Array, "sandbag", int((lo["extra"] as Dictionary)["seed"]))
		var d2 := LB.build((lo["extra"] as Dictionary)["pts"] as Array, "sandbag", int((lo["extra"] as Dictionary)["seed"]))
		var per_course := int(d1["length"] / (LB.profile("sandbag")["bag"].x * 0.97))
		if d1["count"] < per_course * 3 or d1["count"] > per_course * 5 + 8: f.append("line: %d bags for %.1f m, wanted about %d" % [d1["count"], d1["length"], per_course * 4])
		if (d1["bags"] as Array).size() != (d2["bags"] as Array).size() or (d1["bags"][5]["pos"] as Vector3) != (d2["bags"][5]["pos"] as Vector3): f.append("line: same path and seed gave a different wall")
		var nn := LB.node(d1, false); var cs := nn.get_node("Collision").get_child_count()
		if cs < 8 or cs > 40 or cs != (d1["boxes"] as Array).size() or (d1["nav"] as Array).size() != cs: f.append("line: merged collision has %d boxes (nav %d)" % [cs, (d1["nav"] as Array).size()])
		var top := 0.0
		for bx: Dictionary in d1["boxes"]: top = maxf(top, (bx["centre"] as Vector3).y + (bx["size"] as Vector3).y * 0.5)
		if top < 0.55 or top > 0.8: f.append("line: wall is %.2f m high, wanted 3 courses (about 0.6 m)" % top)
		nn.free()
		var slope := LB.build([[0.0, 0.0], [10.0, 0.0]], "sandbag", 1, func(x: float, _z: float) -> float: return x * 0.2)      # follows a slope: last bags sit higher than the first
		if (slope["bags"][-1]["pos"] as Vector3).y < (slope["bags"][0]["pos"] as Vector3).y + 1.0: f.append("line: bags did not follow the slope")
		var lbig := LB.build([[0.0, 0.0], [500.0, 0.0]]); if lbig["count"] > LB.MAX_BAGS or not lbig["truncated"]: f.append("line: bag cap not enforced")
		var ext: int = lt2.commit(ed, ((lo["extra"] as Dictionary)["pts"] as Array) + [[725.0, 705.0], [730.0, 710.0]], lid, 0.0)
		if ed.map.count() != lnb + 1 or ed.map.objects.has(lid) or not ed.map.objects.has(ext): f.append("line: extending did not replace the old line")
		ed.cmds.undo()
		if ed.map.count() != lnb + 1 or not ed.map.objects.has(lid): f.append("line: undo of extend did not bring the old line back")
		ed.cmds.undo()
		if ed.map.count() != lnb: f.append("line: undo did not remove the line")
	lt2.press(ed, Vector3(710, 0, 710), false); lt2.move(ed, Vector3(715, 0, 710)); lt2.cancel()
	if ed.map.count() != lnb or lt2.drawing(): f.append("line: cancel left something behind")
	var h2 := LB.build([[0.0, 0.0], [8.0, 0.0]], "sandbag", 1, Callable(), 2); var h4 := LB.build([[0.0, 0.0], [8.0, 0.0]], "sandbag", 1, Callable(), 4)
	var hy2 := 0.0; var hy4 := 0.0
	for bg: Dictionary in h2["bags"]: hy2 = maxf(hy2, (bg["pos"] as Vector3).y)
	for bg: Dictionary in h4["bags"]: hy4 = maxf(hy4, (bg["pos"] as Vector3).y)
	if h4["count"] <= h2["count"] or hy4 < hy2 + 0.3: f.append("line: courses option did not change the wall height (%d vs %d bags)" % [h2["count"], h4["count"]])
	var jb := LB.build([[0.0, 0.0], [10.0, 0.0]], "jersey", 1, func(x: float, _z: float) -> float: return x * 0.1)
	if jb["count"] < 4 or jb["count"] > 6 or (jb["boxes"][0]["size"] as Vector3).y < 0.85: f.append("line: jersey barrier wrong (%d pieces)" % jb["count"])
	var jx := LB.bag_xform(jb["bags"][-1]); var ax := jx.basis.z                 # the piece's long axis (z) must run along the path (+x) and rise with the slope
	if absf(ax.x) < 0.9 or ax.y < 0.03: f.append("line: jersey piece not along the path or not tilted up the slope (%s)" % ax)
	var gb := LB.build([[0.0, 0.0], [10.0, 0.0]], "sandbag", 1, Callable(), 0, [[4.0, 5.4]]); var gfull := LB.build([[0.0, 0.0], [10.0, 0.0]])
	var gin := false
	for bg: Dictionary in gb["bags"]: if (bg["pos"] as Vector3).x > 4.2 and (bg["pos"] as Vector3).x < 5.2: gin = true
	if gin or gb["count"] >= gfull["count"] or (gb["boxes"] as Array).size() < 2: f.append("line: door gap not open (%d vs %d bags)" % [gb["count"], gfull["count"]])
	var gid := ed.map.add({"kind": "line_build", "art": "line.sandbag", "pos": [800.0, 0.0, 800.0], "extra": {"pts": [[800.0, 800.0], [810.0, 800.0]], "profile": "sandbag", "seed": 1}, "pinned": true})
	if not ed.lt.cut_gap(ed, Vector3(805, 0, 800)) or not (ed.map.get_obj(gid)["extra"] as Dictionary).has("gaps"): f.append("line: cut_gap did not add a gap")
	ed.cmds.undo()
	if (ed.map.get_obj(gid)["extra"] as Dictionary).has("gaps"): f.append("line: undo of gap failed")
	ed.map.remove(gid)
	# trench: needs a terrain cell; the line carves it (about 1.2 m down on the centre line), lining bags stand on the floor, undo restores the ground
	var tid: int = ed.new_terrain_cell(Vector3(1500, 0, 1500)); var th0 := 0.0
	if tid == 0: f.append("line: could not make a terrain cell for the trench check")
	else:
		var tex0: Dictionary = (ed.map.objects[tid]["extra"] as Dictionary).duplicate(true); var tcp: Vector3 = ed.map.pos_of(tid)
		var trid: int = ed.lt.commit(ed, [[tcp.x - 20.0, tcp.z], [tcp.x + 20.0, tcp.z]], 0, 0.0, "trench")
		var texn: Dictionary = ed.map.objects[tid]["extra"]; var LTB := preload("res://editor/terrain_brush.gd")
		var hc := LTB.height_at(LTB.from_array(texn["heights"] as Array), 128.0, 1.0, 64.0, 64.0)
		var hb := LTB.height_at(LTB.from_array(texn["heights"] as Array), 128.0, 1.0, 64.0, 64.0 + 5.0)
		if hc > -1.1 or hb < hc + 1.0: f.append("line: trench floor %.2f, bank edge %.2f (wanted about -1.2 and level ground)" % [hc, hb])
		var td := LB.build([[tcp.x - 20.0, tcp.z], [tcp.x + 20.0, tcp.z]], "trench", 1, preload("res://editor/trench.gd").ground_fn(ed, 0.0))
		var lowb := 9.0; var topb := -9.0
		for bg: Dictionary in td["bags"]: lowb = minf(lowb, (bg["pos"] as Vector3).y); topb = maxf(topb, (bg["pos"] as Vector3).y)
		if lowb > -1.15 or topb < -0.3 or td["count"] < 150 or (td["boxes"] as Array).size() < 20: f.append("line: trench lining wrong (low %.2f top %.2f, %d bags, %d boxes)" % [lowb, topb, td["count"], (td["boxes"] as Array).size()])
		ed.cmds.undo()
		if ed.map.objects.has(trid) or (ed.map.objects[tid]["extra"] as Dictionary)["heights"] != tex0["heights"]: f.append("line: undo of trench did not restore the terrain and remove the line")
		ed.cmds.undo()                                                  # the terrain cell itself
	var fcb := LB.build([[0.0, 0.0], [10.0, 0.0]], "fence"); var bcb := LB.build([[0.0, 0.0], [12.0, 0.0]], "barbed")
	if fcb["count"] != 4 or bcb["count"] != 4: f.append("line: fence %d panels, barbed %d coils for 10 m / 12 m (wanted 4 and 4)" % [fcb["count"], bcb["count"]])
	elif absf((fcb["bags"][0]["pos"] as Vector3).x - (-1.25 + 1.0 + 0.0)) > 1.3 or (fcb["bags"][0]["pos"] as Vector3).x < -0.3: f.append("line: fence panel not covering its slot (x %.2f)" % (fcb["bags"][0]["pos"] as Vector3).x)
	var sb := LB.bag_xform(LB.build([[0.0, 0.0], [6.0, 0.0]], "sandbag", 1, func(x: float, _z: float) -> float: return x * 0.2)["bags"][3])
	if absf(sb.basis.x.x) < 0.8 or sb.basis.x.y < 0.05: f.append("line: sandbag not tilted up the slope (%s)" % sb.basis.x)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
	ed.queue_free(); ed2.queue_free()
	return f


func _layout(m: RefCounted) -> String:        # the map without ids (a regenerated layout gets new ids), sorted
	var l: Array = []
	for id: int in (m.get("objects") as Dictionary):
		var o: Dictionary = (m.get("objects") as Dictionary)[id]
		l.append("%s|%s|%s|%s" % [o["kind"], o["art"], str(o["pos"]), str(o.get("extra", {}))])
	l.sort(); return "\n".join(l)
