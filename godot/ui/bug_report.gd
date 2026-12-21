extends CanvasLayer
# Bug reporter. Keeps the last ~10 s of the screen as small frames. F8 starts a report (game
# pauses, microphone records, you can type a note); F8 again or Enter saves it as one zip in
# user://bug_reports/ and sends it to the bugbox Worker (BUGBOX_URL). Each zip: frames/*.jpg (the 30 s before F8, 2 per second), screenshot.jpg (full size, at F8), state.json, note.txt, voice.wav.
const DIR := "user://bug_reports"
# Where reports are sent: the "bugbox" Cloudflare Worker (see docs/debugger.md). No token lives in the game.
# Until the Worker is deployed leave this empty: reports then just stay saved locally.
const BUGBOX_URL := ""
const MAX_SEND := 8 * 1024 * 1024   # the Worker refuses bigger zips
const FRAME_EVERY := 0.5
const KEEP := 60                 # 60 frames x 0.5 s = 30 s (about 2-3 MB)
const MAX_VOICE_S := 90          # longer voice notes are cut
const DRIVE_HINT := "Drop the zip into Drive: Ground Zero / Playtests"
const FRAME_W := 640

var _frames: Array[PackedByteArray] = []
var _t: float = 0.0
var _open: bool = false
var _panel: PanelContainer
var _note: LineEdit
var _status: Label
var _rec: AudioEffectRecord
var _mic: AudioStreamPlayer
var _snapshot: Array[PackedByteArray] = []
var _shot: PackedByteArray = PackedByteArray()   # full-size screenshot taken at the moment of F8
var _state: Dictionary = {}
var _http: HTTPRequest
var _queue: Array[String] = []     # zip paths waiting to be sent, one at a time
var _sending: String = ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 11
	_panel = PanelContainer.new(); _panel.visible = false; _panel.custom_minimum_size = Vector2(620, 0); add_child(_panel)
	var mg := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]: mg.add_theme_constant_override("margin_" + side, 20)
	_panel.add_child(mg)
	var box := VBoxContainer.new(); box.add_theme_constant_override("separation", 12); mg.add_child(box)
	var title := Label.new(); title.text = "BUG REPORT"; title.add_theme_font_size_override("font_size", 28); box.add_child(title)
	_status = Label.new(); box.add_child(_status)
	_note = LineEdit.new(); _note.placeholder_text = "Type what went wrong (optional), or just talk"; box.add_child(_note)
	_note.text_submitted.connect(func(_s: String) -> void: _finish())
	var hint := Label.new(); hint.text = "F8 or Enter = save report      Esc = cancel"; box.add_child(hint)
	var ob := Button.new(); ob.text = "Open reports folder"; ob.pressed.connect(open_folder); box.add_child(ob)
	_setup_mic()
	_http = HTTPRequest.new(); _http.request_completed.connect(_on_sent); add_child(_http)
	DirAccess.make_dir_recursive_absolute(DIR)            # a fresh profile has no folder yet
	for f: String in DirAccess.get_files_at(DIR):        # retry anything an earlier run could not send
		if f.begins_with("report_") and f.ends_with(".zip"): _queue.append(DIR + "/" + f)
	_send_next()

func _setup_mic() -> void:
	var idx := AudioServer.bus_count
	AudioServer.add_bus(idx); AudioServer.set_bus_name(idx, "BugMic")
	AudioServer.set_bus_volume_db(idx, -80.0)        # never play the microphone back
	_rec = AudioEffectRecord.new(); AudioServer.add_bus_effect(idx, _rec)
	_mic = AudioStreamPlayer.new(); _mic.stream = AudioStreamMicrophone.new(); _mic.bus = "BugMic"; add_child(_mic)

func _process(dt: float) -> void:
	if _open or get_tree().paused or DisplayServer.get_name() == "headless": return
	_t += dt
	if _t < FRAME_EVERY: return
	_t = 0.0
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty(): return
	img.resize(FRAME_W, int(FRAME_W * img.get_height() / float(img.get_width())), Image.INTERPOLATE_BILINEAR)
	_frames.append(img.save_jpg_to_buffer(0.6))
	if _frames.size() > KEEP: _frames.pop_front()

func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey) or not (e as InputEventKey).pressed or (e as InputEventKey).echo: return
	var k := (e as InputEventKey).keycode
	if k == KEY_F8:
		if _open: _finish()
		else: _begin()
		get_viewport().set_input_as_handled()
	elif k == KEY_ESCAPE and _open:
		_close(); get_viewport().set_input_as_handled()

func _say(t: String) -> void:      # notification through the HUD toast (ui/hud.gd)
	var h: Variant = get_parent().get("hud_ui")
	if h != null: (h as Node).call("toast", t, 5.0)

func open() -> void:             # hook: the pause menu's Debug tab button
	if not _open: _begin()

func _begin() -> void:
	_snapshot = _frames.duplicate(); _state = _collect_state()
	_shot = PackedByteArray()
	if DisplayServer.get_name() != "headless":
		var full := get_viewport().get_texture().get_image()
		if full != null and not full.is_empty(): _shot = full.save_jpg_to_buffer(0.85)
	_open = true; get_tree().paused = true
	_panel.visible = true
	_panel.position = (Vector2(get_viewport().get_visible_rect().size) - Vector2(620, 220)) * 0.5
	_note.text = ""; _note.grab_focus()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_mic.play(); _rec.set_recording_active(true)
	_status.text = "Saved the last %d s of video. Microphone is recording: say what went wrong." % int(_snapshot.size() * FRAME_EVERY)

