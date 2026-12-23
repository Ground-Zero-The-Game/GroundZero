extends "res://core/actor.gd"
# The player: input, movement, third/first person camera, aiming and the held weapon.
const Weapon := preload("res://weapons/weapon.gd")
const Ambient := preload("res://animation/ambient.gd")
const CharacterStats := preload("res://core/character_stats.gd")
const WeaponStats := preload("res://weapons/weapon_stats.gd")
const ClipTable := preload("res://animation/clip_table.gd")
const Vault := preload("res://player/vault.gd")
const AnimTune := preload("res://animation/tuning.gd")
const Reactions := preload("res://animation/reactions.gd")
const INJURED_ROLES := ["idle", "walk", "run", "jump", "turn", "strafe_back"]      # roles whose limping version (class "injured") plays when badly hurt
const THUMB_CURL := 0.6
const FP_HAND_SCALE := 0.65      # first-person hands, so the fist near the camera is not huge
const EYE := 1.62
const EYE_CROUCH := 1.12
const CAM_TPS := Vector3(0.55, 0.12, 2.7)
const CAM_TPS_AIM := Vector3(0.5, 0.08, 1.45)
const CAM_MAX_H := 3.0      # the third-person camera never rises higher than this above the player's feet: looking down used to swing it up into the tree canopies
const CAM_FP := Vector3(0.0, 0.0, -0.06)     # the pivot follows the neck in first person (the head itself is hidden)
const HEAD_UP := 0.2
const SHOT_MASK := 3          # world + zombies

var stats: CharacterStats
var yaw: float = 0.0
var pitch: float = 0.0
var fp: bool = false
var _aim_latch: bool = false      # toggle-aim state (Settings > Gameplay)
var aiming: bool = false
var aim_override: bool = false      # tests only: act as if the right mouse button were held
var crouch: bool = false
var prone: bool = false          # lying on the belly (key Y toggles): slow crawl, low camera, procedural pose (ArmIK.prone)
var _prone_t: float = 0.0
var pivot: Node3D                  # camera pivot (eye)
var mount: Node3D                  # weapon mount: rides on the upper body so the gun moves with it
var sprinting: bool = false
var v_moving: bool = false             # moving forward on foot (the Mixamo walk/run clips play)
var _hot: float = 0.0                # seconds the gun stays raised (hip pose) after a shot or aim
var cam: Camera3D
var weapon: Weapon
var _regen: float = 0.0
var _air: float = 0.0
var _cam_local: Vector3 = CAM_TPS
var _head: Vector3 = Vector3.ZERO      # head position after animation + IK, in the body's space
var _head_bone: int = -1
var _chest_bone: int = -1
var _chest_rest: Basis = Basis()       # chest bone rest basis, skeleton space
var _os_t: float = 0.0              # seconds left of a one-shot clip (start-run, hit, holster...)
var _os_clip: String = ""
var _idle_t: float = 0.0            # how long we have stood still
var _idle_clip_t: float = 0.0
var _was_still: bool = true
var _sw_phase: int = 0              # weapon switch: 0 none, 1 holstered, 2 drawn
var _keep_out: float = 0.15         # blend-out time of the last keep-hands clip
var _yaw_prev: float = 0.0
var _aim_q: PhysicsRayQueryParameters3D
var _idle_loops := {}
var _vault: Dictionary = {}        # a vault/climb in progress (player/vault.gd)
var _vault_t: float = 0.0
var _vault_mask: int = 1
var _sway: Vector3 = Vector3.ZERO      # animation's chest bob/twist, applied to the gun mount
var _fp_phase: float = 0.0

func setup(m: Node, s: CharacterStats, w: WeaponStats) -> void:
	main = m; stats = s; hp = s.max_hp
	AnimTune.apply(); AnimTune.watch(m)      # animation numbers from animation/tuning/tuning.json, reloaded on F4
	make_body("chr.player", 4, 1)
	pivot = Node3D.new(); pivot.position.y = EYE; add_child(pivot)
	cam = Camera3D.new(); cam.fov = 70.0; cam.near = 0.06; cam.far = 1500.0; pivot.add_child(cam); cam.current = true
	mount = Node3D.new(); mount.position.y = EYE; add_child(mount)
	weapon = Weapon.new(); mount.add_child(weapon); weapon.setup(w)
	weapon.fired.connect(_on_fired)
	weapon.melee_hit.connect(_on_melee_hit)
	weapon.back_skeleton = skeleton; weapon.inventory = main.get("player_inv")      # the melee weapon in the inventory hangs on the back
	if weapon.inventory != null: (weapon.inventory as RefCounted).connect("changed", weapon.refresh_holster); (weapon.inventory as RefCounted).connect("worn", _on_worn)
	weapon.refresh_holster()
	weapon.box_taker = _take_ammo_box; weapon.box_counter = func(id: String) -> int: return (main.get("player_inv") as RefCounted).call("count", id) as int      # the player's ammo is limited (weapons/ammo.tres)
	weapon.fired.connect(func(_a: Vector3, _b: Vector3, _h: Dictionary) -> void: _hot = 2.5)
	arms.right_target = weapon.grip; arms.left_target = weapon.support; arms.spine_yaw = -0.5
	_head_bone = skeleton.find_bone("Neck"); _head = Vector3(0, EYE - HEAD_UP, 0)
	_chest_bone = skeleton.find_bone("Spine_03"); _chest_rest = skeleton.get_bone_global_rest(_chest_bone).basis.orthonormalized()
	skeleton.skeleton_updated.connect(_on_skeleton_updated)
	play("Idle_Standing")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _on_skeleton_updated() -> void:
	# kept in the body's own space, so fast movement cannot leave the eye behind the head
	_head = global_transform.affine_inverse() * (skeleton.global_transform * skeleton.get_bone_global_pose(_head_bone).origin)
	# How far the animation has swayed the chest from its rest pose, in the body's space. Read from the pose the
	# animation made, before the aim IK leans the spine, so only the clip's own bob, twist and breathing remain.
	var chest: Basis = arms.anim_chest * _chest_rest.inverse()
	var e: Vector3 = chest.get_euler(EULER_ORDER_YXZ)
	# The skeleton faces +Z but the body faces -Z (the model is turned half a circle), so pitch and roll change sign.
	_sway = Vector3(clampf(-e.x * 0.9, -0.45, 0.45), 0.0, clampf(-e.z * 1.2, -0.35, 0.35))

var rts_dir: Vector3 = Vector3.ZERO      # RTS hook (rts/pilot.gd): a world-space walk direction while the RTS view runs the player; zero = stand

func controllable() -> bool:
	return not dead and not (main.get("rts") as bool)

