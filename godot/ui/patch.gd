extends RefCounted
# Patch bootstrap (L1 in-game updates). KEEP THIS FILE SMALL AND STABLE: it runs before any patch is loaded, from the base build.
# A patch is a .pck with only our code and data (no art, no audio, no baked animation data). The updater (ui/updater.gd) downloads
# and verifies it into user://patch.pck; at the next start ui/boot.gd calls Patch.boot() BEFORE the game loads, which mounts it
# over the base files. Safety: a patch not newer than the base build is deleted; a patch that crashed the last start is deleted.
const PATCH := "user://patch.pck"
const META := "user://patch.json"          # {"version": "0.3.250", "sha256": "..."} of the staged patch
const TRY := "user://patch_try.flag"       # exists from "mounting a patch" until the game reached its world: a leftover means it crashed
const RESUME := "user://resume.flag"       # an update just relaunched the game: skip the menu, load the save
const FAILED := "user://patch_failed.txt"  # why the last patch was thrown away (shown once as a toast)

# "0.3.250" vs "0.3.249": 1, 0 or -1. Anything that is not numbers ("dev") counts as 0.
static func cmp(a: String, b: String) -> int:
	var pa := a.strip_edges().trim_prefix("v").split(".")
	var pb := b.strip_edges().trim_prefix("v").split(".")
	for i in maxi(pa.size(), pb.size()):
		var x := (pa[i].to_int() if i < pa.size() else 0)
		var y := (pb[i].to_int() if i < pb.size() else 0)
		if x != y: return 1 if x > y else -1
	return 0

static func _rm(p: String) -> void:
	if FileAccess.file_exists(p): DirAccess.remove_absolute(p)

static func _note(t: String) -> void:
	var f := FileAccess.open(FAILED, FileAccess.WRITE)
	if f: f.store_string(t); f.close()

static func meta() -> Dictionary:
	if not FileAccess.file_exists(META): return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(META))
	return v as Dictionary if typeof(v) == TYPE_DICTIONARY else {}

static func discard(why: String) -> void:
	_rm(PATCH); _rm(META); _rm(TRY)
	if why != "": _note(why)

# Called once at start-up, before main.tscn loads. Returns the version of the mounted patch, or "".
static func boot(base_version: String) -> String:
	if FileAccess.file_exists(TRY): discard("The last update did not start, so it was removed. Playing the base build."); return ""
	if not FileAccess.file_exists(PATCH): return ""
	var m := meta()
	var ver := str(m.get("version", ""))
	if ver == "" or cmp(ver, base_version) <= 0: discard(""); return ""            # old or unlabelled patch: the base build is newer
	var f := FileAccess.open(TRY, FileAccess.WRITE)
	if f: f.close()
	if not ProjectSettings.load_resource_pack(PATCH, true): discard("The update file could not be loaded."); return ""
	return ver

# The game reached its world with the patch mounted: it works.
static func confirm() -> void: _rm(TRY)

static func sha256_ok(path: String, want: String) -> bool:
	return FileAccess.file_exists(path) and FileAccess.get_sha256(path).to_lower() == want.strip_edges().to_lower()

# Same, when the caller already checked the hash (the updater hashes on a worker thread so a big file never stalls a frame).
static func stage_verified(tmp: String, version: String, sha: String) -> bool:
	_rm(PATCH)
	if DirAccess.rename_absolute(tmp, PATCH) != OK: return false
	var f := FileAccess.open(META, FileAccess.WRITE)
	if f == null: return false
	f.store_string(JSON.stringify({"version": version, "sha256": sha})); f.close(); return true

# Moves a downloaded, hash-checked file into place. Never touches the installed game.
static func stage(tmp: String, version: String, sha: String) -> bool:
	if not sha256_ok(tmp, sha): return false
	_rm(PATCH)
	if DirAccess.rename_absolute(tmp, PATCH) != OK: return false
	var f := FileAccess.open(META, FileAccess.WRITE)
	if f == null: return false
	f.store_string(JSON.stringify({"version": version, "sha256": sha})); f.close(); return true

static func set_resume() -> void:
	var f := FileAccess.open(RESUME, FileAccess.WRITE)
	if f: f.close()

static func take_resume() -> bool:
	var had := FileAccess.file_exists(RESUME)
	_rm(RESUME); return had

static func take_failed_note() -> String:
	if not FileAccess.file_exists(FAILED): return ""
	var t := FileAccess.get_file_as_string(FAILED); _rm(FAILED); return t
