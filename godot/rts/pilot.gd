extends Node3D
# The player as a squad member in RTS mode: a child of the player, so it sits where the player stands.
# It takes the same orders as rts/unit.gd and walks the same street paths, by giving the player a walk
# direction (player.rts_dir); the player's own movement and animation systems do the walking.
const Cmd := preload("res://rts/command.gd")
const Walker := preload("res://rts/walker.gd")

var main: Node
var player: Node3D
var unit_name: String = "You"
var selected: bool = false : set = _set_selected
var cmd: Dictionary = {}
var queue: Array[Dictionary] = []
var hold_fire: bool = false          # unused: the player shoots only when the player does
var max_health: float = 100.0
var hp: float : get = _get_hp, set = _set_hp
var dead: bool : get = _get_dead
var weapon: Node : get = _get_weapon
var _walk := Walker.new()
var _ring: MeshInstance3D

func setup(m: Node, p: Node3D) -> void:
	main = m; player = p; p.add_child(self)
	max_health = (p.get("stats") as Resource).get("max_hp") as float
	_ring = Cmd.make_ring(); add_child(_ring)

func _get_hp() -> float: return player.get("hp") as float
func _set_hp(v: float) -> void: player.set("hp", v)
func _get_dead() -> bool: return player.get("dead") as bool
func _get_weapon() -> Node: return player.get("weapon") as Node
func _set_selected(v: bool) -> void:
	selected = v
	if _ring != null: _ring.visible = v

func order(c: Dictionary) -> void:
	if dead: return
	if c.get("queued", false) and not cmd.is_empty(): queue.append(c); return
	queue.clear(); _begin(c)

func _begin(c: Dictionary) -> void:
	cmd = c
	match c.type:
		Cmd.MOVE: _walk.plan(main.get("level").get("nav"), player.global_position, c.pos)
		_: cmd = {}; _walk.stop(); player.set("rts_dir", Vector3.ZERO)

func busy() -> bool: return not cmd.is_empty()

# Back to direct control (Tab): orders end and the player stands.
func release() -> void:
	cmd = {}; queue.clear(); _walk.stop(); player.set("rts_dir", Vector3.ZERO)

func _physics_process(dt: float) -> void:
	if dead or not (main.get("rts") as bool) or cmd.is_empty() or cmd.type != Cmd.MOVE:
		if not cmd.is_empty() and not (main.get("rts") as bool): release()
		return
	if _walk.tick(main.get("level").get("nav"), player.global_position, dt):
		var d := _walk.dest - player.global_position; d.y = 0.0
		player.set("rts_dir", d.normalized())
	else:
		cmd = {}; player.set("rts_dir", Vector3.ZERO)
		if not queue.is_empty(): _begin(queue.pop_front())
