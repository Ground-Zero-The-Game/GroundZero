extends CanvasLayer
# Bug recorder. While the game runs it keeps the last 30 s of screen (2 small frames a second) and the last 30 s of microphone
# in MEMORY ONLY (a rolling buffer; on by default, Settings > Debug turns it off; a small red "REC" shows while it is on).
# Nothing is written or sent until you press F8: then it saves ONE zip to user://bug_reports/ with frames/*.jpg (the last 30 s),
# screenshot.jpg (full size, at F8), voice.wav (the last 30 s, mono), state.json. No pause, no text box: talk while you play, press F8.
# The zip goes to the public GroundZero-Reports repo (token for that repo only, put in at CI build time). See docs/debugger.md.
const Widgets := preload("res://ui/widgets.gd")
const DIR := "user://bug_reports"
const REPORTS_REPO := "Ground-Zero-The-Game/GroundZero-Reports"   # PUBLIC repo for playtest reports (the user accepted that)
const MAX_SEND := 20 * 1024 * 1024
const DRIVE_HINT := "Saved locally (no upload token in this build). Pause menu > Open bug reports folder"
const SECONDS := 30
const FRAME_EVERY := 0.5
const KEEP := 60                  # 60 frames x 0.5 s = 30 s (about 2-3 MB of jpg)
const FRAME_W := 640
const DECIM := 4                  # microphone: 44.1/48 kHz stereo -> mono, averaged 4:1 (11-12 kHz, 22 KB/s, 0.7 MB for 30 s)
const SETTINGS := "user://settings.cfg"

var recording: bool = true        # Settings > Debug
var _open: bool = false           # the old pause-and-type panel is gone; the pause menu still reads this flag
var _frames: Array[PackedByteArray] = []
var _t: float = 0.0
var _ring: PackedByteArray = PackedByteArray()   # 16-bit mono samples, SECONDS long
var _wr: int = 0
var _filled: int = 0
var _rate: int = 11025
var _acc: float = 0.0
var _accn: int = 0
var _cap: AudioEffectCapture
var _mic: AudioStreamPlayer
var _dot: Label
var _bus: int = -1
var _http: HTTPRequest
var _queue: Array[String] = []     # zip paths waiting to be sent, one at a time
var _sending: String = ""
var _stage: String = ""          # "zip" then "issue"
var _rid: String = ""
var _tok: String = ""
var _cost_us: int = 0              # time spent recording (frames + audio), for state.json and docs/optimization.md
var _cost_n: int = 0
var _cost_max: int = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS         # keeps recording through the pause menu and the RTS view
	layer = 11
	var cf := ConfigFile.new()
	if cf.load(SETTINGS) == OK: recording = cf.get_value("debug", "bug_record", true) as bool
	_dot = Label.new(); _dot.text = "● REC"; _dot.add_theme_font_size_override("font_size", 11)
	_dot.add_theme_color_override("font_color", Color(1, 0.25, 0.25, 0.8)); _dot.tooltip_text = "Bug recorder: last 30 s kept in memory. F8 saves it."
	_dot.set_anchors_preset(Control.PRESET_TOP_RIGHT); _dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dot.offset_left = -62.0; _dot.offset_right = -6.0; _dot.offset_top = 4.0; _dot.offset_bottom = 20.0   # offsets (not position): anchored to the right edge
	add_child(_dot)
	_setup_mic()
	_http = HTTPRequest.new(); _http.request_completed.connect(_on_sent); add_child(_http)
	DirAccess.make_dir_recursive_absolute(DIR)
	for f: String in DirAccess.get_files_at(DIR):        # retry anything an earlier run could not send
		if f.begins_with("report_") and f.ends_with(".zip"): _queue.append(DIR + "/" + f)
	_apply()
	_send_next()

func _setup_mic() -> void:
	_bus = AudioServer.bus_count
	AudioServer.add_bus(_bus); AudioServer.set_bus_name(_bus, "BugMic")
	AudioServer.set_bus_volume_db(_bus, -80.0)       # never play the microphone back into the game
	_cap = AudioEffectCapture.new(); _cap.buffer_length = 1.0
	AudioServer.add_bus_effect(_bus, _cap)
	_mic = AudioStreamPlayer.new(); _mic.stream = AudioStreamMicrophone.new(); _mic.bus = "BugMic"; add_child(_mic)
	_rate = int(AudioServer.get_mix_rate() / DECIM)

# Start or stop everything for the `recording` flag. Turning it off throws the buffers away.
func _apply() -> void:
	_dot.visible = recording
	if recording:
		if DisplayServer.get_name() != "headless": _mic.play()
		_ring.resize(SECONDS * _rate * 2)
	else:
		_mic.stop(); _cap.clear_buffer()
		_frames.clear(); _ring = PackedByteArray(); _wr = 0; _filled = 0

func set_recording(on: bool) -> void:
	recording = on; _apply()
	var cf := ConfigFile.new(); cf.load(SETTINGS)       # keep the other sections of the settings file
	cf.set_value("debug", "bug_record", on); cf.save(SETTINGS)

