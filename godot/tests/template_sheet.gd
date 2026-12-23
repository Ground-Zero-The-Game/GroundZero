extends SceneTree
# Template palette sheet (software render): saves three templates, opens the Templates palette and a template's panel, takes one full-UI shot.
#   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --rendering-method gl_compatibility --fixed-fps 30 --resolution 1280x720 --path godot -s res://tests/template_sheet.gd -- out.png
func _init() -> void:
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(m)
	while m.get("player") == null: await create_timer(0.5).timeout
	await create_timer(6.0).timeout
	var mu: Node = m.get("menu_ui")
	if mu != null and mu.has_method("_start"): mu.call("_start", false); await create_timer(1.0).timeout
	var ed: Node = m.get("map_editor"); ed.set_active(true); await process_frame
	var names: Array = []
	var specs := [["Garage camp", "Camp", ["garage", "vehicles"], [["SM_Bld_AutoRepair_01", Vector3(0, 0, 0)], ["SM_Prop_Barrel_01", Vector3(8, 0, 2)], ["SM_Prop_Crate_01", Vector3(-6, 0, 4)]]],
		["Apartment outpost", "Outpost", ["apartment", "sandbags"], [["SM_Bld_Apartment_01", Vector3(0, 0, 0)], ["SM_Prop_Crate_01", Vector3(10, 0, 3)]]],
		["Farm yard", "Farm", ["farm"], [["SM_Bld_AutoRepair_01", Vector3(0, 0, 0)], ["SM_Prop_Barrel_01", Vector3(-7, 0, 0)], ["SM_Prop_Barrel_01", Vector3(7, 0, 0)]]]]
	for sp: Array in specs:
		var ids: Array = []
		for o: Array in sp[3]: ids.append(ed.place(o[0], o[1] + Vector3(2000, 0, 2000)))
		ed.pl.save_template(ids, sp[0], sp[1], sp[2], {"regions": [], "min_road_dist": 30.0, "count": [1, 2], "min_poi_dist": 80.0, "slope_max_deg": 20.0})
		ed._thumbs.forget("tpl." + (sp[0] as String)); names.append(sp[0])
	(ed._pal._tab_btns["Templates"] as Button).button_pressed = true; ed._pal.cat = "Templates"; ed._pal.fill()
	await create_timer(1.0).timeout
	for i in 4: await process_frame
	var w := 0.0
	while w < 60.0 and names.any(func(n: String) -> bool: return not ed._thumbs.cache.has("tpl." + n)): await create_timer(0.5).timeout; w += 0.5
	for i in 10: await process_frame
	ed.cam.global_position = Vector3(2000, 40, 2060); ed.cam.look_at(Vector3(2000, 0, 2000))
	await create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	var args := OS.get_cmdline_user_args(); var out: String = args[0] if args.size() > 0 else "/tmp/tpl_sheet.png"
	root.get_texture().get_image().save_png(out); print("TPL SHEET saved ", w)
	var sc: ScrollContainer = null                                          # the scroll box holding the template section
	var pn: Node = ed._tpl_cat.get_parent()
	while pn != null and not (pn is ScrollContainer): pn = pn.get_parent()
	sc = pn as ScrollContainer
	sc.scroll_vertical = int(ed._tpl_cat.get_global_rect().position.y - sc.get_global_rect().position.y + sc.scroll_vertical) - 10
	await create_timer(0.5).timeout; await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.replace(".png", "_panel.png"))
	for n: String in names: DirAccess.remove_absolute(ProjectSettings.globalize_path(ed.pl.TPL_DIR + n + ".json"))
	quit(0)
