extends "res://squad/squad.gd"
# An RTS squad member: the existing squad body (model, rifle, auto-fire at the nearest visible zombie)
# plus orders (rts/command.gd), street pathing (rts/walker.gd), and a selection ring.
# Squad._physics_process does the walking toward `dest` while `moving`; this class feeds it waypoints.
const Cmd := preload("res://rts/command.gd")
const Walker := preload("res://rts/walker.gd")
const Actions := preload("res://animation/actions.gd")
const Vault := preload("res://player/vault.gd")
const RING_COLOUR := Color(0.25, 0.9, 0.35)

var unit_name: String = "Survivor"
var selected: bool = false : set = _set_selected
var max_health: float = 80.0
var cmd: Dictionary = {}            # the order being carried out (empty: none)
var queue: Array[Dictionary] = []   # shift-queued orders behind it
var _walk := Walker.new()
var stance: StringName = &"defensive"   # aggressive (chases), defensive (fires at will, holds its post), hold_fire
var crouched: bool = false
var follow: bool = false              # third person: walks after the player when left behind (recruits; rts.tres follow_dist / follow_close)
var post: Vector3 = Vector3.ZERO     # where it stands when idle; defensive and aggressive units walk back to it
var stats: Resource
var _ring: MeshInstance3D
var _ambushing: bool = false
var _returning: bool = false
var _in_cover: bool = false
var _delay: float = 0.0
var _pressing: bool = false          # the final step of a cover move: walk straight onto the cover spot (the mesh keeps ~0.7 m off walls)
var _press_t: float = 0.0
var _tier: int = 0                  # animation level of detail by distance to the camera: 0 full rate, 1 about 20 Hz, 2 about 8 Hz
var _tier_t: float = 0.0
var _anim_acc: float = 0.0
const TIER_DIST := [45.0, 100.0]    # metres from the camera where tier 1 and tier 2 start
const TIER_HZ := [60.0, 20.0, 8.0]
var _vault: Dictionary = {}         # a vault or climb in progress (player/vault.gd): {start, apex, land, dur, clip, speed}
var _vt: float = 0.0
var _blocked: float = 0.0           # seconds walking into something
var _vault_cd: float = 0.0
var _si: int = 0                    # building work: which room, which action, and the action timer
var _ai: int = 0
var _acting: bool = false
var _act_t: float = 0.0
var _atk_t: float = 0.0

func setup_unit(m: Node, art_key: String, uname: String, w: Resource, max_hp: float) -> void:
	unit_name = uname
	setup(m, art_key, w, max_hp)
	max_health = max_hp
	_ring = Cmd.make_ring(); add_child(_ring)
	stats = load("res://rts/rts.tres"); post = global_position; smooth_move = true

