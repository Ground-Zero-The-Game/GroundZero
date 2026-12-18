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
	cmd = c
	match c.type:
		Cmd.MOVE: _walk.plan(main.get("level").get("nav"), global_position, c.pos)
		_: cmd = {}; _walk.stop(); moving = false

func _next_order() -> void:
	cmd = {}; moving = false
	if not queue.is_empty(): _begin(queue.pop_front())

func busy() -> bool: return not cmd.is_empty()

func _physics_process(dt: float) -> void:
	if not dead and not cmd.is_empty() and cmd.type == Cmd.MOVE:
		if _walk.tick(main.get("level").get("nav"), global_position, dt): dest = _walk.dest; moving = true
		else: _next_order()
	super(dt)

func damage(n: float) -> void:
	super(n)
	if dead: selected = false; cmd = {}; queue.clear()
