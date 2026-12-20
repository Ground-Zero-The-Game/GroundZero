extends "res://core/actor.gd"
# A lone survivor you can win over (rts/recruit.gd): wary, stands still, has a name, a trust level and a wariness. Placeholder body
# from the squad models. Not a zombie target and does not fight: it only waits for you.
const Ambient := preload("res://animation/ambient.gd")
const ClipTable := preload("res://animation/clip_table.gd")
var survivor_name: String = "Survivor"
var trust: float = 0.0
var wariness: float = 0.8
var gifted: bool = false
var cooldown: float = 0.0
var art_key: String = "chr.squad.1"

func setup_survivor(m: Node, key: String, uname: String, wary: float) -> void:
	main = m; art_key = key; survivor_name = uname; wariness = wary
	make_body(key, 8, 1)
	play("Idle_Standing")

var _g_t: float = 0.0
# A gesture (animation/ambient.gd): "nod", "wave", "refuse", "plead", "beckon", "shrug"... then back to the idle.
func gesture(key: String) -> void:
	var names: Array = []
	for n: Variant in anim.get_animation_list(): names.append(String(n))
	var c: String = Ambient.gesture_clip(names, key)
	if c == "": return
	anim.play(c, 0.2); anim.speed_scale = 1.0; _g_t = anim.get_animation(c).length

var _busy_t: float = randf_range(4.0, 14.0)
# A survivor waiting around busies itself now and then: the farm clips (dig, plant, pick fruit, water, pull weeds, milk) and the kneeling and holding idles.
func _busy(dt: float) -> void:
	_busy_t -= dt
	if _busy_t > 0.0 or _g_t > 0.0: return
	_busy_t = randf_range(10.0, 30.0)
	var names: Array = []
	for n: Variant in anim.get_animation_list(): names.append(String(n))
	var pool: Array = ClipTable.class_clips(names, "work", "farm")
	pool.append_array(ClipTable.class_clips(names, "idle", "farm"))
	pool.append_array(Ambient.pool(names, "relaxed", "unarmed"))
	pool.append_array(Ambient.pool(names, "bored", "unarmed"))
	if pool.is_empty(): return
	var c := pool[randi() % pool.size()] as String
	anim.play(c, 0.25); anim.speed_scale = 1.0; _g_t = minf(anim.get_animation(c).length, 20.0)

func _physics_process(dt: float) -> void:
	if _g_t > 0.0:
		_g_t -= dt
		if _g_t <= 0.0: play("Idle_Standing")
	else: _busy(dt)
	apply_gravity(dt)
	velocity.x = 0.0; velocity.z = 0.0
	move_and_slide()
	cooldown = maxf(cooldown - dt, 0.0)

func damage(_n: float) -> void: pass             # prototype: survivors cannot be hurt