func build_menu(box: VBoxContainer) -> void:         # the pause menu's Debug tab picks this up
	box.add_child(Widgets.toggle("Bug recorder on  (keeps the last 30 s of screen and mic)", recording, set_recording,
		"Kept in memory only. Nothing is saved or sent until you press F8 or the Send button."))

func _process(dt: float) -> void:
	if not recording: return
	var t0 := Time.get_ticks_usec()
	var n := _cap.get_frames_available()
	if n > 0: push_audio(_cap.get_buffer(n))
	_t += dt
	if _t >= FRAME_EVERY and DisplayServer.get_name() != "headless":
		_t = 0.0
		var img := get_viewport().get_texture().get_image()
		if img != null and not img.is_empty():
			img.resize(FRAME_W, int(FRAME_W * img.get_height() / float(img.get_width())), Image.INTERPOLATE_BILINEAR)
			push_frame(img.save_jpg_to_buffer(0.6))
	var us := Time.get_ticks_usec() - t0
	_cost_us += us; _cost_n += 1; _cost_max = maxi(_cost_max, us)

func push_frame(jpg: PackedByteArray) -> void:
	_frames.append(jpg)
	if _frames.size() > KEEP: _frames.pop_front()

# Stereo samples in, mono 16-bit out (average of DECIM samples). Public so the smoke test can feed it.
func push_audio(buf: PackedVector2Array) -> void:
	var sz := _ring.size()
	if sz == 0: return
	for v: Vector2 in buf:
		_acc += (v.x + v.y) * 0.5; _accn += 1
		if _accn < DECIM: continue
		_ring.encode_s16(_wr, clampi(int(_acc / DECIM * 32767.0), -32768, 32767))
		_wr += 2
		if _wr >= sz: _wr = 0
		_filled = mini(_filled + 2, sz)
		_acc = 0.0; _accn = 0

func buffered_seconds() -> Dictionary:
	return {"frames_s": _frames.size() * FRAME_EVERY, "audio_s": float(_filled) / 2.0 / _rate}

func _audio_bytes() -> PackedByteArray:
	if _filled < _ring.size(): return _ring.slice(0, _filled)
	return _ring.slice(_wr) + _ring.slice(0, _wr)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and (e as InputEventKey).pressed and not (e as InputEventKey).echo and (e as InputEventKey).keycode == KEY_F8:
		save_now(); get_viewport().set_input_as_handled()

func open() -> void: save_now()       # hook: the pause menu's Debug tab button

func _say(t: String) -> void:      # notification through the HUD toast (ui/hud.gd)
	var h: Variant = get_parent().get("hud_ui")
	if h != null: (h as Node).call("toast", t, 5.0)

# Save what is in the buffers now. Returns the zip path (global) or "".
func save_now() -> String:
	if not recording:
		_say("Bug recorder is off (pause menu > Debug)"); return ""
	var state := _collect_state()
	var shot := PackedByteArray()
	if DisplayServer.get_name() != "headless":
		var full := get_viewport().get_texture().get_image()
		if full != null and not full.is_empty(): shot = full.save_jpg_to_buffer(0.85)
	var path := save_report(_frames.duplicate(), state, _audio_bytes(), shot)
	if not path.ends_with(".zip"): _say("Bug report failed: " + path); return ""
	if _token() != "":
		_queue.append(DIR + "/" + path.get_file()); _say("Saved, sending..."); _send_next()
	else:
		_say(DRIVE_HINT)               # no token in this build (dev run): the zip stays local
	return path

func _collect_state() -> Dictionary:
	var main := get_parent()
	var b := buffered_seconds()
	var d := {"build": main.get("version"), "time": Time.get_datetime_string_from_system(), "fps": Engine.get_frames_per_second(),
		"window": str(get_viewport().get_visible_rect().size), "rts": main.get("rts"), "paused": get_tree().paused,
		"buffer": {"frames_s": b["frames_s"], "audio_s": b["audio_s"], "rec_ms_avg": snappedf(_cost_us / 1000.0 / maxf(1.0, _cost_n), 0.001), "rec_ms_max": snappedf(_cost_max / 1000.0, 0.01)}}
	var p := main.get("player") as Node3D
	if p != null:
		var ap := p.get("anim") as AnimationPlayer
		d["player"] = {"pos": str(p.global_position), "velocity": str(p.get("velocity")), "hp": p.get("hp"), "dead": p.get("dead"),
			"first_person": p.get("fp"), "aiming": p.get("aiming"), "crouch": p.get("crouch"), "on_floor": p.call("is_on_floor"),
			"clip": ap.current_animation if ap != null else "", "ammo": (p.get("weapon") as Node).get("ammo")}
	var zs: Array = main.get("zombies") as Array
	var alive := 0
	for z: Variant in zs:
		if is_instance_valid(z) and not ((z as Node).get("dead") as bool): alive += 1
	d["zombies_alive"] = alive
	return d

