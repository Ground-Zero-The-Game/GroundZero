extends Node
# One entry point for sounds: `Sfx.play("ui_click")` (preload as `const Sfx := preload("res://ui/sfx.gd")`).
# Each key maps to a row in TABLE: bus, volume (dB), and either a recorded `clip` (res:// path) or a synthesised placeholder `tone`
# [Hz, seconds]. Other threads add rows with `Sfx.register(key, row)` (e.g. rts/rts_sounds.gd can route its keys here once clips exist).
# Buses come from Settings: Master, Music, SFX, Ambient, UI (volume sliders in Pause > Audio). Eight pooled players, nothing allocated per call.
const POOL := 8
const RATE := 22050
const TABLE := {
	"ui_click": {"bus": "UI", "db": -10.0, "tone": [760.0, 0.05]},
	"ui_back": {"bus": "UI", "db": -10.0, "tone": [520.0, 0.06]},
	"ui_toggle": {"bus": "UI", "db": -12.0, "tone": [640.0, 0.04]},
	"ui_error": {"bus": "UI", "db": -9.0, "tone": [200.0, 0.14]},
	"ui_pickup": {"bus": "UI", "db": -9.0, "tone": [980.0, 0.08]},
	"ui_toast": {"bus": "UI", "db": -14.0, "tone": [440.0, 0.09]},
}
static var _inst: Node
static var _rows: Dictionary = {}              # key -> row (TABLE copy plus registered rows)
static var _streams: Dictionary = {}           # key -> AudioStream, built once
var _players: Array[AudioStreamPlayer] = []
var _next: int = 0

# Call once from main: creates the pool.
static func setup(parent: Node) -> void:
	if _inst != null and is_instance_valid(_inst): return
	_rows = (TABLE as Dictionary).duplicate(true)
	_inst = (load("res://ui/sfx.gd") as GDScript).new() as Node; _inst.name = "Sfx"; parent.add_child(_inst)

static func register(key: String, row: Dictionary) -> void:
	_rows[key] = row; _streams.erase(key)

static func has(key: String) -> bool: return _rows.has(key)

static func play(key: String, db_offset: float = 0.0, pitch: float = 1.0) -> void:
	if _inst == null or not is_instance_valid(_inst) or not _rows.has(key): return
	_inst.call("_play", key, db_offset, pitch)

func _ready() -> void:
	for i in POOL:
		var p := AudioStreamPlayer.new(); add_child(p); _players.append(p)

func _play(key: String, db_offset: float, pitch: float) -> void:
	var row: Dictionary = _rows[key]
	var st: AudioStream = _stream(key, row)
	if st == null: return
	var p := _players[_next]; _next = (_next + 1) % POOL
	p.stream = st; p.bus = row.get("bus", "SFX") as String if AudioServer.get_bus_index(row.get("bus", "SFX") as String) >= 0 else "Master"
	p.volume_db = float(row.get("db", 0.0)) + db_offset; p.pitch_scale = pitch; p.play()

func _stream(key: String, row: Dictionary) -> AudioStream:
	if _streams.has(key): return _streams[key] as AudioStream
	var st: AudioStream = null
	var clip := row.get("clip", "") as String
	if clip != "" and ResourceLoader.exists(clip): st = load(clip) as AudioStream
	elif row.has("tone"): st = _tone((row["tone"] as Array)[0] as float, (row["tone"] as Array)[1] as float)
	_streams[key] = st; return st

static func _tone(hz: float, secs: float) -> AudioStreamWAV:          # placeholder blip: sine with a quick decay
	var n := int(RATE * secs); var d := PackedByteArray(); d.resize(n * 2)
	for i in n:
		var t := float(i) / n; var v := sin(TAU * hz * i / RATE) * (1.0 - t) * (1.0 - t) * 0.6
		d.encode_s16(i * 2, int(v * 32767.0))
	var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = RATE; w.stereo = false; w.data = d
	return w
