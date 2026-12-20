extends SceneTree
# Run against a PATCH pack: godot --headless --main-pack patch.pck -s res://tests/patch_check.gd
# The patch is published on a public unlisted site, so it must hold only our code and data: no Synty/Polyart/Sonniss art, audio or baked animation.
const BAD_DIRS := ["Assets/", "CityZombies/", "BossZombies/", "sonniss", "src_", "mixamo", "animations_no_skin", "characters_with_skin"]      # raw Mixamo files (docs/mixamo-intake.md) never ship in a patch
# Godot converts our .tres/.tscn into .godot/exported/*.res/.scn: fine, except the baked Synty/Mixamo animation library.
const BAD_NAMES := ["polygon_anims"]
const BAD_EXT := ["png", "jpg", "jpeg", "webp", "svg", "exr", "hdr", "ogg", "wav", "mp3", "fbx", "glb", "gltf", "obj", "otf", "ttf", "res", "scn", "mesh", "material", "oggstr", "sample", "ctex", "mp3str"]
var files: Array[String] = []

func _walk(dir: String) -> void:
	for d in DirAccess.get_directories_at(dir): _walk(dir.path_join(d))
	for f in DirAccess.get_files_at(dir): files.append(dir.path_join(f))

func _init() -> void:
	_walk("res://")
	var bad: Array[String] = []
	for f in files:
		var lower := f.to_lower()
		var ext := f.get_extension().to_lower()
		if ext == "remap": ext = f.trim_suffix(".remap").get_extension().to_lower()
		for b: String in BAD_DIRS:
			if f.contains(b) or lower.contains(b.to_lower()): bad.append(f); break
		var converted := f.begins_with("res://.godot/exported/") and ext in ["res", "scn"]
		if ext in BAD_EXT and not converted and not bad.has(f): bad.append(f)
		for n: String in BAD_NAMES:
			if lower.contains(n) and not bad.has(f): bad.append(f)
	var has := func(p: String) -> bool: return files.has(p) or files.has(p + ".remap")
	if not (has.call("res://main.gd") as bool) or not (has.call("res://ui/patch.gd") as bool): bad.append("(main.gd or ui/patch.gd missing from the patch)")
	print("PATCH files ", files.size())
	if bad.is_empty(): print("PATCH OK")
	else: print("PATCH FAIL: ", ", ".join(bad.slice(0, 12)), " (", bad.size(), " bad)")
	quit()