# Upload (direct to GitHub, PUBLIC reports repo): per zip, 1) commit it to reports/<id>.zip, 2) open an issue labelled `bug` that links it.
# The token belongs to the Reports repo ONLY (Contents + Issues write); CI writes it to res://bug_token.txt at build time from a secret.
# It is never committed and the main repo is not reachable with it. No token (dev runs) or offline: the zip stays local and retries next launch.
func _token() -> String:
	if _tok == "" and FileAccess.file_exists("res://bug_token.txt"): _tok = FileAccess.get_file_as_string("res://bug_token.txt").strip_edges()
	return _tok

func _gh_headers() -> PackedStringArray:
	return PackedStringArray(["Authorization: Bearer " + _token(), "Accept: application/vnd.github+json", "User-Agent: groundzero-bugrecorder",
		"X-GitHub-Api-Version: 2022-11-28", "Content-Type: application/json"])

func _send_next() -> void:
	if _token() == "" or _sending != "" or _queue.is_empty(): return
	var path: String = _queue.pop_front()
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty() or bytes.size() > MAX_SEND:
		push_warning("bug report not sent (empty or too big): " + path); _send_next(); return
	_sending = path; _stage = "zip"
	_rid = path.get_file().trim_prefix("report_").trim_suffix(".zip") + "_" + str(bytes.size())
	var body := JSON.stringify({"message": "report " + _rid, "content": Marshalls.raw_to_base64(bytes)})
	if _http.request("https://api.github.com/repos/%s/contents/reports/%s.zip" % [REPORTS_REPO, _rid], _gh_headers(), HTTPClient.METHOD_PUT, body) != OK: _fail()

func _send_issue() -> void:
	var st := {}
	var zr := ZIPReader.new()
	if zr.open(_sending) == OK:
		var j: Variant = JSON.parse_string(zr.read_file("state.json").get_string_from_utf8())
		if j is Dictionary: st = j
		zr.close()
	_stage = "issue"
	var link := "https://github.com/%s/blob/main/reports/%s.zip" % [REPORTS_REPO, _rid]
	var body := "**Build:** `%s`\n**Report:** %s (frames, screenshot.jpg, voice.wav, state.json; 30 s before F8)\n\n**State**\n```json\n%s\n```\n_Sent by the in-game recorder (F8). A transcript of voice.wav is added as a comment by the transcribe workflow._" % [str(st.get("build", "?")).replace("`", "'"), link, JSON.stringify(_summary(st), "  ").replace("`", "'")]
	var req := JSON.stringify({"title": "Playtest report " + _rid, "body": body, "labels": ["bug"]})
	if _http.request("https://api.github.com/repos/%s/issues" % REPORTS_REPO, _gh_headers(), HTTPClient.METHOD_POST, req) != OK: _fail()

func _fail() -> void:
	_sending = ""; _stage = ""; _say("Saved locally, will retry")

func _summary(st: Dictionary) -> Dictionary:
	var pl: Dictionary = st.get("player", {})
	return {"fps": st.get("fps"), "rts": st.get("rts"), "zombies_alive": st.get("zombies_alive"), "time": st.get("time"),
		"pos": pl.get("pos"), "hp": pl.get("hp"), "clip": pl.get("clip"), "aiming": pl.get("aiming"), "first_person": pl.get("first_person"), "buffer": st.get("buffer")}

func _on_sent(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	var ok := result == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300
	if _stage == "zip" and (ok or (result == HTTPRequest.RESULT_SUCCESS and code == 422)):   # 422: this file is already there (an earlier try): go on to the issue
		_send_issue(); return
	if _stage == "issue" and ok:
		var path := _sending; _sending = ""; _stage = ""
		DirAccess.make_dir_recursive_absolute(DIR + "/sent")
		DirAccess.rename_absolute(path, DIR + "/sent/" + path.get_file())
		_say("Report sent"); _send_next(); return
	_fail()

func save_report(frames: Array[PackedByteArray], state: Dictionary, voice: PackedByteArray, shot: PackedByteArray) -> String:
	DirAccess.make_dir_recursive_absolute(DIR)
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var path := "%s/report_%s.zip" % [DIR, stamp]
	var zip := ZIPPacker.new()
	if zip.open(path) != OK: return "(could not write " + path + ")"
	for i in frames.size():
		zip.start_file("frames/%03d.jpg" % i); zip.write_file(frames[i]); zip.close_file()
	if shot.size() > 0:
		zip.start_file("screenshot.jpg"); zip.write_file(shot); zip.close_file()
	zip.start_file("state.json"); zip.write_file(JSON.stringify(state, "  ").to_utf8_buffer()); zip.close_file()
	if voice.size() > 0:
		var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.stereo = false; w.mix_rate = _rate; w.data = voice
		var tmp := DIR + "/_voice.wav"
		if w.save_to_wav(tmp) == OK:
			zip.start_file("voice.wav"); zip.write_file(FileAccess.get_file_as_bytes(tmp)); zip.close_file()
			DirAccess.remove_absolute(tmp)
	zip.close()
	return ProjectSettings.globalize_path(path)

func open_folder() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	OS.shell_open(ProjectSettings.globalize_path(DIR))
