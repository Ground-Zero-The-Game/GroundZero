extends Node
# Zombie voices. One shared node with a pool of 3D voices (zombie_sounds.voice_cap, 16): a zombie asks to say a
# key; it plays only if it is in range of the listener, not on cooldown, and a voice is free, or a nearer one
# steals the farthest busy voice. Far zombies therefore cost nothing however big the horde.
const Table := preload("res://enemies/zombie_sounds.gd")
var table: Table
var _streams := {}                     # key -> Array[AudioStream], loaded once
var _pool: Array[AudioStreamPlayer3D] = []
var _dist: PackedFloat32Array = PackedFloat32Array()   # listener distance of what each voice is playing
var _next := {}                        # (zombie id ^ key hash) -> time the same zombie may repeat the key
var plays: int = 0                     # for the F3 overlay and tests

static func of(host: Node) -> Node:
	var v := host.get_tree().get_first_node_in_group("zvoice")
	if v == null:
		v = (load("res://enemies/zombie_voice.gd") as GDScript).new(); host.add_child(v)
	return v

func _init() -> void:
	add_to_group("zvoice")

func _ready() -> void:
	table = load("res://enemies/zombie_sounds.tres") as Table
	for k: String in table.sounds:
		var list: Array[AudioStream] = []
		for p: String in ((table.sounds[k] as Dictionary)["files"] as Array):
			var s := load(p) as AudioStream
			if s != null: list.append(s)
		_streams[k] = list
	for i in table.voice_cap:
		var p := AudioStreamPlayer3D.new(); p.unit_size = 7.0; p.max_distance = 60.0; add_child(p); _pool.append(p)
	_dist.resize(table.voice_cap)

func active() -> int:
	var n := 0
	for p in _pool: if p.playing: n += 1
	return n

# Say `key` at `pos`. `who` (a zombie, or null) is rate limited by the key's cooldown. Returns true if it plays.
func say(key: String, pos: Vector3, who: Object = null) -> bool:
	if table == null or not _streams.has(key): return false
	var cfg := table.sounds[key] as Dictionary
	var list := _streams[key] as Array
	if list.is_empty(): return false
	var cam := get_viewport().get_camera_3d()
	var d := 0.0 if cam == null else cam.global_position.distance_to(pos)
	if d > (cfg["range"] as float): return false
	var now := Time.get_ticks_msec() * 0.001
	if who != null:
		var id := who.get_instance_id() ^ key.hash()
		if (_next.get(id, 0.0) as float) > now: return false
		_next[id] = now + (cfg["cooldown"] as float) * randf_range(0.8, 1.3)
		if _next.size() > 600: _prune(now)
	var slot := -1; var far_i := -1; var far_d := -1.0
	for i in _pool.size():
		if not _pool[i].playing: slot = i; break
		if _dist[i] > far_d: far_d = _dist[i]; far_i = i
	if slot < 0:                                                          # all voices busy: a nearer sound takes the farthest one's place
		if far_d <= d: return false
		slot = far_i
	var p := _pool[slot]
	p.stream = list[randi() % list.size()] as AudioStream
	var pitch := cfg["pitch"] as Vector2
	p.pitch_scale = randf_range(pitch.x, pitch.y); p.volume_db = (cfg["db"] as float) + randf_range(-1.5, 1.0)
	p.max_distance = (cfg["range"] as float) * 1.3
	p.global_position = pos; _dist[slot] = d; p.play(); plays += 1
	return true

func _prune(now: float) -> void:
	for k in _next.keys(): if (_next[k] as float) < now: _next.erase(k)