func _unhandled_input(e: InputEvent) -> void:
	if not controllable(): return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm := e as InputEventMouseMotion
		var sens := (0.0016 if aiming else 0.0025) * ((main.get("pause_menu") as Node).get("mouse_sens") as float)
		var pm := main.get("pause_menu") as Node
		var d := weapon.recoil.absorb(Vector2(-mm.relative.y * (-1.0 if (pm.get("invert_y") as bool) else 1.0), -mm.relative.x) * sens)   # pulling against recoil cancels it first
		yaw += d.y; pitch = clampf(pitch + d.x, -1.2, 1.2)
	elif e.is_action_pressed("aim", false, true) and e is InputEventMouseButton:
		if (main.get("pause_menu") as Node).get("aim_toggle") as bool: _aim_latch = not _aim_latch
	elif e is InputEventKey and (e as InputEventKey).pressed and not (e as InputEventKey).echo:     # keys are InputMap actions (ui/keys.gd)
		if e.is_action_pressed("view"): fp = not fp
		elif e.is_action_pressed("reload"): weapon.reload()
		elif e.is_action_pressed("suppressor"): weapon.set_suppressed(not weapon.suppressed)
		elif e.is_action_pressed("kick"): kick()
		elif e.is_action_pressed("taunt"): taunt()
		elif e.is_action_pressed("emote"): emote()
		else:
			for i in 10:
				if e.is_action_pressed("weapon_%d" % (i + 1)): weapon.press_key(i)   # 1 rifle, 2 the melee weapon on the back, 3.. the other guns (weapons/weapon.gd)
	elif e is InputEventMouseButton and (e as InputEventMouseButton).pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

## Body collision hook (docs/design-body-collision.md). The sim/ grid reads body_pos()/body_radius, then calls push_out() with a metres-per-second push (never a rigid body).
const BODY_RADIUS := 0.35
var body_radius := BODY_RADIUS
var body_push := Vector3.ZERO
func body_pos() -> Vector3: return global_position
func push_out(v: Vector3) -> void: body_push += Vector3(v.x, 0.0, v.z).limit_length(4.0)   # capped so a crowd can never fling or trap the player

func _physics_process(dt: float) -> void:
	if dead:
		apply_gravity(dt); velocity.x = 0.0; velocity.z = 0.0; move_and_slide()
		if Input.is_action_pressed("reload"): get_tree().reload_current_scene()
		return
	var ctl := controllable()
	rotation.y = yaw; pivot.rotation.x = pitch
	if not _vault.is_empty():      # vaulting: carried along the arc, no collision until we land
		_vault_t += dt
		var vo := _vault
		global_position = Vault.point(vo, _vault_t); velocity = Vector3.ZERO
		play(vo.clip as String, vo.speed as float, 0.1)
		if _vault_t >= (vo.dur as float):
			_vault = {}; collision_mask = _vault_mask; global_position = vo.land as Vector3
		_aim_and_camera(dt)
		return
	crouch = ctl and Input.is_action_pressed("crouch")
	if ctl and Input.is_action_just_pressed("prone"): prone = not prone
	if not ctl or not _vault.is_empty(): prone = false
	if crouch and prone and Input.is_action_just_pressed("crouch"): prone = false      # crouch key gets you up from the ground
	_prone_t = move_toward(_prone_t, 1.0 if prone else 0.0, dt * 3.0)
	arms.prone = _prone_t
	if prone: crouch = false
	var toggle_aim := (main.get("pause_menu") as Node).get("aim_toggle") as bool       # Settings > Gameplay
	if not ctl or not toggle_aim: _aim_latch = false
	aiming = ctl and (aim_override or ((_aim_latch if toggle_aim else Input.is_action_pressed("aim")) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED))
	var v := Vector3.ZERO
	if ctl:
		if Input.is_action_pressed("move_fwd"): v.z -= 1.0
		if Input.is_action_pressed("move_back"): v.z += 1.0
		if Input.is_action_pressed("move_left"): v.x -= 1.0
		if Input.is_action_pressed("move_right"): v.x += 1.0
	elif rts_dir != Vector3.ZERO and not dead:      # ordered about from the RTS view: turn toward the way and run forward
		yaw = lerp_angle(yaw, atan2(-rts_dir.x, -rts_dir.z), clampf(dt * 10.0, 0.0, 1.0)); v.z = -1.0
	v = v.normalized()
	var sprint := ctl and Input.is_action_pressed("sprint") and v.z < -0.5 and not crouch and not aiming and not prone
	var sp := stats.run_speed
	if prone: sp = stats.crouch_speed * 0.45
	elif crouch: sp = stats.crouch_speed
	elif aiming or (ctl and Input.is_action_pressed("walk")): sp = stats.walk_speed
	elif sprint: sp = stats.sprint_speed
	var w := global_transform.basis * v * sp
	var accel := clampf(dt * (12.0 if is_on_floor() else 3.0), 0.0, 1.0)
	velocity.x = lerpf(velocity.x, w.x, accel); velocity.z = lerpf(velocity.z, w.z, accel)
	apply_gravity(dt)
	if ctl and is_on_floor() and Input.is_action_pressed("jump") and not crouch and not prone:
		var vdir := (global_basis * v).normalized() if v != Vector3.ZERO else -global_basis.z
		var vo2 := Vault.probe(self, vdir)
		if not vo2.is_empty():
			var vcl := _role(vo2.cls as String, vo2.clip as String)      # an uploaded vault/climb clip replaces the stand-in; the move lasts as long as the clip
			if vcl != vo2.clip: vo2.clip = vcl; vo2.dur = clampf(anim.get_animation(vcl).length, 0.5, 3.0); vo2.speed = 1.0
			_vault = vo2; _vault_t = 0.0; _vault_mask = collision_mask; collision_mask = 0
		else: velocity.y = stats.jump_speed
	step_up(dt)
	if body_push != Vector3.ZERO:      # soft push-out from the shared body grid; goes through move_and_slide so walls/doors/stairs still stop it
		velocity.x += body_push.x; velocity.z += body_push.z; body_push = Vector3.ZERO
	move_and_slide()
	_air = 0.0 if is_on_floor() else _air + dt
	sprinting = sprint
	v_moving = v.length() > 0.1 and v.z < -0.3 and not crouch
	_diag_target = 0.0
	_animate(v, sp, sprint)
	_diag_turn = lerpf(_diag_turn, _diag_target, clampf(get_physics_process_delta_time() * 10.0, 0.0, 1.0)); model.rotation.y = _diag_turn
	_aim_and_camera(dt)
	if ctl and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_action_pressed("fire"):
		fire()
	_regen += dt
	if _regen > 6.0 and hp < stats.max_hp: hp = minf(stats.max_hp, hp + dt * 4.0)

