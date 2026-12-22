extends Node
# RTS interface sounds (backlog: selection feedback + move-order sounds). There are no recorded RTS sounds yet, so these are SYNTHESISED
# placeholders generated in memory once (a click for selecting, a two-note chirp for an order, a low blip for cancel); see docs/missing-assets.md.
# Everything goes through play(key), so real clips later are a data change here. Volumes live in rts/rts.tres (sound_db).
const RATE := 22050
const VOICES := 4
var ctl: Node
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next: int = 0
var _last: Dictionary = {}                 # key -> last play time (ms): a whole squad confirming does not stack one sound per unit
var plays: int = 0

func setup(c: Node) -> void:
	ctl = c
	_streams = {&"select": _tone([[1100.0, 0.035]], 0.5), &"order": _tone([[620.0, 0.05], [880.0, 0.07]], 0.5), &"cancel": _tone([[330.0, 0.07]], 0.5),
		&"build": _tone([[520.0, 0.04], [520.0, 0.03], [780.0, 0.06]], 0.5)}
	for i in VOICES:
		var p := AudioStreamPlayer.new(); add_child(p); _players.append(p)

# notes: [[hz, seconds], ...] joined with a short fade each so there are no clicks.
func _tone(notes: Array, gain: float) -> AudioStreamWAV:
	var data := PackedByteArray()
	for n: Array in notes:
		var count := int(RATE * (n[1] as float)); var hz: float = n[0]
		var bytes := PackedByteArray(); bytes.resize(count * 2)
		for i in count:
			var t := i / float(count)
			var env := minf(t * 12.0, 1.0) * (1.0 - t) * (1.0 - t * 0.5)       # quick attack, soft decay
			bytes.encode_s16(i * 2, int(sin(TAU * hz * i / RATE) * env * gain * 32000.0))
		data.append_array(bytes)
	var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = RATE; w.stereo = false; w.data = data
	return w

func play(key: StringName) -> void:
	if not _streams.has(key): return
	var now := Time.get_ticks_msec()
	if now - (_last.get(key, -1000) as int) < 90: return
	_last[key] = now
	var p := _players[_next]; _next = (_next + 1) % _players.size()
	var bus := "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	p.stream = _streams[key]; p.bus = bus
	p.volume_db = (ctl.get("stats").get("sound_db") as float) if ctl != null and ctl.get("stats") != null else -10.0
	p.pitch_scale = randf_range(0.97, 1.03)
	p.play(); plays += 1
