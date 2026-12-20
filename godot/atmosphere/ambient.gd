extends Node
# Ambient sound (thread GZ · Atmosphere). Looping beds (wind, city hum, birds by day, crickets at night) and random far-off
# one-shots (gunfire, a groan, a metal clang) placed in 3D around the camera. All data in atmosphere.tres (atmo_data.gd).
# Everything plays on the "Ambient" bus: it ducks while the player shoots. Hooks: atmosphere.gd creates this node and
# gives it the clock (hour); nothing else touches it. `gains` is set by weather.gd (wind, rain).
const BUS := "Ambient"

var data: Resource
var atmo: Node                       # atmosphere.gd: .hour
var gains: Dictionary = {}           # bed gain sources set by weather.gd: {"wind": 1..3, "rain": 0..1}; a bed with "gain": key follows it
var _beds: Dictionary = {}           # key -> AudioStreamPlayer
var _bed_db: Dictionary = {}
var _timers: Dictionary = {}         # one-shot key -> seconds until the next
var _voices: Array = []
var _duck: float = 0.0               # 0..1 how ducked
var _duck_hold: float = 0.0
var _weapon_hooked: bool = false
var _rng := RandomNumberGenerator.new()

func setup(d: Resource, a: Node) -> void:
	data = d; atmo = a; _rng.randomize()
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, BUS)
		AudioServer.set_bus_send(AudioServer.get_bus_index(BUS), "Master")
	for k: String in (data.get("beds") as Dictionary).keys():
		var b := (data.get("beds") as Dictionary)[k] as Dictionary
		var st := load(b["file"] as String) as AudioStream
		if st == null: continue
		if st is AudioStreamOggVorbis: (st as AudioStreamOggVorbis).loop = true
		var p := AudioStreamPlayer.new(); p.stream = st; p.bus = BUS; p.volume_db = -80.0; add_child(p); p.play(_rng.randf() * 5.0)
		_beds[k] = p
	for k: String in (data.get("oneshots") as Dictionary).keys():
		var o := (data.get("oneshots") as Dictionary)[k] as Dictionary
		_timers[k] = _rng.randf_range((o["every"] as Vector2).x * 0.3, (o["every"] as Vector2).y * 0.6)

# 0..1: 1 inside from..to, fading out over `fade` hours either side; wraps midnight.
static func window(h: float, from: float, to: float, fade: float) -> float:
	var inside := (h >= from and h <= to) if from <= to else (h >= from or h <= to)
	if inside: 
		var d := minf(_dist(h, from), _dist(h, to))
		return clampf(0.5 + d / maxf(fade, 0.01) * 0.5, 0.0, 1.0)
	var d2 := minf(_dist(h, from), _dist(h, to))
	return clampf(0.5 - d2 / maxf(fade, 0.01) * 0.5, 0.0, 1.0)
static func _dist(a: float, b: float) -> float:
	var d := absf(a - b); return minf(d, 24.0 - d)

func bed_gain(key: String) -> float:       # linear 0..1 for the clock
	var b := (data.get("beds") as Dictionary)[key] as Dictionary
	if not b.has("from"): return 1.0
	return window(atmo.get("hour") as float, b["from"] as float, b["to"] as float, b["fade"] as float)

var _acc: float = 0.0
func _process(dt: float) -> void:
	_hook_weapon()
	_acc += dt
	if _acc < 0.1: return                    # mixing at 10 Hz is plenty for slow crossfades
	dt = _acc; _acc = 0.0
	_duck_hold = maxf(_duck_hold - dt, 0.0)
	_duck = move_toward(_duck, 1.0 if _duck_hold > 0.0 else 0.0, dt * (4.0 if _duck_hold > 0.0 else 0.5))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(BUS), (data.get("duck_db") as float) * _duck)
	for k: String in _beds.keys():
		var b := (data.get("beds") as Dictionary)[k] as Dictionary
		var g := bed_gain(k)
		if b.has("gain"): g *= gains.get(b["gain"], 1.0 if b["gain"] == "wind" else 0.0) as float
		var target := (b["db"] as float) + linear_to_db(maxf(g, 0.0001))
		var p := _beds[k] as AudioStreamPlayer
		p.volume_db = move_toward(p.volume_db, target, dt * 12.0) if p.volume_db > -79.0 or g > 0.001 else -80.0
		if g <= 0.001 and p.volume_db < -60.0: p.volume_db = -80.0
	_voices = _voices.filter(func(v: Variant) -> bool: return is_instance_valid(v) and (v as AudioStreamPlayer3D).playing)
	for k: String in _timers.keys():
		_timers[k] = (_timers[k] as float) - dt
		if (_timers[k] as float) <= 0.0:
			var o := (data.get("oneshots") as Dictionary)[k] as Dictionary
			_timers[k] = _rng.randf_range((o["every"] as Vector2).x, (o["every"] as Vector2).y)
			play_oneshot(k)

func play_oneshot(key: String) -> bool:
	if _voices.size() >= (data.get("max_oneshots") as int): return false
	var cam := get_viewport().get_camera_3d()
	if cam == null: return false
	var o := (data.get("oneshots") as Dictionary)[key] as Dictionary
	var files := o["files"] as Array
	var st := load(files[_rng.randi() % files.size()] as String) as AudioStream
	if st == null: return false
	var dist := o["dist"] as Vector2
	var a := _rng.randf() * TAU; var r := _rng.randf_range(dist.x, dist.y)
	var p := AudioStreamPlayer3D.new(); p.stream = st; p.bus = BUS
	p.volume_db = o["db"] as float; p.pitch_scale = _rng.randf_range((o["pitch"] as Vector2).x, (o["pitch"] as Vector2).y)
	p.unit_size = 40.0; p.max_distance = dist.y * 1.6; p.attenuation_filter_cutoff_hz = 3500.0
	add_child(p); p.global_position = cam.global_position + Vector3(cos(a) * r, 2.0, sin(a) * r)
	p.finished.connect(p.queue_free); _voices.append(p)
	if o.has("slice") and st.get_length() > (o["slice"] as Vector2).y + 1.0:       # a random few seconds of a long recording (distant firefight)
		var sl := o["slice"] as Vector2; var len := _rng.randf_range(sl.x, sl.y)
		p.play(_rng.randf_range(0.0, st.get_length() - len - 1.0))
		get_tree().create_timer(len - 0.6).timeout.connect(func() -> void:     # fade the cut out, then free
			if not is_instance_valid(p): return
			var tw := p.create_tween(); tw.tween_property(p, "volume_db", -60.0, 0.6); tw.tween_callback(p.queue_free))
	else: p.play()
	return true

func shot() -> void: _duck_hold = data.get("duck_seconds") as float

func _hook_weapon() -> void:
	if _weapon_hooked: return
	var pl: Variant = atmo.get_parent().get("player")
	if pl == null: return
	var w: Variant = pl.get("weapon")
	if w == null: return
	_weapon_hooked = true
	(w as Object).connect("fired", func(_a: Vector3, _b: Vector3, _h: Dictionary) -> void: shot())

func play_global(files: Array, db: float) -> void:   # a non-positional one-shot (thunder)
	var st := load(files[_rng.randi() % files.size()] as String) as AudioStream
	if st == null: return
	var p := AudioStreamPlayer.new(); p.stream = st; p.bus = BUS; p.volume_db = db
	add_child(p); p.finished.connect(p.queue_free); p.play()