# The clip for a role (idle, walk, run, ...) for the weapon in hand: an uploaded/authored clip for that gun class if one exists
# (ClipTable ROLE rules read the clip names), else the rifle's, else the old fixed one. Cached per class.
func _loops_for(n: int) -> Array:      # two loops per uploaded idle variant, built once per count
	if not _idle_loops.has(n):
		var l: Array = []
		l.resize(n); l.fill(2)
		_idle_loops[n] = l
	return _idle_loops[n]
var _role_cache := {}
var _role_cls := ""
var _role_cnt := 0
var _keep_cache := {}
func _keep(clip: String) -> Dictionary:
	if not _keep_cache.has(clip): _keep_cache[clip] = ClipTable.keep_hands(clip)
	return _keep_cache[clip]
var _wc_for: Object = null
var _wc := "rifle"
func _wclass() -> String:      # cached per weapon: no string work every frame
	if weapon.stats != _wc_for: _wc_for = weapon.stats; _wc = ClipTable.class_of_weapon(String(weapon.stats.display_name), String(weapon.stats.weapon_class))
	return _wc
func _roles(role: String, fallback: Array, generic: bool = true) -> Array:
	var c := _wclass()
	var inj := _hurt() and INJURED_ROLES.has(role)      # badly hurt: the limping clips first
	var cnt := anim.get_animation_library("").get_animation_list_size()      # no array made per call
	var ck0 := c + ("!i" if inj else "")
	if ck0 != _role_cls or cnt != _role_cnt: _role_cls = ck0; _role_cnt = cnt; _role_cache.clear(); _keep_cache.clear()      # a new weapon class or newly loaded clips: look again
	var ck := role if generic else role + "!"
	if not _role_cache.has(ck):
		var names: Array = []
		for n in anim.get_animation_list(): names.append(String(n))
		var l: Array = ClipTable.class_clips(names, role, "injured") if inj else []
		if l.is_empty(): l = ClipTable.role_clips(names, role, c, generic)
		_role_cache[ck] = l if not l.is_empty() else fallback
	return _role_cache[ck]
func _cls_clip(role: String) -> String:      # a clip made for this gun class (or the rifle); "" = none, use the code / generic version
	var l := _roles(role, [], false)
	return "" if l.is_empty() else l[0] as String
func _role(role: String, fallback: String) -> String:
	return _roles(role, [fallback])[0] as String
func _ref(clip: String, default: float) -> float:       # the ground speed a locomotion clip was captured at (stored on the clip when baked)
	return anim.get_animation(clip).get_meta("speed", default) as float if anim.has_animation(clip) else default

# ---- every clip in the packs has a job (docs/animation-coverage.md) ----------------------------------------------------------------------------
var _loco_var: int = 0             # which of several equal clips this stretch of walking uses (picked when you start moving)
var _yaw_d: float = 0.0            # signed turn this frame (+ = left)
var _was_air: bool = false
var _was_crouch: bool = false
var _last_gait: String = ""
var _idle_limit: float = 14.0      # seconds of standing still before an idle variation plays (random 8-30)
var _last_var: String = ""
var _melee_last_t: float = -9.0
var blocking: bool = false

func _names() -> Array:
	if _names_cnt != anim.get_animation_library("").get_animation_list_size():
		_names_cnt = anim.get_animation_library("").get_animation_list_size(); _names_list.clear()
		for n in anim.get_animation_list(): _names_list.append(String(n))
	return _names_list
var _names_list: Array = []
var _names_cnt: int = -1

func _hurt() -> bool: return hp < stats.max_hp * 0.35 and not aiming
# The class whose clips play for locomotion and idles: "injured" when badly hurt (limping idles, walks and runs), else the weapon's.
func _eff_class() -> String: return "injured" if _hurt() else _wclass()

func _once(clip: String, spd: float = 1.0, max_s: float = 0.0, key: String = "once") -> void:
	if not anim.has_animation(clip): return
	var clen := anim.get_animation(clip).length
	anim.play(clip, 0.1); anim.seek(0.0, true); anim.speed_scale = spd
	_os_clip = key; _os_t = clen / spd - 0.03 if max_s <= 0.0 else minf(max_s, clen / spd - 0.03)

# One of the 8 move directions from the local velocity (forward is -Z, left is -X here).
var _dir_prev: String = "f"
const DIRS8 := ["f", "fl", "l", "bl", "b", "br", "r", "fr"]
func _dir8(v: Vector3) -> String:
	var ang := atan2(-v.x, -v.z)      # 0 forward, + toward the left
	var pk := DIRS8.find(_dir_prev)
	if absf(angle_difference(pk * PI / 4.0, ang)) < PI / 4.0 * 0.7: return _dir_prev      # hysteresis: stay in the current sector until clearly out of it (no flicker on the boundary)
	var k := int(roundf(ang / (PI / 4.0))) % 8
	_dir_prev = DIRS8[k if k >= 0 else k + 8] as String
	return _dir_prev

var _diag_turn: float = 0.0       # how far the model is turned so a forward / back clip runs along a diagonal (the class has no diagonal clip)
var _diag_target: float = 0.0
var _diag_fb: bool = false        # set by _loco_list when a diagonal fell back to the straight clip

# The clips for a gait and direction (injured class first when hurt, then the weapon's); the diagonal falls back to the straight direction.
func _loco_list(gait: String, dir: String, tag: String = "", arc: String = "") -> Array:
	var names := _names()
	var chain: Array = [dir]
	_diag_fb = false
	if dir.length() == 2: chain.append(dir.substr(0, 1) if (dir.begins_with("f") or dir.begins_with("b")) else dir)
	for cls: String in ([_eff_class(), _wclass()] if _hurt() else [_wclass()]):
		for dd: String in chain:
			var l := ClipTable.dir_clips(names, gait, dd, cls, tag, arc)
			if not l.is_empty() and dd.length() == 2 and cls != "rifle" and (ClipTable.META.get(String(l[0]), {}) as Dictionary).get("class", cls) != cls: l = []      # another class's diagonal (a rifle carry on a pistol or fists): turn the body instead
			if not l.is_empty():
				_diag_fb = dir.length() == 2 and dd != dir
				return l
	return []

# A random idle variation for the situation: the class's own look-around / search / wounded variations plus the NPC idle pool for the mood (alert with a gun, wounded when hurt,
# relaxed with a melee weapon or bare hands, bored and tired mixed in).
func _idle_variation() -> String:
	var names := _names()
	var pool: Array = []
	var cls := _eff_class()
	for role: String in ["variation", "look", "search"]:
		pool.append_array(ClipTable.class_clips(names, role, cls))
	var state := "wounded" if _hurt() else ("alert" if _wclass() in ["rifle", "pistol", "shotgun", "smg", "bolt", "revolver"] else "relaxed")
	pool.append_array(Ambient.pool(names, state, _wclass()))
	if state != "wounded": pool.append_array(Ambient.pool(names, "bored" if state == "relaxed" else "relaxed", _wclass()))
	var out: Array = []
	for n: Variant in pool: if n != _last_var and not out.has(n): out.append(n)
	return "" if out.is_empty() else (out[randi() % out.size()] as String)

