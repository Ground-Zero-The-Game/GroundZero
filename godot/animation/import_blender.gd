extends SceneTree
# Blender -> game: reads every .glb in animation/blender_in/ and merges its animations into animation/polygon_anims.res.
#   godot --headless --path godot -s res://animation/import_blender.gd
# - clip names lose Blender's object suffix ("Rifle_Idle_Body" -> "Rifle_Idle"); a clip with the same name replaces the old one
# - only rotation tracks (and Hips position) are kept: scale and other positions would stretch the Polygon bodies
# - the loop flag of an existing clip is kept; new clips loop only if their name ends with _Loop
const Art := preload("res://core/art.gd")
const DIR := "res://animation/blender_in/"

func _init() -> void:
	var lib := load(Art.ANIMS) as AnimationLibrary
	var added := 0; var replaced := 0
	var d := DirAccess.open(DIR)
	if d == null: print("IMPORT no folder ", DIR); quit(1); return
	for f in d.get_files():
		if not f.to_lower().ends_with(".glb") and not f.to_lower().ends_with(".gltf"): continue
		var doc := GLTFDocument.new(); var st := GLTFState.new()
		if doc.append_from_file(ProjectSettings.globalize_path(DIR + f), st) != OK: print("IMPORT cannot read ", f); continue
		var scene := doc.generate_scene(st)
		for ap in scene.find_children("*", "AnimationPlayer", true, false):
			for lname in (ap as AnimationPlayer).get_animation_library_list():
				var src := (ap as AnimationPlayer).get_animation_library(lname)
				for an in src.get_animation_list():
					var clip := _convert(src.get_animation(an))
					var name := _clean(String(an))
					if lib.has_animation(name):
						clip.loop_mode = lib.get_animation(name).loop_mode; lib.remove_animation(name); replaced += 1
					else:
						clip.loop_mode = Animation.LOOP_LINEAR if name.ends_with("_Loop") else Animation.LOOP_NONE; added += 1
					lib.add_animation(name, clip)
		scene.free()
	ResourceSaver.save(lib, Art.ANIMS)
	print("IMPORT done: ", added, " added, ", replaced, " replaced, ", lib.get_animation_list().size(), " clips in the library")
	quit()

static func _clean(n: String) -> String:
	if n.contains("|"): n = n.get_slice("|", n.get_slice_count("|") - 1)
	for suffix in ["_Body", "_GroundZeroPlayer", "_Armature"]:
		if n.ends_with(suffix): n = n.trim_suffix(suffix)
	return n

# Keeps rotation tracks, plus the Hips position; paths become "Skeleton3D:<bone>" whatever the file's node names were.
static func _convert(a: Animation) -> Animation:
	var out := Animation.new(); out.length = a.length; out.step = a.step
	for i in a.get_track_count():
		var path := String(a.track_get_path(i))
		var bone := path.get_slice(":", path.get_slice_count(":") - 1) if path.contains(":") else ""
		if bone == "": continue
		var t := a.track_get_type(i)
		if t == Animation.TYPE_ROTATION_3D:
			var j := out.add_track(Animation.TYPE_ROTATION_3D); out.track_set_path(j, NodePath("Skeleton3D:" + bone))
			for k in a.track_get_key_count(i): out.rotation_track_insert_key(j, a.track_get_key_time(i, k), a.track_get_key_value(i, k) as Quaternion)
		elif t == Animation.TYPE_POSITION_3D and bone == "Hips":
			var j := out.add_track(Animation.TYPE_POSITION_3D); out.track_set_path(j, NodePath("Skeleton3D:" + bone))
			for k in a.track_get_key_count(i): out.position_track_insert_key(j, a.track_get_key_time(i, k), a.track_get_key_value(i, k) as Vector3)
	return out
