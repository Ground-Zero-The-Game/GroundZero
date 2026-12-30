extends SceneTree
# Top-down / angled shots of spots on the launch map. args: out_dir "name:x,z,height;..."  (run with GZ_MAP_FILE=res://editor/maps/launch_draft.json)
var out := "/tmp/launch_shots"
var m: Node
var ed: Node

func shot(name: String, pos: Vector3, look_at: Vector3) -> void:
	ed.cam.global_position = pos; ed.cam.look_at(look_at, Vector3.UP)
	ed._yaw = ed.cam.rotation.y; ed._pitch = ed.cam.rotation.x
	ed.set_ui_hidden(true)
	for i in 30: await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img: img.save_png("%s/%s.png" % [out, name]); print("SHOT saved ", name)
	ed.set_ui_hidden(false)

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]; DirAccess.make_dir_recursive_absolute(out)
	m = (load("res://main.tscn") as PackedScene).instantiate(); root.add_child(m)
	while m.get("player") == null: await create_timer(0.5).timeout
	var waited := 0.0
	while waited < 180.0:                       # regions build in the background (police kit, town...): wait until none is loading
		await create_timer(2.0).timeout; waited += 2.0
		var lv: Node = m.get("level"); var pend := 0
		if lv != null and lv.get("regions") != null:
			var recs: Variant = (lv.get("regions") as Object).get("_r")
			if recs is Dictionary: for k in (recs as Dictionary): if str(((recs as Dictionary)[k] as Dictionary).get("state", "")) == "loading": pend += 1
		if pend == 0 and waited >= 25.0: break
	print("SHOT regions settled after ", waited, " s")
	var mu: Node = m.get("menu_ui")
	if mu != null and mu.has_method("_start"): mu.call("_start", false); await create_timer(1.0).timeout
	ed = m.get("map_editor"); ed.set_active(true); await process_frame
	for spec: String in String(args[1]).split(";"):
		var p := spec.split(":"); var v := p[1].split(",")
		var at := Vector3(float(v[0]), 0, float(v[1])); var h := float(v[2])
		if m.get("player"): (m.get("player") as Node3D).global_position = at + (Vector3(float(v[5]), 1, float(v[6])) if v.size() > 6 else Vector3(0, 1, 0))       # optional: stand the figure beside the thing
		var mw: Node = ed.get("world_map")                      # the region/road stream follows the camera: point it at the spot and wait for it
		if mw != null and mw.get("stream") != null: (mw.get("stream") as Node).set("focus_override", at)
		ed.cam.global_position = at + Vector3(0, 20, 0)
		var w2 := 0.0
		while w2 < 90.0:
			await create_timer(2.0).timeout; w2 += 2.0
			var lv2: Node = m.get("level"); var busy := 0
			if lv2 != null and lv2.get("regions") != null:
				for k in (lv2.get("regions") as Object).get("_r"): if str(((lv2.get("regions") as Object).get("_r") as Dictionary)[k].get("state", "")) == "loading": busy += 1
			if busy == 0 and w2 >= 6.0: break
		for i in 30: await process_frame
		var back := float(v[3]) if v.size() > 3 else 0.01
		var side := float(v[4]) if v.size() > 4 else 0.0
		await shot(p[0], at + Vector3(side, h, back), at)
	quit(0)
