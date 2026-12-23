extends SceneTree
# Saves a small template and renders its palette picture (software render):
#   xvfb-run -a -s "-screen 0 640x360x24" godot --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 640x360 --path godot -s res://tests/template_shot.gd -- out.png
func _init() -> void:
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(m)
	while m.get("player") == null: await create_timer(0.5).timeout
	await create_timer(6.0).timeout
	var mu: Node = m.get("menu_ui")
	if mu != null and mu.has_method("_start"): mu.call("_start", false); await create_timer(1.0).timeout
	var ed: Node = m.get("map_editor"); ed.set_active(true); await process_frame
	var ids: Array = []
	for spec: Array in [["SM_Bld_AutoRepair_01", Vector3(0, 0, 0)], ["SM_Prop_Barrel_01", Vector3(8, 0, 2)], ["SM_Prop_Crate_01", Vector3(-6, 0, 4)]]:
		if ed.pl.cmds != null: ids.append(ed.place(spec[0], spec[1]))
	ed.pl.save_template(ids, "shot_tpl", "Camp", ["test"])
	ed._thumbs.forget("tpl.shot_tpl"); ed._thumbs.request("tpl.shot_tpl")
	var w := 0.0
	while not ed._thumbs.cache.has("tpl.shot_tpl") and w < 60.0: await create_timer(0.5).timeout; w += 0.5
	var args := OS.get_cmdline_user_args(); var out: String = args[0] if args.size() > 0 else "/tmp/tpl.png"
	if ed._thumbs.cache.has("tpl.shot_tpl"): (ed._thumbs.cache["tpl.shot_tpl"] as Texture2D).get_image().save_png(out); print("TPL SHOT saved ", w)
	else: print("TPL SHOT missing")
	DirAccess.remove_absolute(ed.pl.TPL_DIR + "shot_tpl.json")
	quit(0)