func _set_selected(v: bool) -> void:
	selected = v
	if _ring != null:
		_ring.visible = v
		if v and is_inside_tree():                                   # selection feedback: the ring pops in (bigger, then settles)
			var pop := (stats.get("select_pop") as float) if stats != null else 1.45
			_ring.scale = Vector3(pop, 1.0, pop)
			create_tween().tween_property(_ring, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# Give an order. `queued` adds it behind the current one instead of replacing it.
func order(c: Dictionary) -> void:
	if dead: return
	if c.get("queued", false) and not cmd.is_empty():
		queue.append(c); return
	queue.clear()
	_begin(c)

func _stance_fires(st: StringName) -> bool:
	return ((load("res://rts/rts.tres").get("stances") as Dictionary).get(st, {}) as Dictionary).get("fire", true) as bool

func set_stance(st: StringName) -> void:
	stance = st
	var row := (stats.get("stances") as Dictionary).get(st, {}) as Dictionary           # speed, noise and visibility come from rts.tres
	speed_mult = row.get("speed", 1.0) as float; noise_mult = row.get("noise", 1.0) as float; visibility_mult = row.get("visibility", 1.0) as float
	move_clip = "Rifle_Crouch_Walk" if st == &"stealth" else "Run_F"
	if st == &"stealth": set_crouch(true)
	elif crouched and not _in_cover: set_crouch(false)
	if not _ambushing: hold_fire = not _stance_fires(st)

func set_crouch(on: bool) -> void:
	crouched = on; idle_clip = "Idle_Crouching" if on else "Idle_Standing"

func end_ambush() -> void:
	_ambushing = false; hold_fire = not _stance_fires(stance)
	cmd = Cmd.hold()

func _begin(c: Dictionary) -> void:
	cmd = c; forced_tgt = null; _atk_t = 0.0; _pressing = false; _delay = c.get("delay", 0.0) as float
	if _ambushing and c.type != Cmd.AMBUSH: end_ambush(); cmd = c
	match c.type:
		Cmd.MOVE, Cmd.ATTACK_MOVE:
			if _in_cover: _in_cover = false; set_crouch(false)         # a new move leaves cover
			_walk.plan(main.get("level").get("nav"), global_position, c.pos)
		Cmd.HOLD: _walk.stop(); moving = false; post = global_position
		Cmd.PATROL: cmd.i = 1; _walk.plan(main.get("level").get("nav"), global_position, (c.pts as Array)[1])
		Cmd.AMBUSH: _walk.stop(); moving = false; post = global_position; _ambushing = true; hold_fire = true
		Cmd.ATTACK: forced_tgt = c.tgt as Node3D
		Cmd.WORK: _walk.stop(); moving = false; _act_t = Actions.play(self, c.action as String); action_lock = _act_t > 0.0; _act_t = maxf(_act_t, 0.4)
		Cmd.SEQUENCE: _si = 0; _acting = false; _begin_leg()
		Cmd.TAKEDOWN: _walk.plan(main.get("level").get("nav"), global_position, (c.tgt as Node3D).global_position); hold_fire = true
		_: cmd = {}; _walk.stop(); moving = false

func _begin_leg() -> void:
	var pts := cmd.pts as Array
	if _si >= pts.size(): _finish_sequence(); return
	_walk.plan(main.get("level").get("nav"), global_position, pts[_si])

func _finish_sequence() -> void:
	main.get("rts_ctl").call("sequence_done", self, cmd)
	action_lock = false; set_crouch(stance == &"stealth"); _next_order()

# Distant squad members animate at a lower rate (same idea as the zombie horde tiers): skeleton and clip are stepped by hand.
func _process(dt: float) -> void:
	_tier_t -= dt
	if _tier_t <= 0.0:
		_tier_t = 0.5
		var cam := get_viewport().get_camera_3d()
		var d := cam.global_position.distance_to(global_position) if cam != null else 0.0
		var t := 0 if d < (TIER_DIST[0] as float) else (1 if d < (TIER_DIST[1] as float) else 2)
		if t != _tier:
			_tier = t
			var manual := t > 0
			anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL if manual else AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
			skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL if manual else Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_IDLE
			_anim_acc = 0.0
	if _tier == 0: return
	_anim_acc += dt
	if _anim_acc >= 1.0 / (TIER_HZ[_tier] as float):
		anim.advance(_anim_acc); skeleton.advance(_anim_acc); _anim_acc = 0.0

# Starts a work action: plays its clip (animation/actions.gd) and returns how long it lasts.
func _start_action(a: String) -> float:
	var loots: Array[String] = ["loot_low", "loot_mid", "loot_high"]
	var key: String = "open_door" if a == "clear" else ("hammer" if a == "hammer" else loots[(_si + _ai) % 3])
	var secs := Actions.play(self, key)
	action_lock = secs > 0.0
	set_crouch(key == "loot_low")
	return secs if secs > 0.0 else 1.0

func _next_order() -> void:
	action_lock = false
	if not cmd.is_empty() and cmd.type == Cmd.MOVE:                # arrived: take cover (crouch) and turn to face
		if cmd.get("cover", false): _in_cover = true; set_crouch(true)
		var f: Vector3 = cmd.get("face", Vector3.ZERO)
		if f.length() > 0.01: face(f, 1.0, 1000.0)
	cmd = {}; moving = false; forced_tgt = null; post = global_position
	if not queue.is_empty(): _begin(queue.pop_front())

func route() -> Variant:
	return _walk.route(global_position) if not cmd.is_empty() and cmd.type == Cmd.MOVE else null

func busy() -> bool: return not cmd.is_empty()

func _alive(t: Variant) -> bool: return t != null and is_instance_valid(t) and not (t.get("dead") as bool)       # a Variant: a freed target must not throw on the way in

# Hop or climb a barrier that is in the way (a barricade, a low wall, a car) when the walk is blocked, or the route around is
# much longer than going over. The probe and the arc come from player/vault.gd; this only decides when to use them.
# The nav mesh carries vault/climb links (world/nav_links.gd). When a unit stands at one end of a link and its next waypoint is the
# other end, hop across with the same arc the player uses (player/vault.gd) instead of walking into the barrier and waiting to be blocked.
func _link_hop() -> Dictionary:
	var nav: Node = main.get("level").get("nav")
	if nav == null or not nav.has_method("link_at"): return {}
	var lk: Dictionary = nav.call("link_at", global_position, 1.0)
	if lk.is_empty(): return {}
	var to: Vector3 = lk.to
	if Vector2(dest.x - to.x, dest.z - to.z).length() > 2.5: return {}      # not heading across this link
	var cd: Dictionary = (Vault.CLASSES as Dictionary).get(lk.cls, Vault.CLASSES.vault)
	var from := global_position
	var apex := Vector3((from.x + to.x) * 0.5, maxf(from.y, to.y) + (cd.max_h as float) * 0.8 + (cd.arc as float), (from.z + to.z) * 0.5)
	return {"cls": lk.cls, "start": from, "apex": apex, "land": to, "dur": cd.dur, "clip": cd.clip, "speed": cd.speed}

func _try_vault(dt: float) -> void:
	_vault_cd -= dt
	if not moving or _vault_cd > 0.0 or not _vault.is_empty(): return
	var lk := _link_hop()                                           # the route crosses one of World's vault/climb links: hop at once
	if not lk.is_empty():
		_vault = lk; _vt = 0.0; _blocked = 0.0
		anim.play(lk.clip as String, 0.1); anim.speed_scale = lk.speed as float; action_lock = true
		return
	if velocity.length() < 1.2: _blocked += dt
	else: _blocked = 0.0
	var d := dest - global_position; d.y = 0.0
	if d.length() < 0.8: return
	var detour := false
	if cmd.has("pos") and _walk.path.size() > 1:
		var rest := 0.0
		for i in range(maxi(_walk.pi, 1), _walk.path.size()): rest += _walk.path[i].distance_to(_walk.path[i - 1])
		var straight := Vector2(global_position.x - (cmd.pos as Vector3).x, global_position.z - (cmd.pos as Vector3).z).length()
		detour = straight < 15.0 and rest > straight * 2.0 + 6.0
	if _blocked < 0.35 and not detour: return
	var dir := (((cmd.pos as Vector3) - global_position) if detour and cmd.has("pos") else d)
	dir.y = 0.0
	var o := Vault.probe(self, dir.normalized())
	if o.is_empty(): o = _ledge_hop(dir.normalized())            # a kerb or step the mesh allows (0.5 m) but a walking step (0.4 m) cannot
	if o.is_empty(): _vault_cd = 0.4; return
	_vault = o; _vt = 0.0; _blocked = 0.0
	anim.play(o.clip as String, 0.1); anim.speed_scale = o.speed as float; action_lock = true

# The nav mesh lets agents climb 0.5 m but a unit only steps up 0.4 m (core/actor.gd), and player/vault.gd starts at 0.45: a ledge
# between those wedged units for good. Hop over it: a short arc onto the top, same mechanism as a vault.
func _ledge_hop(dir: Vector3) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var feet := global_position
	var ex := [get_rid()]
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(feet + Vector3(0, 0.2, 0), feet + Vector3(0, 0.2, 0) + dir * 0.9, 1, ex))
	if hit.is_empty() or absf((hit.normal as Vector3).y) > 0.5: return {}
	var c: Vector3 = hit.position
	var q := c + dir * 0.3
	var top := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(q.x, feet.y + 1.0, q.z), Vector3(q.x, feet.y - 0.1, q.z), 1, ex))
	if top.is_empty(): return {}
	var h: float = (top.position as Vector3).y - feet.y
	if h < 0.15 or h > 0.7: return {}
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create((top.position as Vector3) + Vector3(0, 0.1, 0), (top.position as Vector3) + Vector3(0, 1.7, 0), 1, ex)).is_empty(): return {}      # no headroom
	var land: Vector3 = top.position
	land += dir * 0.2
	var apex := Vector3((feet.x + land.x) * 0.5, land.y + 0.25, (feet.z + land.z) * 0.5)
	return {"cls": "hop", "start": feet, "apex": apex, "land": land, "dur": 0.4, "clip": move_clip, "speed": 1.0}