# Q: a kick (the melee pack's kick clips); it lands a shove on what is in front at the moment the foot arrives.
func kick() -> void:
	if dead or fp or _air > 0.2 or Vector2(velocity.x, velocity.z).length() > 0.5 or weapon.is_reloading(): return
	var l := ClipTable.tagged_clips(_names(), "attack", "melee", "kick")
	if l.is_empty(): return
	var clip := l[randi() % l.size()] as String
	var contact: float = (ClipTable.META.get(clip, {}) as Dictionary).get("contact", 0.5)
	var spd := clampf(contact / 0.25, 0.8, 2.5)
	_once(clip, spd, 0.0, "kick")
	get_tree().create_timer(contact / spd).timeout.connect(_kick_strike)

func _kick_strike() -> void:
	if dead: return
	var fwd := -global_basis.z; fwd.y = 0.0; fwd = fwd.normalized()
	var q := PhysicsShapeQueryParameters3D.new(); var sh := SphereShape3D.new(); sh.radius = 0.55; q.shape = sh
	q.transform = Transform3D(Basis(), global_position + Vector3(0, 1.0, 0) + fwd * 1.0)
	q.collision_mask = SHOT_MASK; q.exclude = [get_rid()]
	for r: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 6):
		var c: Object = r.collider
		if c == null: continue
		if c.has_method("hit") and c.get_method_argument_count("hit") >= 4: c.call("hit", 6.0, false, (c as Node3D).global_position + Vector3(0, 1.0, 0), fwd)
		if c is CharacterBody3D: (c as CharacterBody3D).velocity += fwd * 5.0

# Z: a taunt (battle cry, chest thump).
func taunt() -> void:
	if dead or fp or _air > 0.2 or Vector2(velocity.x, velocity.z).length() > 0.5 or weapon.is_reloading(): return
	var l := ClipTable.tagged_clips(_names(), "taunt", "melee")
	if not l.is_empty(): _once(l[randi() % l.size()] as String, 1.0, 0.0, "taunt")

# B: a random social emote (wave, nod, point, salute, cheer, dance, shrug, beckon, calm down...).
func emote() -> void:
	var keys := ["wave", "nod", "point", "salute", "cheer", "dance", "shrug", "beckon", "calm", "stretch"]
	gesture(keys[randi() % keys.size()] as String)

# The rifle's own death clips (Mixamo): by where the blow came from, a head shot, a crouch, or a run.
func _death_pick(side: String, zone: String) -> String:
	if _wclass() != "rifle": return ""
	var names := _names(); var l: Array = []
	var head := zone == "head"
	if Vector2(velocity.x, velocity.z).length() > 2.0:
		l = ClipTable.tagged_clips(names, "death", "rifle", "moving")
	elif crouch and head and side == "F":
		l = ClipTable.tagged_clips(names, "death", "rifle", "crouch")
	else:
		var tag := {"F": "front", "B": "back", "R": "right"}.get(side, "front") as String
		for n: Variant in ClipTable.tagged_clips(names, "death", "rifle", tag):
			var hs := ((ClipTable.META.get(String(n), {}) as Dictionary).get("tags", []) as Array).has("headshot")
			var cr := ((ClipTable.META.get(String(n), {}) as Dictionary).get("tags", []) as Array).has("crouch")
			if cr: continue
			if hs == head: l.append(n)
		if l.is_empty(): l = ClipTable.tagged_clips(names, "death", "rifle", tag)
	return "" if l.is_empty() else (l[randi() % l.size()] as String)

func _turn_clip(left: bool) -> String:
	var l := _roles("crouch_turn" if crouch else "turn", [])
	var side := "l" if left else "r"
	var m: Array = []
	for n: Variant in l:
		if String(n).length() > 0 and (ClipTable.META.get(String(n), {}) as Dictionary).get("dir", "") == side: m.append(n)
	if m.is_empty(): m = l
	return "" if m.is_empty() else (m[_loco_var % m.size()] as String)

func _pick(l: Array) -> String: return l[_loco_var % l.size()] as String

func _one_shot(key: String) -> void:
	var r: Dictionary = ClipTable.T[key]
	_os_clip = key; _os_t = r.max_s as float
	var c: String = _role(r.get("role", "") as String, r.clip as String) if r.has("role") else r.clip as String
	if key == "draw" or key == "holster":      # a pistol comes out from the side, a melee weapon off the back: the matching clip of the packs
		var tg := "underarm" if _wclass() in ["pistol", "revolver", "smg"] else ("over_shoulder" if _wclass() == "melee" else "")
		if tg != "":
			for n: String in _names():
				var m: Dictionary = ClipTable.META.get(n, {})
				if (m.get("roles", []) as Array).has(key) and (m.get("tags", []) as Array).has(tg): c = n; break
	anim.play(c, 0.12)
	if (key == "draw" or key == "holster") and c != (r.clip as String) and anim.has_animation(c):      # a clip made for this weapon class: play all of it, fitted to the switch
		var clen := anim.get_animation(c).length; var spd := minf(clen / maxf(r.max_s as float, 0.1), 2.5)      # not faster than 2.5x: the part that fits plays (the end of a draw, the start of a holster)
		var from_t := maxf(clen - (r.max_s as float) * spd, 0.0) if key == "draw" else 0.0
		anim.seek(from_t, true); anim.speed_scale = spd
		_os_t = minf(_os_t, (clen - from_t) / spd - 0.03)      # end before the clip does: a finished clip leaves one empty (bind pose) frame
	else:
		anim.seek(r.from as float, true); anim.speed_scale = r.speed as float

