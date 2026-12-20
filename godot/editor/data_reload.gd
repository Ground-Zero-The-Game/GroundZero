extends Node
# Data hot reload (docs/live-dev-plan.md, layer 1 A): watches .tres / .res / .json files in a dev build and tells systems when one changed.
# Systems that cache values connect once: main.data_reload.reloaded.connect(func(paths: Array) -> void: ...).
signal reloaded(paths: Array)
const DEFAULT_DIRS := ["res://weapons", "res://enemies", "res://player", "res://atmosphere", "res://rts", "res://squad", "res://editor/maps", "res://editor/templates"]
const EXT := ["tres", "res", "json"]
const SLICE := 60                              # files checked per tick, so a big folder never costs a frame
var dirs: Array[String] = []
var enabled: bool = false
var _mtimes: Dictionary = {}                   # path -> modification time (0 = not seen yet)
var _paths: Array[String] = []
var _cursor: int = 0
var _timer: Timer
var _pending: Array = []

static func dev_build() -> bool:
	return OS.has_feature("editor") or OS.is_debug_build() or OS.get_environment("GZ_DEV") == "1"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for d in DEFAULT_DIRS: dirs.append(d)
	enabled = dev_build()
	set_process(false)                          # everything runs from the 1 Hz timer
	_timer = Timer.new(); _timer.wait_time = 1.0; _timer.timeout.connect(_tick); _timer.process_mode = Node.PROCESS_MODE_ALWAYS; add_child(_timer)
	if enabled: scan(); _timer.start()

func watch_dir(d: String) -> void:
	if not dirs.has(d): dirs.append(d); scan()

# Lists the watched files and records their current times (so the first tick reports nothing).
func scan() -> void:
	_paths.clear()
	for d in dirs: _collect(d)
	for p in _paths: if not _mtimes.has(p): _mtimes[p] = FileAccess.get_modified_time(p)

func _collect(d: String) -> void:
	for f in DirAccess.get_files_at(d):
		if f.get_extension() in EXT: _paths.append(d.path_join(f))
	for sub in DirAccess.get_directories_at(d): _collect(d.path_join(sub))

func _tick() -> void: poll(SLICE)

# Checks up to `n` files (the next slice); reloads and announces the ones that changed. Returns the changed paths.
func poll(n: int) -> Array:
	var changed: Array = []
	if _paths.is_empty(): return changed
	for i in mini(n, _paths.size()):
		var p := _paths[_cursor]; _cursor = (_cursor + 1) % _paths.size()
		var t := FileAccess.get_modified_time(p)
		if t != int(_mtimes.get(p, 0)): _mtimes[p] = t; changed.append(p)
	if _cursor < n: _rescan_new()                # a pass ended: pick up new files
	if not changed.is_empty(): _apply(changed)
	return changed

func _rescan_new() -> void:
	var before := _paths.size(); scan()
	if _paths.size() != before: _cursor = 0

func _apply(changed: Array) -> void:
	for p: String in changed:
		if p.get_extension() == "tres" or p.get_extension() == "res":
			ResourceLoader.load(p, "", ResourceLoader.CACHE_MODE_REPLACE)
	reloaded.emit(changed)

# The Debug key: every watched resource is reloaded now, whether or not its time changed.
func reload_all() -> void:
	scan(); var all: Array = _paths.duplicate()
	if not all.is_empty(): _apply(all)

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("reload_data"): reload_all(); get_viewport().set_input_as_handled()

func build_menu(box: VBoxContainer) -> void:     # sibling hook for Pause > Debug
	var b := Button.new(); b.text = "Reload data  (F4)"; b.custom_minimum_size = Vector2(0, 38); b.pressed.connect(reload_all); box.add_child(b)
