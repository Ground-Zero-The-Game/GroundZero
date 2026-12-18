extends "res://squad/squad.gd"
# An RTS squad member: the existing squad body (model, rifle, auto-fire at the nearest visible zombie)
# plus orders (rts/command.gd), street pathing (rts/walker.gd), and a selection ring.
# Squad._physics_process does the walking toward `dest` while `moving`; this class feeds it waypoints.
const Cmd := preload("res://rts/command.gd")
const Walker := preload("res://rts/walker.gd")
const RING_COLOUR := Color(0.25, 0.9, 0.35)

var unit_name: String = "Survivor"
var selected: bool = false : set = _set_selected
var max_health: float = 80.0
var cmd: Dictionary = {}            # the order being carried out (empty: none)
var queue: Array[Dictionary] = []   # shift-queued orders behind it
var _walk := Walker.new()
var _ring: MeshInstance3D
var _atk_t: float = 0.0

func setup_unit(m: Node, art_key: String, uname: String, w: Resource, max_hp: float) -> void:
	unit_name = uname
	setup(m, art_key, w, max_hp)
	max_health = max_hp
	_ring = Cmd.make_ring(); add_child(_ring)

func _set_selected(v: bool) -> void:
	selected = v
	if _ring != null: _ring.visible = v

# Give an order. `queued` adds it behind the current one instead of replacing it.
func order(c: Dictionary) -> void:
	if dead: return
	if c.get("queued", false) and not cmd.is_empty():
		queue.append(c); return
	queue.clear()
	_begin(c)

func _begin(c: Dictionary) -> void:
	cmd = c; forced_tgt = null; _atk_t = 0.0
	match c.type:
		Cmd.MOVE, Cmd.ATTACK_MOVE: _walk.plan(main.get("level").get("nav"), global_position, c.pos)
		Cmd.HOLD: _walk.stop(); moving = false
		Cmd.ATTACK: forced_tgt = c.tgt as Node3D
		_: cmd = {}; _walk.stop(); moving = false

func _next_order() -> void:
	cmd = {}; moving = false; forced_tgt = null
	if not queue.is_empty(): _begin(queue.pop_front())

func busy() -> bool: return not cmd.is_empty()

func _alive(t: Node3D) -> bool: return t != null and is_instance_valid(t) and not (t.get("dead") as bool)

func _physics_process(dt: float) -> void:
	if not dead and not cmd.is_empty():
		var nav: Node = main.get("level").get("nav")
		match cmd.type:
			Cmd.MOVE:
				if _walk.tick(nav, global_position, dt): dest = _walk.dest; moving = true
				else: _next_order()
			Cmd.ATTACK_MOVE:
				if _alive(tgt): moving = false                        # something in sight: stop and shoot it
				elif _walk.tick(nav, global_position, dt): dest = _walk.dest; moving = true
				else: _next_order()
			Cmd.ATTACK:
				var t := cmd.tgt as Node3D
				if not _alive(t): _next_order()
				elif tgt == t and global_position.distance_to(t.global_position) <= Cmd.ATTACK_RANGE: moving = false
				else:                                                # out of range or out of sight: close in (path refreshed every second)
					_atk_t -= dt
					if _atk_t <= 0.0: _atk_t = 1.0; _walk.plan(nav, global_position, t.global_position)
					_walk.tick(nav, global_position, dt); dest = _walk.dest; moving = true
			Cmd.HOLD: moving = false
	super(dt)

func damage(n: float) -> void:
	super(n)
	if dead: selected = false; cmd = {}; queue.clear()
