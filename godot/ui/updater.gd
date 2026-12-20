extends Node
# In-game updates (backlog L1). Fetches latest.json from the update site every few minutes; when it names a newer version it
# toasts "Update ready" and the pause and main menus show an Update button. Pressing it saves the game, downloads the patch,
# checks its SHA-256, stages it (ui/patch.gd) and relaunches the game, which mounts the patch, skips the menu and loads the save.
# The game holds no keys: the site is public and unlisted. Any failure leaves the running game untouched.
# latest.json: {"version": "0.3.250", "file": "patch-0.3.250.pck", "sha256": "<hex>"}   (file is relative to the base URL)
const Patch := preload("res://ui/patch.gd")
const Save := preload("res://ui/save.gd")
const BASE_URL := ""                       # set when the site exists, e.g. "https://example.pages.dev/u/<secret>"; GZ_UPDATE_URL or settings.cfg [update] url override it
const EVERY := 300.0                       # seconds between checks
const TMP := "user://patch_download.tmp"
const _WARN := Color(0.95, 0.66, 0.26)
const MAX_BYTES := 150 * 1024 * 1024
signal changed
var available: Dictionary = {}             # latest.json when it is newer than this build, else empty
var busy: bool = false
var _http: HTTPRequest
var _dl: HTTPRequest
var _announced: String = ""
var _hash_tid: int = -1
var _hash: String = ""

func base() -> String:
	var u := OS.get_environment("GZ_UPDATE_URL")
	if u == "":
		var cf := ConfigFile.new()
		if cf.load("user://settings.cfg") == OK: u = str(cf.get_value("update", "url", ""))
	if u == "": u = BASE_URL
	return u.rstrip("/")

func enabled() -> bool:
	return base() != "" and (get_parent().get("version") as String) != "dev"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_http = HTTPRequest.new(); _http.timeout = 15.0; _http.request_completed.connect(_on_check); add_child(_http)
	_dl = HTTPRequest.new(); _dl.timeout = 180.0; _dl.max_redirects = 5; _dl.request_completed.connect(_on_download); add_child(_dl)
	var t := Timer.new(); t.wait_time = EVERY; t.one_shot = false; t.timeout.connect(check); add_child(t); t.start()
	get_tree().create_timer(3.0).timeout.connect(check)
	var note := Patch.take_failed_note()
	if note != "": get_tree().create_timer(2.0).timeout.connect(func() -> void: _toast(note, _WARN))


func check() -> void:
	if not enabled() or busy or _http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED: return
	_http.request(base() + "/latest.json")

func _on_check(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200: return
	var v: Variant = JSON.parse_string(body.get_string_from_utf8())
	if typeof(v) != TYPE_DICTIONARY: return
	var d := v as Dictionary
	if not (d.has("version") and d.has("file") and d.has("sha256")): return
	if Patch.cmp(str(d["version"]), get_parent().get("version") as String) <= 0:
		if not available.is_empty(): available = {}; changed.emit()
		return
	available = d; changed.emit()
	if _announced != str(d["version"]): _announced = str(d["version"]); _toast("Update ready: v%s  (Pause menu > Update)" % d["version"], Color(0.55, 0.8, 0.45))

# The Update button. Saves, downloads, verifies, stages, relaunches.
func install() -> void:
	if available.is_empty() or busy: return
	busy = true; changed.emit()
	var main := get_parent()
	if not Save.save(main):
		busy = false; changed.emit(); _toast("Update stopped: could not save your game first", _WARN); return
	_toast("Downloading update v%s ..." % available["version"], Color.WHITE)
	_dl.download_file = ProjectSettings.globalize_path(TMP)
	var err := _dl.request(base() + "/" + str(available["file"]).uri_encode())
	if err != OK: _fail("could not start the download")

func _on_download(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200: _fail("download failed (%d/%d)" % [result, code]); return
	var f := FileAccess.open(TMP, FileAccess.READ)
	if f == null or f.get_length() > MAX_BYTES or f.get_length() < 100: _fail("file size looks wrong"); return
	f.close()
	_hash_tid = WorkerThreadPool.add_task(func() -> void: _hash = FileAccess.get_sha256(ProjectSettings.globalize_path(TMP)))      # hashing off the main thread

func _process(_dt: float) -> void:
	if _hash_tid < 0 or not WorkerThreadPool.is_task_completed(_hash_tid): return
	WorkerThreadPool.wait_for_task_completion(_hash_tid); _hash_tid = -1
	if _hash.to_lower() != str(available.get("sha256", "")).to_lower(): _fail("the file did not match its checksum"); return
	if not Patch.stage_verified(TMP, str(available["version"]), _hash): _fail("could not store the update"); return
	Patch.set_resume()
	_toast("Update downloaded. Restarting ...", Color.WHITE)
	get_tree().create_timer(0.6).timeout.connect(relaunch)

func _fail(why: String) -> void:
	busy = false; changed.emit()
	if FileAccess.file_exists(TMP): DirAccess.remove_absolute(TMP)
	Patch._rm(Patch.RESUME)
	_toast("Update failed: %s. Your game is unchanged." % why, _WARN)

func relaunch() -> void:
	if OS.has_environment("GZ_UPDATE_NO_RELAUNCH"): print("GZ update staged, relaunch skipped (test)"); get_tree().quit(); return
	OS.create_process(OS.get_executable_path(), OS.get_cmdline_args())
	get_tree().quit()

func _toast(t: String, c: Color) -> void:
	var h: Variant = get_parent().get("hud_ui")
	if h != null: (h as Node).call("toast", t, 6.0, c)
