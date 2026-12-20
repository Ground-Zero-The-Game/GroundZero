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
var home: Vector3 = Vector3.ZERO            # where they were placed: they wander within wander_radius of it (recruit_rules.tres)
var rules: Resource = null
var _wander_to: Vector3 = Vector3.INF
var _wait: float = 0.0

func setup_survivor(m: Node, key: String, uname: String, wary: float) -> void:
	main = m; art_key = key; survivor_name = uname; wariness = wary; home = global_position
	_wait = randf_range(1.0, 4.0)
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
	if _g_t <= 0.0: _wander(dt)
	move_and_slide()
	cooldown = maxf(cooldown - dt, 0.0)

# Lonely survivors do not stand like statues: now and then they stroll to a spot near where they were found, and stop when you come close.
func _wander(dt: float) -> void:
	var player := main.get("player") as Node3D if main != null else null
	var radius: float = rules.get("wander_radius") as float if rules != null else 8.0
	if player != null and global_position.distance_to(player.global_position) < (rules.get("talk_range") as float if rules != null else 3.0) + 2.0:
		_wander_to = Vector3.INF; play("Idle_Standing"); return                      # someone is here to talk: stand and listen
	if _wander_to == Vector3.INF:
		_wait -= dt
		if _wait > 0.0 or radius <= 0.1: return
		var a := randf() * TAU
		var want := home + Vector3(cos(a), 0.0, sin(a)) * randf_range(2.0, radius)
		var nav: Node = main.get("level").get("nav")
		_wander_to = nav.call("snap", want) if nav != null and nav.get("ready_to_use") else want
		return
	var d := _wander_to - global_position; d.y = 0.0
	if d.length() < 0.5:
		_wander_to = Vector3.INF; _wait = randf_range(5.0, 12.0); play("Idle_Standing"); return
	var v := d.normalized() * 1.3
	velocity.x = v.x; velocity.z = v.z; face(v, dt)
	var clip := "Walk_With_Rifle" if anim.has_animation("Walk_With_Rifle") else ("Walk" if anim.has_animation("Walk") else "Idle_Standing")
	play(clip, 1.0)

func damage(_n: float) -> void: pass             # prototype: survivors cannot be hurt
