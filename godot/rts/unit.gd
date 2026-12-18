extends "res://squad/squad.gd"
# An RTS squad member: the existing squad body (model, rifle, auto-fire at the nearest visible zombie)
# plus orders (rts/command.gd), street pathing along level.path(), and a selection ring.
# Squad._physics_process does the walking toward `dest` while `moving`; this class feeds it waypoints.
const Cmd := preload("res://rts/command.gd")
const REACH := 0.6                  # a waypoint counts as reached inside this
const RING_COLOUR := Color(0.25, 0.9, 0.35)

var unit_name: String = "Survivor"
var selected: bool = false : set = _set_selected
var cmd: Dictionary = {}            # the order being carried out (empty: none)
var queue: Array[Dictionary] = []   # shift-queued orders behind it
var _path: PackedVector3Array = PackedVector3Array()
var _pi: int = 0
var _ring: MeshInstance3D
var _stuck: float = 0.0
var _retries: int = 0
var _last: Vector3 = Vector3.ZERO

func setup_unit(m: Node, art_key: String, uname: String, w: Resource, max_hp: float) -> void:
	unit_name = uname
	setup(m, art_key, w, max_hp)
	max_health = max_hp
	_ring = MeshInstance3D.new()
	var t := TorusMesh.new(); t.inner_radius = 0.55; t.outer_radius = 0.68; t.rings = 24; t.ring_segments = 4
	_ring.mesh = t; _ring.scale = Vector3(1, 0.15, 1); _ring.position.y = 0.06
	var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.albedo_color = RING_COLOUR
	_ring.material_override = mat; _ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.visible = false; add_child(_ring)

var max_health: float = 80.0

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
	cmd = c; _stuck = 0.0; _retries = 0
	match c.type:
		Cmd.MOVE:
			var nav: Node = main.get("level").get("nav")
			var goal: Vector3 = nav.call("snap", c.pos)
			_path = nav.call("path", global_position, goal); _pi = 1 if _path.size() > 1 else 0
		_:
			cmd = {}; _path = PackedVector3Array(); moving = false

func _replan() -> void:
	var nav: Node = main.get("level").get("nav")
	_stuck = 0.0
	_path = nav.call("path", global_position, nav.call("snap", cmd.pos)); _pi = 1 if _path.size() > 1 else 0

func _next_order() -> void:
	cmd = {}; moving = false
	if not queue.is_empty(): _begin(queue.pop_front())

func busy() -> bool: return not cmd.is_empty()

func _physics_process(dt: float) -> void:
	if not dead and not cmd.is_empty() and cmd.type == Cmd.MOVE:
		while _pi < _path.size() - 1 and Vector2(_path[_pi].x - global_position.x, _path[_pi].z - global_position.z).length() < REACH: _pi += 1
		var wp := _path[mini(_pi, _path.size() - 1)] if _path.size() > 0 else cmd.pos as Vector3
		var last := _pi >= _path.size() - 1
		if last and Vector2(wp.x - global_position.x, wp.z - global_position.z).length() < 0.5: _next_order()
		else:
			dest = wp; moving = true
			_stuck += dt                          # wedged against something for a while: give up the order
			if global_position.distance_to(_last) > 0.3 * 3.8 * dt: _stuck = 0.0      # moving at a third of speed or better
			_last = global_position
			if _stuck > 1.2:                       # wedged: plan again from here (twice), then give the order up
				if _retries < 2: _retries += 1; _replan()
				else: _next_order()
	super(dt)

func damage(n: float) -> void:
	super(n)
	if dead: selected = false; cmd = {}; queue.clear()