func _physics_process(dt: float) -> void:
	if not _vault.is_empty():                                       # mid-vault: the arc moves the body, nothing else
		_vt += dt
		global_position = Vault.point(_vault, _vt)
		velocity = Vector3.ZERO
		if _vt >= (_vault.dur as float): _vault = {}; action_lock = false; _vault_cd = 0.6
		return
	if not dead and not cmd.is_empty():
		var nav: Node = main.get("level").get("nav")
		match cmd.type:
			Cmd.MOVE:
				if _delay > 0.0: _delay -= dt; moving = false                 # stealth squads leave one at a time
				elif _pressing:                                                 # last step into cover: straight to the exact spot, ignoring the mesh margin
					_press_t -= dt
					dest = cmd.pos as Vector3; moving = true
					if Vector2(global_position.x - dest.x, global_position.z - dest.z).length() < 0.25 or _press_t <= 0.0: _pressing = false; _next_order()
				elif _walk.tick(nav, global_position, dt): dest = _walk.dest; moving = true
				elif cmd.get("cover", false) and not _pressing and Vector2(global_position.x - (cmd.pos as Vector3).x, global_position.z - (cmd.pos as Vector3).z).length() > 0.3 and Vector2(global_position.x - (cmd.pos as Vector3).x, global_position.z - (cmd.pos as Vector3).z).length() < 3.2:
					_pressing = true; _press_t = 1.6
				else: _next_order()
			Cmd.ATTACK_MOVE:
				if _alive(tgt): moving = false                        # something in sight: stop and shoot it
				elif _walk.tick(nav, global_position, dt): dest = _walk.dest; moving = true
				else: _next_order()
			Cmd.ATTACK:
				var t := cmd.tgt as Node3D
				if not _alive(t): _next_order()
				elif tgt == t and global_position.distance_to(t.global_position) <= (stats.get("attack_range") as float): moving = false
				else:                                                # out of range or out of sight: close in (path refreshed every second)
					_atk_t -= dt
					if _atk_t <= 0.0: _atk_t = 1.0; _walk.plan(nav, global_position, t.global_position)
					_walk.tick(nav, global_position, dt); dest = _walk.dest; moving = true
			Cmd.PATROL:
				if _alive(tgt): moving = false
				elif _walk.tick(nav, global_position, dt): dest = _walk.dest; moving = true
				else:
					var pts := cmd.pts as Array
					cmd.i = ((cmd.i as int) + 1) % pts.size()
					_walk.plan(nav, global_position, pts[cmd.i])
			Cmd.AMBUSH:
				moving = false
				if _alive(tgt) and global_position.distance_to(tgt.global_position) <= (cmd.range as float): main.get("rts_ctl").call("ambush_fire", cmd.group)
			Cmd.WORK:
				moving = false; _act_t -= dt
				if _act_t <= 0.0: action_lock = false; _next_order()
			Cmd.SEQUENCE:
				var acts := cmd.actions as Array
				if _acting:
					moving = false; _act_t -= dt
					if _act_t <= 0.0:
						main.get("rts_ctl").call("action_done", self, acts[_ai], (cmd.pts as Array)[_si], cmd.building)
						_ai += 1
						if _ai >= acts.size(): _acting = false; action_lock = false; _si += 1; set_crouch(stance == &"stealth"); _begin_leg()
						else: _act_t = _start_action(acts[_ai] as String)
				elif _alive(tgt): moving = false                              # a zombie in sight: deal with it first
				elif _walk.tick(nav, global_position, dt): dest = _walk.dest; moving = true
				else: _acting = true; _ai = 0; _act_t = _start_action(acts[0] as String); moving = false
			Cmd.TAKEDOWN:
				var t := cmd.tgt as Node3D
				if not _alive(t): _next_order()
				elif global_position.distance_to(t.global_position) <= 1.5 or (_walk.done and global_position.distance_to(t.global_position) <= 3.5):      # or it walked as close as the mesh allows (the target stands by a car or wall)
					var behind := (global_position - t.global_position).dot(-t.global_basis.z) < 0.0      # the zombie's forward is -Z
					t.call("hit", 9999.0 if behind else 60.0, true)                                    # quiet: no gunshot, so no gunshot noise
					_next_order()
				else:
					_atk_t -= dt
					if _atk_t <= 0.0 or _walk.done: _atk_t = 0.8; _walk.plan(nav, global_position, t.global_position)      # re-plan at once if the last route ended short
					_walk.tick(nav, global_position, dt); dest = _walk.dest; moving = true
			Cmd.HOLD: moving = false
	elif not dead and not (cmd.size() > 0): _idle(dt)
	_separate()
	if not dead: _try_vault(dt)
	super(dt)