func _close() -> void:
	_rec.set_recording_active(false); _mic.stop()
	_open = false; _panel.visible = false; get_tree().paused = false
	var rts := get_parent().get("rts") as bool
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if rts else Input.MOUSE_MODE_CAPTURED

func _collect_state() -> Dictionary:
	var main := get_parent()
	var d := {"build": main.get("version"), "time": Time.get_datetime_string_from_system(), "fps": Engine.get_frames_per_second(),
		"window": str(get_viewport().get_visible_rect().size), "rts": main.get("rts")}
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

func _finish() -> void:
	var voice: AudioStreamWAV = _rec.get_recording() if _rec.is_recording_active() else null
	var note := _note.text
	_close()
	var path := save_report(_snapshot, _state, note, voice)
	_say("Bug report saved: " + path)
	if BUGBOX_URL == "" and path.ends_with(".zip"):
		_say("Report saved. " + DRIVE_HINT); open_folder()   # interim: no upload yet, the game never holds a token
	if BUGBOX_URL != "" and path.ends_with(".zip"):
		_queue.append(DIR + "/" + path.get_file()); _say("Sending report..."); _send_next()

# Upload: one zip at a time. The note and a short state summary travel as headers, the zip as the body.
func _send_next() -> void:
	if BUGBOX_URL == "" or _sending != "" or _queue.is_empty(): return
	var path: String = _queue.pop_front()
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty() or bytes.size() > MAX_SEND:
		push_warning("bug report not sent (empty or too big): " + path); _send_next(); return
	var st := {}
	var zr := ZIPReader.new()
	if zr.open(path) == OK:
		var j: Variant = JSON.parse_string(zr.read_file("state.json").get_string_from_utf8())
		if j is Dictionary: st = j
		var note := zr.read_file("note.txt").get_string_from_utf8() if zr.file_exists("note.txt") else ""
		zr.close()
		st["_note"] = note
	var hdr := PackedStringArray([
		"Content-Type: application/zip", "X-GZ-Client: gz-bugbox-1",
		"X-GZ-Build: " + str(st.get("build", "?")).uri_encode().substr(0, 80),
		"X-GZ-Note: " + str(st.get("_note", "")).substr(0, 600).uri_encode(),
		"X-GZ-State: " + JSON.stringify(_summary(st)).substr(0, 1500).uri_encode()])
	_sending = path
	if _http.request_raw(BUGBOX_URL, hdr, HTTPClient.METHOD_POST, bytes) != OK:
		_sending = ""; _say("Saved locally, will retry")

func _summary(st: Dictionary) -> Dictionary:
	var pl: Dictionary = st.get("player", {})
	return {"fps": st.get("fps"), "rts": st.get("rts"), "zombies_alive": st.get("zombies_alive"), "time": st.get("time"),
		"pos": pl.get("pos"), "hp": pl.get("hp"), "clip": pl.get("clip"), "aiming": pl.get("aiming"), "first_person": pl.get("first_person")}

func _on_sent(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	var path := _sending; _sending = ""
	if result == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300:
		DirAccess.make_dir_recursive_absolute(DIR + "/sent")
		DirAccess.rename_absolute(path, DIR + "/sent/" + path.get_file())
		_say("Report sent")
	else:
		_say("Saved locally, will retry")
	if result == HTTPRequest.RESULT_SUCCESS and code < 300: _send_next()

func save_report(frames: Array[PackedByteArray], state: Dictionary, note: String, voice: AudioStreamWAV) -> String:
	DirAccess.make_dir_recursive_absolute(DIR)
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var path := "%s/report_%s.zip" % [DIR, stamp]
	var zip := ZIPPacker.new()
	if zip.open(path) != OK: return "(could not write " + path + ")"
	for i in frames.size():
		zip.start_file("frames/%03d.jpg" % i); zip.write_file(frames[i]); zip.close_file()
	if _shot.size() > 0:
		zip.start_file("screenshot.jpg"); zip.write_file(_shot); zip.close_file()
	zip.start_file("state.json"); zip.write_file(JSON.stringify(state, "  ").to_utf8_buffer()); zip.close_file()
	zip.start_file("note.txt"); zip.write_file(note.to_utf8_buffer()); zip.close_file()
	if voice != null and voice.data.size() > 0:
		var tmp := DIR + "/_voice.wav"
		if _shrink_voice(voice).save_to_wav(tmp) == OK:
			zip.start_file("voice.wav"); zip.write_file(FileAccess.get_file_as_bytes(tmp)); zip.close_file()
			DirAccess.remove_absolute(tmp)
	zip.close()
	return ProjectSettings.globalize_path(path)

# The microphone records 16-bit stereo at 44.1 kHz (176 KB/s). Keep the left channel at every 4th sample (mono, 11 kHz), at most MAX_VOICE_S.
func _shrink_voice(v: AudioStreamWAV) -> AudioStreamWAV:
	if v.format != AudioStreamWAV.FORMAT_16_BITS: return v
	var fb := 4 if v.stereo else 2
	var n := mini(v.data.size() / fb / 4, int(v.mix_rate / 4.0) * MAX_VOICE_S)
	var out := PackedByteArray(); out.resize(n * 2)
	for i in n: out.encode_s16(i * 2, v.data.decode_s16(i * 4 * fb))
	var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.stereo = false; w.mix_rate = v.mix_rate / 4; w.data = out
	return w

func open_folder() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	OS.shell_open(ProjectSettings.globalize_path(DIR))
