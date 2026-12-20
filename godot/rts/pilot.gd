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
var stance: StringName = &"defensive"
var crouched: bool = false          # kept for the squad bar; the player's own crouch is a key
var _ambushing: bool = false
var _ring: MeshInstance3D
var _forced: Node3D
var _tgt: Node3D
var _atk_t: float = 0.0
var _think: float = 0.0
var _cd: float = 0.0

func setup(m: Node, p: Node3D) -> void:
	main = m; player = p; p.add_child(self)
	max_health = (p.get("stats") as Resource).get("max_hp") as float
	_ring = Cmd.make_ring(); add_child(_ring)

func _get_hp() -> float: return player.get("hp") as float
func _set_hp(v: float) -> void: player.set("hp", v)
func _get_dead() -> bool: return player.get("dead") as bool
func _get_weapon() -> Node: return player.get("weapon") as Node
var _show_ring: bool = false      # the selection ring belongs to the RTS view only: on the player's own feet in first / third person it is just a big green hoop
func show_ring(on: bool) -> void:
	_show_ring = on
	if _ring != null: _ring.visible = selected and on
func _set_selected(v: bool) -> void:
	selected = v
	if _ring != null: _ring.visible = v and _show_ring

func order(c: Dictionary) -> void:
	if dead: return
	if c.get("queued", false) and not cmd.is_empty(): queue.append(c); return
	queue.clear(); _begin(c)

func _stance_fires(st: StringName) -> bool:
	return ((load("res://rts/rts.tres").get("stances") as Dictionary).get(st, {}) as Dictionary).get("fire", true) as bool

func set_stance(st: StringName) -> void:
	stance = st          # the player's own speed and noise follow the player's keys; only firing follows the stance here
	if not _ambushing: hold_fire = not _stance_fires(st)

func set_crouch(on: bool) -> void: crouched = on

func end_ambush() -> void:
	_ambushing = false; hold_fire = not _stance_fires(stance); cmd = Cmd.hold()

func _begin(c: Dictionary) -> void:
	cmd = c; _forced = null; _atk_t = 0.0
	if _ambushing and c.type != Cmd.AMBUSH: end_ambush(); cmd = c
	match c.type:
		Cmd.MOVE, Cmd.ATTACK_MOVE: _walk.plan(main.get("level").get("nav"), player.global_position, c.pos)
		Cmd.HOLD: _walk.stop(); player.set("rts_dir", Vector3.ZERO)
		Cmd.PATROL: cmd.i = 1; _walk.plan(main.get("level").get("nav"), player.global_position, (c.pts as Array)[1])
		Cmd.AMBUSH: _walk.stop(); player.set("rts_dir", Vector3.ZERO); _ambushing = true; hold_fire = true
		Cmd.ATTACK: _forced = c.tgt as Node3D
		Cmd.TAKEDOWN, Cmd.SEQUENCE: cmd = {}                       # the player does not do RTS takedowns (no melee kit yet)
		_: cmd = {}; _walk.stop(); player.set("rts_dir", Vector3.ZERO)

func route() -> Variant:
	return _walk.route(player.global_position) if not cmd.is_empty() and cmd.type == Cmd.MOVE else null

func busy() -> bool: return not cmd.is_empty()

# Back to direct control (Tab): orders end and the player stands.
func release() -> void:
	cmd = {}; queue.clear(); _walk.stop(); _forced = null; player.set("rts_dir", Vector3.ZERO)

func _alive(t: Variant) -> bool: return t != null and is_instance_valid(t) and not (t.get("dead") as bool)       # a Variant: a freed target must not throw on the way in

func _next() -> void:
	if not cmd.is_empty() and cmd.type == Cmd.MOVE:
		if cmd.get("cover", false): crouched = true
		var f: Vector3 = cmd.get("face", Vector3.ZERO)
		if f.length() > 0.01: player.set("yaw", atan2(-f.x, -f.z))
	cmd = {}; _forced = null; player.set("rts_dir", Vector3.ZERO)
	if not queue.is_empty(): _begin(queue.pop_front())

func _walk_on(dt: float) -> bool:
	if _walk.tick(main.get("level").get("nav"), player.global_position, dt):
		var d := _walk.dest - player.global_position; d.y = 0.0
		player.set("rts_dir", d.normalized()); return true
	return false

func _physics_process(dt: float) -> void:
	var in_rts := main.get("rts") as bool
	if not in_rts:
		if not cmd.is_empty(): release()
		return
	if dead: return
	_think -= dt; _cd -= dt
	if _think <= 0.0:                                     # the same targeting as a squad member: nearest in range, in sight
		_think = 0.25
		_tgt = _forced if _alive(_forced) else main.call("nearest_zombie", player.global_position, 45.0) as Node3D
		if _tgt != null:
			var q := PhysicsRayQueryParameters3D.create(player.global_position + Vector3(0, 1.4, 0), _tgt.global_position + Vector3(0, 1.2, 0), 1)
			if not player.get_world_3d().direct_space_state.intersect_ray(q).is_empty(): _tgt = null
	var walking := false
	if not cmd.is_empty():
		match cmd.type:
			Cmd.MOVE:
				walking = _walk_on(dt)
				if not walking: _next()
			Cmd.ATTACK_MOVE:
				if not _alive(_tgt):
					walking = _walk_on(dt)
					if not walking: _next()
			Cmd.ATTACK:
				var t := cmd.tgt as Node3D
				if not _alive(t): _next()
				elif _tgt == t and player.global_position.distance_to(t.global_position) <= (load("res://rts/rts.tres").get("attack_range") as float): pass
				else:
					_atk_t -= dt
					if _atk_t <= 0.0: _atk_t = 1.0; _walk.plan(main.get("level").get("nav"), player.global_position, t.global_position)
					walking = _walk_on(dt)
			Cmd.PATROL:
				if not _alive(_tgt):
					walking = _walk_on(dt)
					if not walking:
						var pts := cmd.pts as Array
						cmd.i = ((cmd.i as int) + 1) % pts.size()
						_walk.plan(main.get("level").get("nav"), player.global_position, pts[cmd.i])
			Cmd.AMBUSH:
				if _alive(_tgt) and player.global_position.distance_to(_tgt.global_position) <= (cmd.range as float): main.get("rts_ctl").call("ambush_fire", cmd.group)
			Cmd.HOLD: pass
	if not walking: player.set("rts_dir", Vector3.ZERO)
	if not hold_fire and _alive(_tgt):                    # auto-fire; the player turns to face a target while standing
		var w := player.get("weapon") as Node
		var aim: Vector3 = (_tgt.global_position + Vector3(0, 0.4 if _tgt.get("crawling") else 1.2, 0) - (w.get("muzzle") as Node3D).global_position)
		if not walking and aim.length() > 0.5:
			player.set("yaw", lerp_angle(player.get("yaw") as float, atan2(-aim.x, -aim.z), clampf(dt * 14.0, 0.0, 1.0)))
		if _cd <= 0.0:
			_cd = 0.12
			aim = aim.normalized() + Vector3(randf_range(-0.02, 0.02), randf_range(-0.02, 0.02), randf_range(-0.02, 0.02))
			w.set("floor_y", player.global_position.y)
			var ex: Array[RID] = [player.get_rid()]
			w.call("try_fire", (w.get("muzzle") as Node3D).global_position, aim.normalized(), ex, 3)