# No order: an aggressive unit goes after what it sees; a unit drifted off its post walks back to it.
func _idle(dt: float) -> void:
	var nav: Node = main.get("level").get("nav")
	var tg := tgt if _alive(tgt) and not hold_fire else null
	if stance == &"aggressive" and tg != null and global_position.distance_to(tg.global_position) <= (stats.get("chase_range") as float):
		_returning = false
		if global_position.distance_to(tg.global_position) <= 14.0: moving = false; return
		_atk_t -= dt
		if _atk_t <= 0.0: _atk_t = 1.0; _walk.plan(nav, global_position, tg.global_position)
		if _walk.tick(nav, global_position, dt): dest = _walk.dest; moving = true
		else: moving = false
		return
	if tg != null: moving = false; return                 # shooting from its post
	if follow and not (main.get("rts") as bool):         # left behind in third person: the post moves up next to the player
		var pl := main.get("player") as Node3D
		if pl != null and not (pl.get("dead") as bool):
			var off := global_position - pl.global_position; off.y = 0.0
			if off.length() > (stats.get("follow_dist") as float):
				var side := off.normalized() if off.length() > 0.1 else Vector3.BACK
				var np := pl.global_position + side * (stats.get("follow_close") as float)
				if np.distance_to(post) > 2.0: _returning = false                 # the old walk led to the old post: plan a new one
				post = np
	if Vector2(post.x - global_position.x, post.z - global_position.z).length() <= (stats.get("post_slack") as float) * (0.3 if _returning else 1.0):
		_returning = false; moving = false; return
	if not _returning: _returning = true; _walk.plan(nav, global_position, post)
	if _walk.tick(nav, global_position, dt): dest = _walk.dest; moving = true
	else: _returning = false; moving = false

# Separation: step away from squad mates (and the player) that stand too close. Cheap: at most 4 neighbours.
func _separate() -> void:
	var r: float = stats.get("avoid_radius") as float
	var push := Vector3.ZERO
	for o in main.get("rts_ctl").get("units"):
		if o == self or not is_instance_valid(o) or (o.get("dead") as bool): continue
		var d: Vector3 = global_position - (o as Node3D).global_position; d.y = 0.0
		var l: float = d.length()
		if l < r:
			push += (d / l if l > 0.05 else Vector3(randf() - 0.5, 0, randf() - 0.5).normalized()) * (1.0 - l / r)
	avoid = push * (stats.get("avoid_speed") as float) if not dead else Vector3.ZERO
	if avoid.length() > 2.5: avoid = avoid.normalized() * 2.5

func damage(n: float, dir: Vector3 = Vector3.ZERO, zone: String = "torso", cause: String = "") -> void:
	super(n, dir, zone, cause)
	if dead: selected = false; cmd = {}; queue.clear()