func _animate(v: Vector3, sp: float, sprint: bool) -> void:
	var dt := get_physics_process_delta_time()
	var still := v.length() < 0.1
	if prone:      # lying down: the plain idle pose (straight legs); ArmIK tips the whole body flat
		_os_t = 0.0; _was_still = true
		play((ClipTable.T.idle.clips as Array)[0] as String); return      # the plain idle for every class (a pistol idle's bladed stance rolled the torso onto its side)
	if _os_t > 0.0 and _os_clip == "fidget" and (aiming or weapon.is_reloading() or _hot > 0.0 or weapon.is_firing()): _os_t = 0.0      # aiming, shooting or reloading cuts the idle fidget at once
	if _os_t > 0.0:        # a one-shot is playing: it ends when its time is up, or at once if we start moving (except the start-run)
		_os_t -= dt
		if _os_t > 0.0 and not (not still and _os_clip != "start_run") and not (_os_clip == "start_run" and (sprint or crouch or aiming)): return
		_os_t = 0.0
	if weapon.is_switching() and still and not crouch and _air <= 0.2:      # lower the old gun, raise the new one
		var half: float = weapon.loadout.switch_time * 0.5 if weapon.loadout != null else 0.25
		var left: float = weapon.get("_switch")
		if _sw_phase == 0: _sw_phase = 1; _one_shot("holster"); return
		if _sw_phase == 1 and left <= half: _sw_phase = 2; _one_shot("draw"); return
	elif not weapon.is_switching(): _sw_phase = 0
	if _air > 0.2:
		var ac := ""
		if velocity.y > 0.2:
			var hv := Vector2(velocity.x, velocity.z)
			if hv.length() > 1.5:      # jumping while moving: the forward / backward jump clips
				var back := (-global_basis.z).dot(Vector3(velocity.x, 0, velocity.z)) < 0.0
				var jl := ClipTable.tagged_clips(_names(), "jump_move", _wclass(), "back" if back else "forward")
				if jl.is_empty(): jl = ClipTable.tagged_clips(_names(), "jump_move", "unarmed", "back" if back else "forward")
				if not jl.is_empty(): ac = _pick(jl)
			if ac == "": ac = _role("jump", "")
		if ac == "": ac = _role("fall", "InAir_FallShort")
		play(ac); _was_still = false; _was_air = true; return
	if _was_air:      # touching down
		_was_air = false
		var lcl := _role("land", "")
		if lcl != "" and still and not crouch: _once(lcl, 1.4, 0.45); return
	if crouch != _was_crouch:      # kneeling down / standing up: a transition clip if this weapon class has one (the pistol does)
		_was_crouch = crouch
		var cc := _role("crouch_enter" if crouch else "crouch_exit", "")
		if cc != "" and still and not fp: _once(cc, 1.5, 0.8); return
	blocking = false
	if weapon.stats.weapon_class == "melee" and aiming and not fp and still and not sprint:      # right mouse with a melee weapon: guard (takes a third of the damage)
		var bc := _cls_clip("block")
		if bc != "": blocking = true; _was_still = true; play(bc); return
	# authored Rifle_Reload / Rifle_Aim clips (from Blender) replace the code versions when they exist; third person, standing still
	var authored := ""
	if still and not fp and not crouch:
		if weapon.is_reloading(): authored = _cls_clip("reload")
		elif aiming or _hot > 0.0 or weapon.is_firing():
			if weapon.is_firing() and not aiming:      # shooting from the hip: this class's own firing stance if it has one
				var fpl := ClipTable.class_clips(_names(), "fire_pose", _wclass())
				if not fpl.is_empty(): authored = fpl[0] as String
			if authored == "": authored = _cls_clip("aim")
	elif still and not fp and crouch and (aiming or _hot > 0.0 or weapon.is_firing()) and not weapon.is_reloading():
		var acl := ClipTable.class_clips(_names(), "aim_crouch", _wclass())
		if not acl.is_empty(): authored = acl[0] as String      # kneeling behind the sights
	weapon.reload_by_clip = authored != "" and weapon.is_reloading()
	if authored != "":
		_was_still = true
		play(authored, anim.get_animation(authored).length / maxf(weapon.stats.reload_time, 0.1) if weapon.is_reloading() else 1.0)
		return
	_yaw_d = angle_difference(_yaw_prev, yaw)
	var yaw_rate := absf(_yaw_d) / maxf(dt, 0.001); _yaw_prev = yaw
	if still and yaw_rate > 1.5 and not aiming:      # turning on the spot: the turn clip for that side (several equal ones: one per turn)
		var tc := _turn_clip(_yaw_d > 0.0)
		if tc != "": play(tc); _was_still = true; return
	if still:
		var stopping := not _was_still and _last_gait == "walk"
		_was_still = true; _last_gait = ""
		if stopping and not aiming and not crouch and not fp:      # coming to a halt from a walk: the stop-walking clip, if the class has one
			var spl := ClipTable.tagged_clips(_names(), "stop_walk", _wclass()); var sp2: Array = []
			for n: Variant in spl: if not ((ClipTable.META.get(String(n), {}) as Dictionary).get("tags", []) as Array).has("back"): sp2.append(n)
			if not sp2.is_empty(): _once(sp2[0] as String, 2.2, 0.8); return
		if crouch: play(_role("crouch_idle", ClipTable.T.crouch_idle.clip as String)); return
		if aiming or _hot > 0.0 or weapon.is_firing() or weapon.is_reloading():      # aiming / shooting / reloading: the plain idle only, no variations, no fidget
			_idle_t = 0.0; _idle_clip_t = 0.0
			play((_roles("idle", ClipTable.T.idle.clips as Array)[0]) as String); return
		_idle_t += dt; _idle_clip_t += dt
		var fid: Dictionary = ClipTable.T.fidget
		if _idle_t > _idle_limit and not aiming and _hot <= 0.0 and not weapon.is_switching() and not (fp and weapon.stats.weapon_class != "melee"):      # no idle variation in first person with a gun: the clip (watch check, stretch) takes the left hand off the grip, and the hands are the view
			_idle_t = 0.0; _idle_limit = randf_range(8.0, 30.0)      # standing around: now and then a different idle, never the same twice in a row
			var vc := _idle_variation()
			if vc != "": _once(vc, 1.0, 14.0, "fidget"); _last_var = vc; return
			_one_shot("fidget"); return
		var idle: Dictionary = ClipTable.T.idle
		var names: Array = _roles("idle", idle.clips as Array); var loops: Array = idle.loops if names == (idle.clips as Array) else _loops_for(names.size())
		var cur := names.find(anim.current_animation)
		if cur < 0: cur = 0; play(names[0] as String); _idle_clip_t = 0.0
		elif _idle_clip_t > (loops[cur] as int) * anim.current_animation_length:
			cur = (cur + 1) % names.size(); play(names[cur] as String); _idle_clip_t = 0.0
		else: play(names[cur] as String)
		return
	_idle_t = 0.0
	var d0 := "F" if absf(v.z) >= absf(v.x) and v.z < 0.0 else "x"
	if _was_still and d0 == "F" and not sprint and not crouch and not aiming and _hot <= 0.0 and sp > stats.walk_speed * 1.2:
		_was_still = false; _loco_var = randi(); _one_shot("start_run"); return
	var walking := not sprint and not crouch and sp <= stats.walk_speed * 1.2
	if _was_still:
		_loco_var = randi()
		if d0 == "F" and walking and not aiming and _hot <= 0.0 and not fp:      # setting off at a walk: the start-walking clip, if the class has one
			var swl: Array = []
			for n: Variant in ClipTable.tagged_clips(_names(), "start_walk", _wclass()):
				if not ((ClipTable.META.get(String(n), {}) as Dictionary).get("tags", []) as Array).has("back"): swl.append(n)
			if not swl.is_empty():
				_was_still = false; _last_gait = "walk"; _once(swl[0] as String, 2.2, 0.6, "start_run"); return
	_was_still = false
	var gkey := "sprint" if sprint else ("walk" if (crouch or walking) else "run")
	_last_gait = "sprint" if sprint else ("crouch" if crouch else ("walk" if walking else "run"))
	var dir8 := _dir8(v)
	var def_ref := 6.2 if sprint else (1.4 if crouch else (1.5 if walking else 3.0))
	# walking a curve (turning while moving forward): the arc clips (pistol, injured)
	if dir8 == "f" and not sprint and not crouch and absf(_yaw_d) / maxf(dt, 0.001) > 1.1:
		var al := _loco_list(gkey, "f", "arc", "l" if _yaw_d > 0.0 else "r")
		if not al.is_empty(): var ac2 := _pick(al); play(ac2, sp / _ref(ac2, def_ref)); return
	if dir8 == "f" and (aiming or _hot > 0.0 or weapon.is_firing()) and not sprint and not crouch:
		var aw: Dictionary = ClipTable.T.aim_walk; var awc := _role("fire", aw.clip as String); play(awc, sp / _ref(awc, aw.ref as float)); return      # walking forward with the gun up
	var tag := "crouch" if crouch else ""
	var list := _loco_list(gkey, dir8, tag)
	if sprint and not list.is_empty() and ClipTable.clip_class(list[0] as String) != _wclass() and _wclass() in ["pistol", "revolver"]:      # no pistol sprint clip in the packs: the pistol's own run, played at sprint speed (feet matched), beats a rifle carry on a pistol grip
		var pr := _loco_list("run", dir8, tag)
		if not pr.is_empty() and ClipTable.clip_class(pr[0] as String) == _wclass(): list = pr
	_diag_target = 0.0
	if _diag_fb and not fp:      # no diagonal clip for this class: turn the body toward the move direction so the straight clip's feet run along it (no sideways slide)
		var da := atan2(-v.x, -v.z)
		_diag_target = clampf(angle_difference(0.0 if dir8.begins_with("f") else PI, da), -0.8, 0.8) * (0.55 if (aiming or _hot > 0.0) else 1.0)
	if dir8 == "f":      # the older rifle clips join the new ones as one more variant
		var legacy := _role("crouch_walk" if crouch else ("sprint" if sprint else ("walk" if walking else "run")), "")
		if legacy != "" and not list.has(legacy): list = list.duplicate(); list.append(legacy)
	if not list.is_empty():
		var lc := _pick(list); play(lc, minf(sp / _ref(lc, def_ref), 3.2)); return
	# nothing in the library for this direction: the older Synty strafes
	var gait := "Crouch" if crouch else ("Walk" if walking else "Run")
	var d := "F"
	if absf(v.z) >= absf(v.x): d = "F" if v.z < 0.0 else "B"
	else: d = "L" if v.x < 0.0 else "R"
	var sk := {"L": "strafe_l", "R": "strafe_r", "B": "strafe_back"}.get(d, "") as String
	if sk != "":
		var scl := _cls_clip(sk)
		if scl != "": play(scl, sp / _ref(scl, def_ref)); return
	var clip := gait + "_"
	if d == "F": clip += "FwdStrafeF" if crouch else "F"
	elif d == "B": clip += "BckStrafeB"
	else: clip += "FwdStrafe" + d
	play(clip, sp / _ref(clip, def_ref))

