extends "res://core/actor.gd"
# A lone survivor you can win over (rts/recruit.gd): wary, stands still, has a name, a trust level and a wariness. Placeholder body
# from the squad models. Not a zombie target and does not fight: it only waits for you.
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

func _physics_process(dt: float) -> void:
	apply_gravity(dt)
	velocity.x = 0.0; velocity.z = 0.0
	move_and_slide()
	cooldown = maxf(cooldown - dt, 0.0)

func damage(_n: float) -> void: pass             # prototype: survivors cannot be hurt