var _lean: float = 0.0            # -1 right .. +1 left: corner peek (hold [ or ]); the spine rolls and the camera slides out sideways
func _aim_and_camera(dt: float) -> void:
	var k := clampf(dt * 12.0, 0.0, 1.0)
	var lean_want := 0.0
	if controllable() and _vault.is_empty() and not sprinting:
		lean_want = Input.get_action_strength("lean_l") - Input.get_action_strength("lean_r")
	_lean = move_toward(_lean, lean_want, dt * 5.0)
	arms.lean = _lean * 0.36
	if fp:    # the eye rides on the animated head, so the camera never ends up inside the face or hood
		pivot.position = pivot.position.lerp(_head + Vector3(-_lean * 0.2, HEAD_UP, 0), clampf(dt * 30.0, 0.0, 1.0))
	else:
		pivot.position = pivot.position.lerp(Vector3(-_lean * 0.22, 0.42 if prone else (EYE_CROUCH if crouch else EYE), 0), k)
	arms.spine_pitch = pitch
	arms.hide_head = fp
	var ws := weapon.stats
	weapon.fp_hands = fp and aiming
	_hot = 2.5 if aiming else maxf(0.0, _hot - dt)
	var low_ready := not fp and not aiming and not sprinting and _hot <= 0.0 and not weapon.is_reloading()
	# the barrel converges on where the crosshair points: the camera ray's hit, or 25 m out (never closer than 5 m)
	var ray_o := cam.global_position; var ray_d := -cam.global_basis.z
	if _aim_q == null: _aim_q = PhysicsRayQueryParameters3D.create(ray_o, ray_o, SHOT_MASK, [get_rid()])      # one query object reused every frame
	_aim_q.from = ray_o; _aim_q.to = ray_o + ray_d * 25.0
	var aim_hit := get_world_3d().direct_space_state.intersect_ray(_aim_q)
	var aim_dist := 25.0 if aim_hit.is_empty() else clampf(ray_o.distance_to(aim_hit.position as Vector3), 2.5, 25.0)
	weapon.aim_point = ray_o + ray_d * aim_dist
	# carry poses follow where the camera looks (down more, up to level), but never rise above the horizon
	var base_pitch := ws.carry_pitch_sprint if sprinting else ws.carry_pitch_low
	weapon.carry_pitch_deg = clampf(base_pitch + rad_to_deg(pitch) * 0.6, -60.0, 0.0)
	arms.follow_hand = lerpf(arms.follow_hand, 0.6 if (low_ready and v_moving) else 0.0, clampf(dt * 8.0, 0.0, 1.0))      # Mixamo walk/run arms carry the gun (not fully: the left hand must still reach the handguard)
	var keep: Dictionary = _keep(anim.current_animation)      # a clip flagged "keep hands": its authored arms win
	var keep_now := not keep.is_empty() and not fp
	if keep_now: _keep_out = keep.out as float
	arms.hands_weight = move_toward(arms.hands_weight, 0.0 if keep_now else 1.0, dt / maxf((keep.in as float) if keep_now else _keep_out, 0.02))
	arms.follow_hand = maxf(arms.follow_hand, 1.0 - arms.hands_weight)             # the gun rides the clip's right hand
	weapon.clip_driven = _os_clip == "melee" and _os_t > 0.0
	if weapon.clip_driven: arms.follow_hand = 1.0      # a melee swing clip: the weapon follows its hand along the arc
	arms.left_free = move_toward(arms.left_free, 1.0 if (weapon.stats.weapon_class == "melee" and not ClipTable.TWO_HANDED.has(String(weapon.stats.display_name))) else 0.0, dt * 10.0)      # a light, one-handed melee weapon: the left arm hangs or swings with the clip (it does not float beside the grip)
	weapon.carry_weight = lerpf(weapon.carry_weight, 1.0 if (sprinting or low_ready) else 0.0, clampf(dt * 8.0, 0.0, 1.0))
	weapon.aim_weight = lerpf(weapon.aim_weight, 0.0 if (sprinting or low_ready) else 1.0, clampf(dt * 8.0, 0.0, 1.0))
	arms.support_curl_boost = 0.4 if (fp and aiming) else 0.0
	arms.anim_elbow = not fp
	arms.hand_scale = lerpf(arms.hand_scale, FP_HAND_SCALE if fp else 1.0, clampf(dt * 12.0, 0.0, 1.0))
	arms.thumb_curl = THUMB_CURL      # the thumb wraps over the grip (data: animation/tuning/tuning.json "grip")
	weapon.scale = weapon.scale.lerp(Vector3.ONE * (0.85 if fp else 1.0), clampf(dt * 12.0, 0.0, 1.0))      # first person: a slimmer viewmodel
	# the gun rides on the neck (after animation), so it bobs and leans with the body instead of hanging in the air
	mount.position = mount.position.lerp(_head + Vector3(-_lean * 0.2, HEAD_UP, 0), clampf(dt * 30.0, 0.0, 1.0))
	var follow := 0.0 if arms == null else 1.0
	if fp: follow = 0.06 if aiming else 0.12      # first person: the gun moves as one piece; the body's sway is only a hint (the step bob below is the visible motion)
	mount.rotation = Vector3(lerpf(mount.rotation.x, pitch * (0.3 if sprinting else 1.0) + _sway.x * follow, k), 0.0, lerpf(mount.rotation.z, _sway.z * follow + _lean * 0.2, k))
	if fp:      # first person has no visible body: fake the rhythm of the steps, scaled by speed, plus breathing
		var spd := Vector2(velocity.x, velocity.z).length()
		var clip_len := maxf(anim.current_animation_length, 0.1)
		if spd > 0.3: _fp_phase = anim.current_animation_position / clip_len * TAU
		var amt := clampf(spd / 4.0, 0.0, 1.4) * (0.06 if aiming else 1.0)
		var t := Time.get_ticks_msec() * 0.001
		mount.position += Vector3(sin(_fp_phase) * 0.010 * amt, sin(_fp_phase * 2.0) * 0.014 * amt + sin(t * 1.7) * 0.0015, 0.0)
		mount.rotation.z += sin(_fp_phase) * 0.012 * amt
	arms.spine_yaw = lerpf(arms.spine_yaw, -0.12 if sprinting else -0.5, k)
	if sprinting and fp:      # first person sprint: the hip pose, lowered and angled a little, still in view
		weapon.hold = ws.hold_fp_hip + Vector3(-0.02, -0.05, ws.hold_fp_move_in + 0.02); weapon.hold_rot = ws.hold_fp_hip_rot + Vector3(0.12, 0.3, 0.0)
	elif sprinting:      # sprint carry: gun across the chest, both hands still on it
		weapon.hold = ws.hold_sprint; weapon.hold_rot = ws.hold_sprint_rot
	elif low_ready:    # low-ready: muzzle down, both hands on the gun, nothing aimed
		weapon.hold = ws.hold_low; weapon.hold_rot = ws.hold_low_rot
	else:
		weapon.hold_rot = ws.hold_fp_hip_rot if (fp and not aiming) else Vector3.ZERO
		if fp: weapon.hold = ws.hold_fp_aim if aiming else ws.hold_fp_hip + Vector3(0.0, 0.0, ws.hold_fp_move_in if velocity.length() > 0.5 else 0.0)      # moving: the gun comes in a little, the body's lean moves the left shoulder away and the long handguard would be out of reach
		else: weapon.hold = ws.hold_aim if aiming else ws.hold_hip
	var base_fov := (main.get("pause_menu") as Node).get("fov") as float          # Settings > Gameplay (default 70)
	cam.fov = lerpf(cam.fov, base_fov - (20.0 if aiming else 0.0) + (5.0 if fp else 0.0), k)
	var want := CAM_FP if fp else (CAM_TPS_AIM if aiming else CAM_TPS)
	_cam_local = _cam_local.lerp(want, k)
	var target := _cam_local
	if not fp:   # keep the third-person camera out of walls
		var from := pivot.global_position
		var to := pivot.global_transform * _cam_local
		var q := PhysicsRayQueryParameters3D.create(from, to, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			var dist := maxf(0.25, from.distance_to(hit.position) - 0.25)
			target = _cam_local.normalized() * minf(dist, _cam_local.length())
	if not fp:
		var piv_h := pivot.global_position.y - global_position.y
		var cam_h := (pivot.global_transform * target).y - global_position.y
		if cam_h > CAM_MAX_H and cam_h > piv_h: target *= clampf((CAM_MAX_H - piv_h) / (cam_h - piv_h), 0.3, 1.0)      # pulled in along the boom instead of rising into the leaves
	cam.position = target
	weapon.aimed = aiming; weapon.braced = crouch
	var rv := weapon.recoil.view()          # recoil lives in weapons/recoil.gd; the camera just follows it
	cam.rotation = Vector3(rv.x, rv.y, 0.0) + (weapon.swing_cam() if fp else Vector3.ZERO)      # first person: the swing moves the view too (weapons/weapon.gd)
	weapon.floor_y = global_position.y

func fire() -> void:
	var dir := -cam.global_basis.z
	if weapon.try_fire(cam.global_position, dir, [get_rid()], SHOT_MASK):
		cam.fov += 1.2
		if weapon.stats.weapon_class == "melee": _melee_body()

# The body of a melee swing: an authored swing clip (the Synty sword-combat set) so the hips and shoulders turn and the feet step; the arms
# still follow the weapon's own swing through the arm IK. Light blows cycle A/B/C, a heavy weapon chops, a knife stabs. Third person, standing still.
var _melee_n: int = 0
# A hand gesture to a survivor or the squad ("beckon", "wave", "nod", "point"...): plays on the body, any weapon, standing still, third person. Moving cuts it.
func _on_worn(slot: String, on: bool) -> void:      # backpack on / off: the shoulder-equip stand-ins
	if slot == "back": gesture("pack_on" if on else "pack_off")

func gesture(key: String) -> void:
	if fp or crouch or _air > 0.2 or Vector2(velocity.x, velocity.z).length() > 0.5 or weapon.is_firing() or weapon.is_reloading(): return
	var names: Array = []
	for n: Variant in anim.get_animation_list(): names.append(String(n))
	var c: String = Ambient.gesture_clip(names, key)
	if c == "": return
	_os_clip = "gesture"; _os_t = anim.get_animation(c).length
	anim.play(c, 0.15); anim.seek(0.0, true); anim.speed_scale = 1.0
func _melee_body() -> void:
	if crouch or _air > 0.2: return
	var hv := Vector2(velocity.x, velocity.z).length()
	var t := weapon.stats.swing_time as float
	var strike := maxf(t * weapon.stats.swing_hit_at, 0.05)      # when the weapon lands its blow
	var names := _names()
	var pool: Array = []
	if hv > 3.5 and not fp:      # a blow on the run: the lunging attack
		pool = ClipTable.tagged_clips(names, "attack", "melee", "jump")
	elif hv > 0.5: return
	else:
		var want := "Stab" if t <= 0.35 else ("Heavy" if t >= 0.6 else "Light")      # knife, axe/hammer, bat/machete
		for n: Variant in _roles("melee", [], false):
			if String(n).contains(want): pool.append(n)      # the sword-combat swings
		var tags: Array = ["horizontal", "backhand"] if want == "Light" else (["downward", "360"] if want == "Heavy" else [])
		for tg: String in tags: pool.append_array(ClipTable.tagged_clips(names, "attack", "melee", tg))      # the axe pack's blows for the weapon's weight
		if pool.is_empty(): pool = _roles("melee", [], false)
	var ok: Array = []
	for n: Variant in pool:
		var cn := String(n)
		var contact: float = ClipTable.MELEE_CONTACT.get(cn, (ClipTable.META.get(cn, {}) as Dictionary).get("contact", anim.get_animation(cn).length * 0.42) if anim.has_animation(cn) else 0.4)
		if contact / strike <= 2.8 and contact / strike >= 0.5: ok.append(cn)      # a clip that has to be sped up more than that looks wrong: skip it for this weapon
	if ok.is_empty(): ok = pool
	if ok.is_empty(): return
	var clip := ok[_melee_n % ok.size()] as String; _melee_n += randi() % 2 + 1      # varied, not a fixed cycle
	if not anim.has_animation(clip): return
	var clen := anim.get_animation(clip).length
	var contact2: float = ClipTable.MELEE_CONTACT.get(clip, (ClipTable.META.get(clip, {}) as Dictionary).get("contact", clen * 0.42))
	var spd := clampf(contact2 / strike, 0.6, 3.0)      # speed the clip up or down so its blow is that moment
	_os_clip = "melee"; _os_t = minf(clen / spd, t * 2.2)
	anim.play(clip, 0.06); anim.seek(0.0, true); anim.speed_scale = spd

# One box of ammo out of the inventory for a reload; false when there is none.
func _take_ammo_box(id: String) -> bool:
	var inv: RefCounted = main.get("player_inv")
	for i in (inv.get("slots") as Array).size():
		if ((inv.get("slots") as Array)[i] as Dictionary)["id"] == id: inv.call("remove_at", i, 1); return true
	return false

# A melee blow landed (the weapon already did the damage): same feedback as a bullet hit.
func _on_melee_hit(c: Object, killed: bool, _head: bool) -> void:
	main.call("hit_marker", killed)
	var fxn := get_tree().get_first_node_in_group("fx")
	if fxn != null: fxn.call("hit_feedback", killed, str(c.get("last_zone")) == "head")

func _on_fired(from: Vector3, to: Vector3, hit: Dictionary) -> void:
	var rc := _cls_clip("recoil")      # an authored recoil clip for this gun class (from Blender/Mixamo) is added on top of the arms
	if rc != "": arms.recoil_clip = anim.get_animation(rc); arms.recoil_t = 0.0
	if not hit.is_empty() and (hit.collider as Object).has_method("hit"):
		var c := hit.collider as Node3D
		if c.get_method_argument_count("hit") >= 4:      # zombie hit zones: the zone decides head/limb; it wants where and from which way
			c.call("hit", weapon.stats.damage, false, hit.position, (to - from).normalized())
		else:
			c.call("hit", weapon.stats.damage, (hit.position as Vector3).y - c.global_position.y > 1.45)
		main.call("hit_marker", c.get("dead") as bool)
		var fxn := get_tree().get_first_node_in_group("fx")     # weapons/fx.gd: hit tick sound, headshot hit-stop
		if fxn != null: fxn.call("hit_feedback", c.get("dead") as bool, str(c.get("last_zone")) == "head")
		cam.fov += 0.8; weapon.recoil.jolt(0.15)             # a tiny kick on every hit

# n: damage. dir: the way the blow travelled (world space; zero = unknown). zone: which body part took it (reactions.gd names).
func damage(n: float, dir: Vector3 = Vector3.ZERO, zone: String = "torso") -> void:
	if dead: return
	if main != null and main.get("god_mode") == true: _regen = 0.0; return      # god mode (main.gd): the blow lands visually, health never drops
	if blocking: n *= 0.35      # guarding with a melee weapon
	hp -= n; _regen = 0.0
	var side := Reactions.side_of(global_basis, dir) if dir != Vector3.ZERO else "F"
	if hp > 0.0 and blocking:
		var br := _cls_clip("block_react")
		if br != "": _once(br, 1.3, 0.0, "hit")
	elif hp > 0.0 and n >= 5.0 and velocity.length() < 0.5:
		if dir == Vector3.ZERO: _one_shot("hit")
		else:
			var row: Dictionary = ClipTable.T.hit
			var hc := Reactions.hit_clip(zone, side, n)
			if n >= Reactions.HEAVY_DAMAGE and randf() < 0.5:      # a big blow: sometimes the heavy reaction (staggers, grabs the gut)
				var hh := ClipTable.tagged_clips(_names(), "hit_heavy", "melee", "front" if side == "F" else ("left" if side == "L" else ("right" if side == "R" else "")))
				if hh.is_empty(): hh = ClipTable.tagged_clips(_names(), "hit_heavy", "melee")
				if not hh.is_empty(): hc = hh[randi() % hh.size()] as String
			anim.play(hc, 0.1); anim.speed_scale = Reactions.SPEED
			_os_clip = "hit"; _os_t = row.max_s as float
	if hp <= 0.0:
		dead = true; fp = false; arms.active = false; weapon.visible = false
		var dclip: String = _role("death", ClipTable.T.death.clip as String) if dir == Vector3.ZERO else Reactions.death_clip(side, zone, randf())
		var dp := _death_pick(side, zone) if dir != Vector3.ZERO else ""
		if dp != "": dclip = dp
		play(dclip, 1.0, 0.1)
