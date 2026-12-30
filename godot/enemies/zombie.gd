extends "res://core/actor.gd"
# Zombie: stands or strolls until it sees someone or hears a shot, goes to look, chases, winds up and hits,
# gives up after a while. Shots hit zones on its bones: it flinches, limps, crawls, loses limbs, dies.
const Actions := preload("res://animation/actions.gd")
const ZombieStats := preload("res://enemies/zombie_stats.gd")
const HitBody := preload("res://enemies/zombie_hitbody.gd")
const Zombie := preload("res://enemies/zombie.gd")
const ZombifyMat := preload("res://enemies/zombify_mat.gd")
const SignalGrid := preload("res://enemies/signal_grid.gd")
const Horde := preload("res://enemies/horde.gd")
const Infection := preload("res://enemies/infection.gd")
const Voice := preload("res://enemies/zombie_voice.gd")
const Ambient := preload("res://animation/ambient.gd")
const ClipTable := preload("res://animation/clip_table.gd")
const LimbCut := preload("res://enemies/limb_cut.gd")
const Pose := preload("res://enemies/zombie_pose.gd")
const Gore := preload("res://enemies/gore.gd")
# Death clips: where the body ends up, in the model's own space (x = its left, z = its front), for the blood pool.
const DEATH_LIES := {"Rifle_Death_From_The_Front": Vector2(-0.1, -0.25), "Rifle_Death_From_The_Back": Vector2(0.07, 0.28), "Rifle_Death_From_Right": Vector2(0.2, -0.09),
	"Rifle_Death_From_Front_Headshot": Vector2(0.02, -0.27), "Rifle_Death_From_Back_Headshot": Vector2(-0.03, 0.27), "Death_F_01": Vector2(0, 1.0), "Death_B_01": Vector2(0, -0.3), "Death_L_01": Vector2(-0.5, -0.6),
	"Death_R_01": Vector2(0.6, -0.6), "Death_Head_F": Vector2(0, -0.3), "Death_Head_L": Vector2(-0.5, -0.6),
	"Death_Head_R": Vector2(0.6, -0.6), "Death_Spine_B": Vector2(0, -0.2), "Death_Stomach_F": Vector2(0, 0.5)}
const BODY_LAYER := 32      # zombies block each other on layer 32; layer 2 is what shots hit
var stats: ZombieStats
var zones: Array[Dictionary] = []      # hit capsules: {zone, bone, tip, off (tip offset in bone space), r, on}. No physics bodies: they are tested by script when a shot lands
var zone_dmg: Dictionary = {}          # zone -> damage taken there so far (limb reactions build on this)
var last_zone: StringName = &""
var severed: Array[StringName] = []     # zones that have been shot off
var cutter: LimbCut
var pose: Pose
var _shot_dir: Vector3 = Vector3.ZERO   # way the last shot was travelling (picks the flinch and the fall)
var _burst: float = 0.0                # damage taken in the last moment (several pellets add up)
var _kd: int = 0                       # knockdown: 0 up, 1 falling, 2 lying, 3 getting up
var _kd_t: float = 0.0
var _way: Vector3 = Vector3.ZERO       # next spot on the navmesh path to the goal
var _way_t: float = 0.0                # re-path timer (staggered per zombie, a path costs ~2 ms)
var _gait: float = 0.0                 # per zombie: how uneven its steps are
var crawling: bool = false             # a leg is gone: lies down and drags itself along
var _limp: float = 0.0                 # 0..1, worst leg damage / leg_break
var _neck: int = -1
var speed: float = 1.0
var art: String = ""                   # the art key actually used
var genes: Dictionary = {}              # rolled at spawn by the horde (speed, size, strength, sight, hearing, night, mutant)
var tgt: Node3D = null
var state: StringName = &"idle"        # idle, wander, search (going to look), chase, attack
var runner: bool = false               # rare: sprints when it chases
var goal: Vector3 = Vector3.ZERO        # where it is walking to (wander spot, a noise, where prey was last seen)
var _think: float = 0.0
var _timer: float = 0.0                # idle: time left standing; wander: time left to get there
var _lost: float = 0.0                 # search: seconds spent looking around at the spot
var _travel: float = 0.0               # search: seconds spent walking to the spot
var last_known: Vector3 = Vector3.ZERO   # where prey was last seen or a noise last heard (zero = none)
var last_known_age: float = 1e9        # seconds since
var _heard_loud: float = 0.0           # loudness (m) of the noise it is going to; a quieter one heard soon after is ignored
var _wind: float = 0.0                 # attack: time until the hit lands
var _struck: bool = false
var _screamed: bool = false
var _surging: bool = false                  # its horde is chasing the player: run at him with the others
var _burn: float = 0.0                    # seconds still alight (burn_dps a second); a burning zombie panics
var _panic: float = 0.0
var _stagger: float = 0.0
var _sway: float = 0.0

func setup(m: Node, s: ZombieStats, art_key: String) -> void:
	main = m; stats = s; hp = s.max_hp
	genes = Horde.of(m).roll_genes(s)
	hp *= _special("hp", 1.0)
	var boss := (s.mutant_art.get(String(genes.get("mutant", &"")), "") as String)
	if boss != "": art_key = boss                                          # a mutant is a boss zombie (rare)
	art = art_key
	speed = randf_range(s.walk_speed, s.run_speed) * (genes["speed"] as float); runner = randf() < s.runner_chance or (genes.get("runner", false) as bool)
	_think = randf() * 0.3; _way_t = randf() * 0.4; _sway = randf() * 10.0; _timer = randf_range(s.wander_pause.x, s.wander_pause.y)
	make_body(art_key, BODY_LAYER, 1 | BODY_LAYER, 0.35 * clampf(genes["size"] as float, 1.0, 1.6))
	_slim_library()
	_make_hitbody(); _setup_lod(); _apply_genes(); Horde.of(m); _voice_t = randf_range(2.0, 10.0)                        # zombies block each other: no stacking
	if stats.zombify_default > 0.0 and randf() < stats.zombify_default: zombify(randi() % 2, randf())
	_hook_blasts()
	_make_zones(); _neck = skeleton.find_bone("Neck"); skeleton.skeleton_updated.connect(_cache_zones)
	pose = Pose.new(); skeleton.add_child(pose)                           # zombie posture on top of the human clips
	pose.hunch = randf_range(s.hunch.x, s.hunch.y); pose.lean = randf_range(-s.lean, s.lean)
	pose.head_roll = randf_range(-s.head_roll, s.head_roll); pose.head_pitch = randf_range(s.head_pitch.x, s.head_pitch.y)
	_gait = randf_range(0.3, 1.0) * s.gait_uneven
	cutter = LimbCut.new(); skeleton.add_child(cutter)                    # after the arm IK, so a cut arm stays cut
	arms.right_target = _reach(0.2); arms.left_target = _reach(-0.2)
	arms.finger_curl = 0.35; arms.support_curl = 0.35
	model.rotation.x = -0.05          # leans in a little; the hunch itself is in zombie_pose
	rotation.y = randf() * TAU
	play("Sway_Drunk_Loop")

func _reach(x: float) -> Marker3D:
	var mk := Marker3D.new(); mk.position = Vector3(x, 1.28, -0.5); add_child(mk)
	return mk

# --- distance tiers (see zombie_stats) -----------------------------------------------
var lod: int = 0                       # 0 near .. 3 far / off screen (see zombie_stats.lod_dist)
var _acc: float = 0.0                  # animation time not yet played (mid and far zombies animate at a lower rate)
var _ptick: int = 0                    # far zombies run their physics step every few ticks
var _meshes: Array[MeshInstance3D] = []
var _shadow: bool = true
var _frozen: bool = false              # a dead zombie that has finished falling: nothing updates any more

func _setup_lod() -> void:
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL      # we step it ourselves, at the tier's rate
	skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	for n in skeleton.get_children():                                     # the Synty prefab carries ~30 hidden outfit variants: drop them
		if n is MeshInstance3D:
			if (n as MeshInstance3D).visible: _meshes.append(n)
			else: n.queue_free()
	_acc = randf() * 0.05; _ptick = randi() % 3

# Zombies use a slice of the clip library: a new AnimationPlayer resolves every track of every clip on its first frame
# (137 clips = 3500 tracks, tens of ms each), so a horde of 150 stalled the game. Built once, shared by every zombie.
const KEEP_CLIPS := ["Walk_F", "Run_F", "Sprint_F", "Death", "Hit_", "KnockDown", "Attack", "Sway_Drunk", "Tired_Sway", "Roar", "Wounded", "Shuffle", "Idle_Standing", "Crawl", "Zombie_", "Rifle_Death_From", "Melee_Standing_React_Large"]
static var _lib: AnimationLibrary
func _slim_library() -> void:
	if _lib == null:
		var full := load(Art.ANIMS) as AnimationLibrary
		var names := Array(full.get_animation_list())
		var keep := {}
		for n: String in names:
			for pre: String in KEEP_CLIPS: if n.begins_with(pre): keep[n] = true
		for st: String in ["wounded", "tired", "bored"]:
			for n: String in Ambient.pool(names, st, "unarmed", "Sway_Drunk_Loop"): keep[n] = true
		_lib = AnimationLibrary.new()
		for n: String in keep: _lib.add_animation(n, full.get_animation(n))
	anim.remove_animation_library("")
	anim.add_animation_library("", _lib)

# The packs' own zombie clips (Zombie_Walk, Zombie_Run, Zombie_Idle, Zombie_Attack...) join the older ones: each zombie keeps one walk, one run, one idle and one attack look, picked
# from its id, and its legs are scaled by the clip's measured planted-foot speed (so the feet do not slide on any of them).
func _variant(opts: Array) -> String:
	var pick := opts[int(get_instance_id()) % opts.size()] as String
	return pick if anim.has_animation(pick) else opts[0] as String
func _cspeed(clip: String, fallback: float) -> float:
	return maxf(anim.get_animation(clip).get_meta("speed", fallback) as float, 0.3) if anim.has_animation(clip) else fallback
func _idle_base() -> String: return _variant(["Sway_Drunk_Loop", "Zombie_Idle"])

# One number of this zombie's special type (brute, screamer...) from the stats data; `fallback` for a regular zombie.
func _special(key: String, fallback: float) -> float:
	var kind := String(genes.get("mutant", &""))
	if kind == "": return fallback
	return float((stats.mutants.get(kind, {}) as Dictionary).get(key, fallback))

# The model's standing height in its bind pose (metres), measured once per art key.
static var _native := {}
func native_height() -> float:
	if _native.has(art): return _native[art] as float
	var h := 0.0
	for mi: MeshInstance3D in _meshes:
		if mi.mesh != null: h = maxf(h, mi.mesh.get_aabb().size.y)
	if h < 0.5: h = 1.8
	_native[art] = h
	return h

# Blasts: Atmosphere's blaster emits blasted(pos, radius, kind); one hook for all zombies, found once. Cost per blast: one pass over the zombies list.
static var _blaster_id: int = 0                                     # the blaster node already connected (a new game builds a new one)
func _hook_blasts() -> void:
	for c in main.get_children():
		var b: Variant = c.get("blaster")
		if b != null and (b as Object).get_instance_id() != _blaster_id:
			_blaster_id = (b as Object).get_instance_id()
			(b as Node).connect("blasted", Zombie._blast_sig.bind(main)); return      # a static callable: a lambda would die with the zombie that made it
static func _blast_sig(pos: Vector3, radius: float, kind: String, host: Node) -> void: _blast(host, pos, radius, kind)
static func _blast(main: Node, pos: Vector3, radius: float, kind: String) -> void:
	for z: Variant in (main.get("zombies") as Array).duplicate():
		if not is_instance_valid(z) or (z as Object).get("dead") as bool: continue
		var zz := z as Node3D
		var d := zz.global_position - pos; d.y = 0.0
		var f := 1.0 - d.length() / maxf(radius, 0.1)
		if f <= 0.0: continue
		var cfg := ((zz.get("stats") as Resource).get("blast_kinds") as Dictionary).get(kind, {}) as Dictionary
		if cfg.is_empty(): continue
		zz.call("take_hit", (cfg["dmg"] as float) * f, d.normalized() if d.length() > 0.05 else Vector3.FORWARD, (cfg["knock"] as float) * f * 1.0)
		if (cfg.get("burn", false) as bool) and not (zz.get("dead") as bool): zz.call("ignite", (zz.get("stats") as Resource).get("burn_secs") as float)
func ignite(secs: float) -> void:
	if dead: return
	if _burn <= 0.0: zombify(2, 0.0)                                     # the burnt look from the first moment
	_burn = maxf(_burn, secs); _panic = maxf(_panic, secs)

# Zombify layer: a shared tint material per level over every mesh (pallor/rot/burnt), plus blood. level -1 = none.
func zombify(level: int, blood: float) -> void:
	var tint := stats.zombify_tints[clampi(level, 0, stats.zombify_tints.size() - 1)]
	var k := 0.0 if level >= 2 else clampf(blood, 0.0, 1.0)              # a burnt body is charred, not bloody
	var mat := ZombifyMat.material(tint, stats.zombify_blood, k)
	var seed_v := randf() * 50.0
	for mi: MeshInstance3D in _meshes:
		ZombifyMat.prepare(mi); mi.material_overlay = mat; mi.set_instance_shader_parameter("seed", seed_v)
	set_meta("zombified", level)

# Genes change the body: size scales the model and the hit capsule; a mutant gets a placeholder tint.
func _apply_genes() -> void:
	var sz := genes["size"] as float
	var sh := _special("height", 0.0)
	if sh > 0.0: sz *= sh / maxf(native_height(), 0.5)                    # a special with its own height: boss models are scaled to it too
	elif not art.begins_with("chr.zombie.boss."):                         # every model is normalised to its picked height first (packs differ in native size), then the gene scales it (specials only)
		var h := (get_meta("height") as float) if has_meta("height") else (genes.get("height", 1.8) as float)
		sz *= h / maxf(native_height(), 0.5)
	model.scale = Vector3.ONE * sz; _hitbody.scale = Vector3.ONE * sz
	if (genes["mutant"] as StringName) != &"" and not art.begins_with("chr.zombie.boss."):
		var mat := StandardMaterial3D.new(); mat.albedo_color = genes["tint"] as Color
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		for mi in _meshes: mi.material_overlay = mat

# Idle variations (the Ambient pool of animation/ambient.gd): a zombie standing around plays a different idle every 8-30 s.
# Zombie-ish clips join by their file name (a clip with "zombie" in its name joins the wounded pool); only clips with no gun in them.
var _idle_dir := Ambient.Director.new()
var _idle_pool: Array = []
static var _pool_cache: Array = []              # the idle pool is the same for every zombie (one shared clip library): built once, not per zombie (it cost ~25 ms each)
func build_idle_pool() -> void:                 # also called by the smoke test, so the pool never depends on the director's timer
	if not _idle_pool.is_empty() or anim == null: return
	if _pool_cache.is_empty():
		var names := Array(anim.get_animation_list())
		for st: String in ["wounded", "tired", "bored"]:
			for n: String in Ambient.pool(names, st, "unarmed", "Sway_Drunk_Loop"):
				if not _pool_cache.has(n) and ClipTable.clip_class(n) == "unarmed" and not n.begins_with("Death") and not n.begins_with("Hit") and not n.begins_with("KnockDown"): _pool_cache.append(n)
		for n: String in ["Zombie_Idle", "Zombie_Scream", "Zombie_Biting", "Zombie_Biting_2", "Zombie_Neck_Bite"]:      # groaning, screaming, chewing: a zombie standing around does these too
			if anim.has_animation(n) and not _pool_cache.has(n): _pool_cache.append(n)
	_idle_pool = _pool_cache
func _idle_variation(dt: float) -> void:
	build_idle_pool()
	var pick := _idle_dir.tick(dt, true, _idle_pool, func(c: String) -> float: return anim.get_animation(c).length) as String
	if pick != "": play(pick, 1.0, Ambient.BLEND)
	elif not _idle_dir.playing(): play(_idle_base())

# Sounds (data in zombie_sounds.tres): far zombies stay silent, and a global voice cap keeps a crowd cheap.
var _voice_t: float = 0.0
var _step_i: int = 0
func say(key: String) -> void:
	if lod >= 3: return
	Voice.of(main).say(key, global_position + Vector3(0, 1.5, 0), self)

# Called by the horde manager every 0.2 s: rank 0 is the zombie nearest the player.
var crowd_push: Vector3 = Vector3.ZERO  # set by the horde manager: away from neighbours that are too close
var _solid: bool = true
func apply_tier(rank: int, d: float, in_view: bool, d_interest: float = 0.0) -> void:
	lod = 3
	for i in 3:
		if d < stats.lod_dist[i]: lod = i; break
	if lod > 0 and d > 4.0 and not in_view: lod = 3                       # nobody sees a zombie behind the camera: it can animate slowly
	if lod == 0 and rank >= stats.anim_full: lod = 1                      # budget: a crowd animates at full rate only for its nearest members
	var want := d < stats.shadow_range and rank < stats.shadow_max        # same for shadows
	if want != _shadow:
		_shadow = want
		for mi in _meshes: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if want else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fog := main.get_meta("fog_end", 1e9) as float                    # beyond the fog nothing can be seen: no AI, no animation, no physics, not drawn
	_sleep(d_interest > fog and not in_view)
	var modifiers_on := lod < 3 and not _asleep                          # off screen or far: no posture/IK modifiers either
	if pose != null and pose.active != modifiers_on: pose.active = modifiers_on; if arms != null: arms.active = modifiers_on and _stagger <= 0.0
	var reach := float(main.get_meta("fog_clear_m", 30.0)) * 2.0       # collision is on within twice the clear fog radius, and for anything in view through a scope; far background bodies do not collide
	var scoped := main.get_meta("scoped_view", false) as bool and in_view
	var solid := rank < stats.solid_max and (d_interest < reach or scoped)                                   # only the nearest bump into each other; the rest are pushed apart by crowd_push
	if solid != _solid:
		_solid = solid
		collision_layer = BODY_LAYER if solid else 0; collision_mask = 1 | (BODY_LAYER if solid else 0)

var _asleep: bool = false
func _sleep(on: bool) -> void:
	if on == _asleep or dead: return
	_asleep = on
	set_process(not on); set_physics_process(not on); visible = not on
	if not on: _acc = 1.0                                                 # catch the animation up in one step

func _process(dt: float) -> void:
	if _frozen: return
	_acc += dt
	var hz := stats.anim_hz[lod]
	var step := 0.0 if hz <= 0.0 else 1.0 / hz
	if _acc < step: return
	anim.advance(_acc); skeleton.advance(_acc); _acc = 0.0
	if dead and not anim.is_playing(): _frozen = true; set_physics_process(false)             # lying still: stop updating

var _hitbody: StaticBody3D
var _stand_cs: CollisionShape3D
var _prone_cs: CollisionShape3D
static var _shape_stand: CapsuleShape3D
static var _shape_lay: CapsuleShape3D
func _make_hitbody() -> void:
	_hitbody = HitBody.new(); (_hitbody as Object).set("zombie", self)
	_hitbody.collision_layer = 2; _hitbody.collision_mask = 0
	if _shape_stand == null:                                              # one shared shape per kind: hundreds of zombies must not each own a resource
		_shape_stand = CapsuleShape3D.new(); _shape_stand.radius = 0.5; _shape_stand.height = 2.0
		_shape_lay = CapsuleShape3D.new(); _shape_lay.radius = 0.45; _shape_lay.height = 2.0
	var cs := CollisionShape3D.new()
	cs.shape = _shape_stand; cs.position.y = -0.1; _hitbody.add_child(cs); add_child(_hitbody)
	_hitbody.position.y = 1.0                                              # the body's origin is at chest height: melee (and aim) code measures to a body's position
	_stand_cs = cs                                                        # a second, lying-down shape is switched on while it crawls or is knocked down
	_prone_cs = CollisionShape3D.new()
	_prone_cs.shape = _shape_lay; _prone_cs.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, -0.7, -0.3)); _prone_cs.disabled = true
	_hitbody.add_child(_prone_cs)

func _set_prone(on: bool) -> void:
	_stand_cs.set_deferred("disabled", on); _prone_cs.set_deferred("disabled", not on)

# Hit areas: one row per capsule in stats.zone_parts, each on its own bone, so they follow the animation.
# They are plain data (no physics bodies, which cost a lot when 50 zombies move 15 each every frame):
# the zombie's one body catches the shot, and zone_at() then finds the capsule the bullet really went through.
func _make_zones() -> void:
	for row: Array in stats.zone_parts:
		var bone := skeleton.find_bone(row[1] as String)
		if bone < 0: continue
		var rest := skeleton.get_bone_global_rest(bone)
		var tip := skeleton.find_bone(row[2] as String)
		var tip_rest: Vector3 = skeleton.get_bone_global_rest(tip).origin if tip >= 0 else rest.origin + (row[4] as Vector3)
		zones.append({"zone": StringName(row[0] as String), "bone": bone, "tip": tip, "off": rest.affine_inverse() * tip_rest, "r": row[3] as float, "on": true})

# Bone poses only include the posture and IK while the skeleton is updating, so the capsule ends are taken
# from the skeleton_updated signal (every `zone_stride` updates: far zombies refresh less often).
var zone_stride: int = 1
var _zc: int = 0
func _cache_zones() -> void:
	_zc += 1
	if _zc % zone_stride != 0 or dead: return
	var xf := skeleton.global_transform
	for z: Dictionary in zones:
		if not (z["on"] as bool): continue
		var pb := skeleton.get_bone_global_pose(z["bone"] as int)
		z["a"] = xf * pb.origin
		z["b"] = xf * (skeleton.get_bone_global_pose(z["tip"] as int).origin if (z["tip"] as int) >= 0 else pb * (z["off"] as Vector3))

# The zone a bullet went through: the live capsule the ray (at pos, travelling along dir) passes closest to.
func zone_at(pos: Vector3, dir: Vector3) -> StringName:
	var d := dir.normalized() if dir.length() > 0.01 else Vector3.ZERO
	var best := &"torso"; var best_gap := 1e9
	var o := pos - d * 0.7
	for z: Dictionary in zones:
		if not (z["on"] as bool): continue
		if not z.has("a"): continue
		var a := z["a"] as Vector3; var b := z["b"] as Vector3
		var gap: float
		if d == Vector3.ZERO: gap = (Geometry3D.get_closest_point_to_segment(pos, a, b) - pos).length() - (z["r"] as float)
		else:
			var c := Geometry3D.get_closest_points_between_segments(o, o + d * 1.6, a, b)
			gap = c[0].distance_to(c[1]) - (z["r"] as float)
		if gap < best_gap: best_gap = gap; best = z["zone"] as StringName
	return best

# Shots arrive here (the weapon hits the zombie's body, on layer 2). pos/dir: where it landed and which way it went.
func hit(dmg: float, head: bool = false, pos: Vector3 = Vector3.INF, dir: Vector3 = Vector3.ZERO) -> void:
	if pos == Vector3.INF: hit_zone(&"head" if head else &"torso", dmg); return
	hit_zone(zone_at(pos, dir), dmg, pos, dir)

# Melee and any other non-gun hit. dir: the way the blow travels (from the attacker). knockback: metres per second shoved along dir
# (above stats.melee_knockdown it also knocks the zombie down). source: the attacker (it becomes noisy: nearby zombies notice).
# pos: where it landed (optional; without it the blow hits the torso). Health, flinch, stagger, limb loss and death are the same as for bullets.
func take_hit(damage: float, dir: Vector3, knockback: float = 0.0, source: Object = null, pos: Vector3 = Vector3.INF) -> void:
	if dead: return
	var d := Vector3(dir.x, 0.0, dir.z).normalized()
	var at := pos if pos != Vector3.INF else global_position + Vector3(0, 1.2, 0)
	var z := zone_at(at, dir) if pos != Vector3.INF else &"torso"
	if knockback >= stats.melee_knockdown and _kd == 0 and not crawling: _burst += stats.knockdown          # a big shove: down he goes (counted before the hit so its reaction knocks down)
	hit_zone(z, damage, at, dir)
	if dead: return
	velocity += d * knockback
	if source is Node3D:                                                       # the attacker is now a target and a noise
		Horde.of(main).noise("melee", (source as Node3D).global_position, source)
		if tgt == null and state != &"chase" and state != &"attack": state = &"chase"; tgt = source as Node3D; goal = tgt.global_position

# zone: "head", "torso", "arm_l", "arm_r", "leg_l", "leg_r". pos/dir: where the shot landed and its direction.
func hit_zone(zone: StringName, dmg: float, pos: Vector3 = Vector3.INF, dir: Vector3 = Vector3.ZERO) -> void:
	if dead: return
	var kind := String(zone).get_slice("_", 0)
	var d := dmg * (stats.zone_mult.get(kind, 1.0) as float)
	if stats.gore > 0.0:                                                   # blood scales with the damage done
		if pos == Vector3.INF: pos = global_position + Vector3(0, 1.2, 0)
		var gore := Gore.of(main); var feet := global_position
		gore.call("spray", pos, dir.normalized(), d * stats.gore, feet.y)
		if d >= 1.0: gore.call("pool", Vector3(pos.x, feet.y, pos.z) + dir.normalized() * 0.4, stats.pool_hit * minf(d, 5.0) * stats.gore)
	_shot_dir = Vector3(dir.x, 0.0, dir.z).normalized()
	last_zone = zone; zone_dmg[zone] = (zone_dmg.get(zone, 0.0) as float) + d
	hp -= d
	if hp > 0.0: say("hit")
	if hp <= 0.0:
		if kind == "head" and randf() < stats.head_pop: _sever(zone, kind, dir)
		die(); return
	if stats.sever.has(kind) and (zone_dmg[zone] as float) >= (stats.sever[kind] as float): _sever(zone, kind, dir)
	_react(zone, kind, d, dir)

# Takes a limb off: hides it from its cut bone down, switches off its hit areas, throws a piece and gore.
func _sever(zone: StringName, kind: String, dir: Vector3) -> void:
	if severed.has(zone): return
	var suffix := "_" + String(zone).get_slice("_", 1).to_upper() if String(zone).contains("_") else ""
	var bone := skeleton.find_bone((stats.sever_bone[kind] as String) + suffix)
	if bone < 0: return
	severed.append(zone); cutter.cut.append(bone)
	var length := 0.0; var radius := 0.06
	for z: Dictionary in zones:
		var b := z["bone"] as int
		while b >= 0 and b != bone: b = skeleton.get_bone_parent(b)
		if b == bone and (z["on"] as bool):                               # this hit area is on the lost part
			z["on"] = false
			var seg := (z["off"] as Vector3).length() if (z["tip"] as int) < 0 else (skeleton.get_bone_global_rest(z["tip"] as int).origin - skeleton.get_bone_global_rest(z["bone"] as int).origin).length()
			length += seg + (z["r"] as float); radius = maxf(radius, z["r"] as float)
	var at := skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
	dir.y = 0.0; dir = dir.normalized()
	var gore := Gore.of(main)
	gore.call("chunks", at, dir, 6, 3.0, 0.5, global_position.y)
	var size := genes.get("size", 1.0) as float
	if kind == "head":
		gore.call("chunks", at + Vector3(0, 0.1, 0), Vector3.UP, 8, 3.5, 0.6, global_position.y)
		gore.call("limb", at + Vector3(0, 0.1, 0), dir * 1.5 + Vector3(randf_range(-1, 1), 3.5, randf_range(-1, 1)), 0.3, 0.13, global_position.y, "head", size)
	else: gore.call("limb", at, dir * 2.0 + Vector3(randf_range(-1, 1), 3.0, randf_range(-1, 1)), length, radius, global_position.y, kind, size)
	if stats.gore > 0.0: gore.call("pool", Vector3(at.x, global_position.y, at.z), stats.pool_sever * stats.gore)
	if kind == "arm":
		if zone == &"arm_r": arms.right_target = null
		else: arms.left_target = null

# What a hit does besides damage: shove and turn away from the shot, lose an arm's reach, limp, drop to a crawl.
func _react(zone: StringName, kind: String, d: float, dir: Vector3) -> void:
	dir.y = 0.0
	if dir.length() < 0.01 and tgt != null and is_instance_valid(tgt):     # no direction given: assume the target shot
		dir = global_position - tgt.global_position; dir.y = 0.0
	dir = dir.normalized()
	velocity += dir * stats.knockback * d
	var fwd := -global_basis.z; var side := global_basis.x.dot(dir)       # side > 0: pushed to its right
	var twist := 0.5 if kind == "arm" else 0.25
	if String(zone).ends_with("_l"): rotation.y -= twist                 # the hit side is thrown back
	elif String(zone).ends_with("_r"): rotation.y += twist
	else: rotation.y -= side * twist
	_stagger = (stats.stagger.get(kind, 0.4) as float) * (1.0 - _special("resist", 0.0))
	if state == &"attack": state = &"chase"                                # a hit breaks its swing
	elif state != &"chase": hear(global_position - dir * 12.0, 1e9)       # shot from somewhere that way: go and look
	var total := zone_dmg[zone] as float
	if kind == "arm" and total >= stats.arm_break:
		if zone == &"arm_r": arms.right_target = null
		else: arms.left_target = null
	if kind == "leg":
		_limp = maxf(_limp, clampf(total / stats.leg_break, 0.0, 1.0))
		if total >= stats.leg_break and not crawling: _drop(); return
	_kick_parts(zone, kind, d, dir)
	if crawling or _kd > 0: return                                        # already down: no standing flinch clip
	arms.active = false
	_burst += d
	if _burst >= stats.knockdown:                                         # thrown on its back; gets up again
		say("knockdown"); _set_prone(true); _kd = 1; _kd_t = 0.7; pose.influence = 0.0; model.rotation.x = 0.0; model.rotation.z = 0.0
		anim.play("KnockDown_Begin", 0.08); anim.speed_scale = 1.0; return
	var heavy := d >= stats.heavy_hit                                     # a big hit staggers, a small one flinches
	if heavy: _stagger *= 1.5
	var clip := "Hit_%s_%s" % [_side(dir), "Stagger" if heavy else "React"]
	if not heavy and kind == "arm": clip = "Hit_Shoulder_%s_React" % String(zone).get_slice("_", 1).to_upper()
	elif not heavy and kind == "head": clip = "Hit_Head_%s_React" % _side(dir)
	var big := _heavy_clip(kind, _side(dir)) if heavy and stats.big_hit_clips else ""
	if big != "":                                                         # a heavy body blow from the front or a side: the big Actions reaction (Animation's zombie clips)
		var secs := Actions.play(self, big); anim.speed_scale = 1.4; _stagger = maxf(_stagger, minf(secs / 1.4, stats.hit_stagger_max))
		pose.influence = stats.hit_pose_share; return                     # the hunch steps back so the reaction can be read
	anim.play(clip, 0.08); anim.speed_scale = 1.4

# The Actions key of the big reaction for a heavy hit, "" if this hit keeps the older clips (or the library lacks the clip).
func _heavy_clip(kind: String, side: String) -> String:
	var key := {"F": "zombie_hit_gut", "L": "zombie_hit_left", "R": "zombie_hit_right"}.get(side, "") as String
	if kind != "torso" or key == "" or not anim.has_animation((Actions.T[key] as Dictionary)["clip"] as String): return ""
	return key

# The Actions key of the death clip for a killing shot: side F/B/R/L as the clips name it; "" = keep the older clips (from the left, or the clip is missing).
func _death_key(from: String, head: bool) -> String:
	var key := ({"F": "zombie_death_head_front", "B": "zombie_death_head_back"} if head else {"F": "zombie_death_front", "B": "zombie_death_back", "R": "zombie_death_right"}).get(from, "") as String
	if key == "" or not anim.has_animation((Actions.T[key] as Dictionary)["clip"] as String): return ""
	return key

# Which side a shot travelling along dir came from, as the clips name it: F front, B behind, L left, R right.
func _side(dir: Vector3) -> String:
	var f := (-global_basis.z).dot(dir); var r := global_basis.x.dot(dir)
	if absf(f) >= absf(r): return "B" if f > 0.0 else "F"
	return "L" if r > 0.0 else "R"

# Bone springs on top of the clips: the hit part moves the way the bullet travelled, then settles.
func _kick_parts(zone: StringName, kind: String, d: float, dir: Vector3) -> void:
	var l := global_basis.inverse() * dir                                # shot direction in the body's space...
	var sd := Vector3(-l.x, 0.0, -l.z).normalized()                      # ...and in the skeleton's (it faces +Z)
	match kind:
		"head": pose.kick(&"head", sd + Vector3(0, 0.25, 0), minf(d * stats.kick_head, stats.hit_kick_max)); pose.kick(&"trunk", sd, minf(d * stats.kick_trunk, 0.5))
		"torso": pose.kick(&"trunk", sd, minf(d * stats.kick_trunk * 2.0, 0.8)); pose.kick(&"head", sd, minf(d * stats.kick_head * 0.4, 0.6))
		"arm": pose.kick(&"arm_l" if String(zone).ends_with("_l") else &"arm_r", sd + Vector3(0, 0.6, 0), minf(d * stats.kick_arm, stats.hit_kick_max * 2.0))
		"leg": pose.kick_dip(minf(d * stats.kick_dip, 0.35)); pose.kick(&"trunk", sd, minf(d * stats.kick_trunk, 0.5))

func _drop() -> void:
	crawling = true; _kd = 0; _set_prone(true); arms.active = false; model.rotation.x = 0.0; model.rotation.z = 0.0; pose.influence = 0.0
	anim.play("Death_F_01", 0.1); anim.speed_scale = 1.3                  # falls on its face and stays in that pose
	_stagger = anim.current_animation_length / 1.3 + 0.3

func die() -> void:
	say("death")
	var burst := _special("burst", 0.0)
	if burst > 0.0:                                                       # a blobber bursts: a big gore pool and a noise the others hear
		Gore.of(main).call("pool", global_position, burst)
		Horde.of(main).noise(String(stats.mutants[String(genes["mutant"])].get("burst_noise", "glass")), global_position, self)
	dead = true; collision_layer = 0; collision_mask = 1; arms.active = false; _hitbody.collision_layer = 0
	model.rotation.x = 0.0; model.rotation.z = 0.0; pose.influence = 0.0
	var fall := -global_basis.z * 1.0                                     # where the chest ends up: a crawler lies ahead of its feet
	if _kd == 1 or _kd == 2:                                              # already on its back: stays there
		anim.pause(); fall = global_basis.z * 0.4
	elif not crawling:                                                    # a crawler is already on the ground
		var from := _side(_shot_dir) if _shot_dir.length() > 0.01 else ("F" if randf() < 0.5 else "B")
		var clip: String = {"F": "Death_B_01", "B": "Death_F_01", "L": "Death_L_01", "R": "Death_R_01"}[from]   # falls away from the shot
		if String(last_zone) == "head" and from != "B": clip = "Death_Head_" + from
		elif from == "F" and randf() < 0.5: clip = "Death_Stomach_F"
		elif from == "B" and randf() < 0.3: clip = "Death_Spine_B"
		var key := _death_key(from, String(last_zone) == "head")
		if key != "": clip = (Actions.T[key] as Dictionary)["clip"] as String    # Animation's zombie deaths, by shot direction and zone (from the left: the older clip)
		anim.play(clip, 0.1); anim.speed_scale = 1.0
		var lies := DEATH_LIES[clip] as Vector2
		fall = global_basis * Vector3(-lies.x, 0.0, -lies.y)
	if stats.gore > 0.0: Gore.of(main).call("pool", global_position + fall, stats.pool_death * stats.gore)
	get_tree().create_timer(30.0).timeout.connect(queue_free)

# --- senses -------------------------------------------------------------------
func _can_see(t: Node3D) -> bool:
	var d := t.global_position - global_position
	var dist := d.length()
	var horde := Horde.of(main)
	var dk := horde.darkness() as float
	var mult := lerpf(stats.sight_day, stats.sight_night * (genes["night"] as float), dk)    # the dark cuts sight; the night gene copes better
	if dk > 0.0: mult = maxf(mult, lerpf(mult, stats.lit_sight, horde.light_at(t.global_position) as float))   # a lit target is seen from further
	var vis: Variant = t.get("visibility_mult")                         # stealth stance: a sneaking target is harder to see (squad / RTS units expose this)
	if vis != null: mult *= clampf(vis as float, 0.05, 3.0)
	if main.has_meta("fog_visibility"): mult = minf(mult, maxf((main.get_meta("fog_visibility") as float) * 1.3 / maxf(stats.sight_range, 1.0), 0.2))    # street fog: it cannot notice what it cannot see
	if dist > stats.sight_range * (genes["sight"] as float) * mult: return false
	d.y = 0.0
	if dist > stats.feel_range and (-global_basis.z).dot(d.normalized()) < cos(deg_to_rad(stats.sight_fov * 0.5)): return false
	var eye := global_position + Vector3(0, 0.4 if crawling else 1.6, 0)
	var q := PhysicsRayQueryParameters3D.create(eye, t.global_position + Vector3(0, 1.3, 0), 1)     # walls block sight
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

# A noise at `at` that carries `radius` metres: go and look, unless already busy with prey.
func hear(at: Vector3, radius: float) -> void:
	if dead or state == &"chase" or state == &"attack": return
	var dist := global_position.distance_to(at)
	if dist > radius * (genes["hearing"] as float): return
	if last_known_age < stats.noise_memory and radius < _heard_loud: return    # keeps the loudest of the last few seconds
	_heard_loud = radius
	goal = at + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * minf(dist * 0.12, 5.0)    # far noises are placed roughly
	last_known = goal; last_known_age = 0.0
	state = &"search"; _lost = 0.0; _travel = 0.0

func _look_around() -> void:
	var cand := main.call("nearest_target", global_position) as Node3D
	if cand == null: tgt = null; return
	if _can_see(cand):
		tgt = cand; goal = cand.global_position; last_known = goal; last_known_age = 0.0; _heard_loud = 0.0; _lost = 0.0
		if state != &"chase" and state != &"attack":
			state = &"chase"
			say("runner" if runner else "moan")
			var sc := _special("scream", 0.0)
			if sc > 0.0 and not _screamed and not crawling and _kd == 0:       # specials scream once when they first sight prey (triggered action)
				_screamed = true; _stagger = maxf(Actions.play(self, "zombie_scream"), sc); say("runner")
			Horde.of(main).alert(global_position, stats.alert_radius * _special("alert", 1.0))       # its moan stirs up the ones nearby (the horde manager spreads it)
	elif state == &"chase":
		goal = last_known; state = &"search"; _lost = 0.0; _travel = 0.0     # lost sight: go to where it last saw them

# Attacker limit (stats.max_attackers per target): a zombie near its prey keeps a slot alive by asking every frame; slots idle for 1 s are free.
static var _slots := {}                                                 # target instance id -> {zombie instance id -> last time it asked}
func _claim_slot() -> bool:
	if tgt == null or not is_instance_valid(tgt): return true
	var now := Time.get_ticks_msec() * 0.001
	var tid := tgt.get_instance_id(); var me := get_instance_id()
	var m: Dictionary = _slots.get(tid, {})
	if m.has(me) or m.size() < stats.max_attackers:
		m[me] = now; _slots[tid] = m; return true
	for k: int in m.keys():                                              # take over a slot nobody has used for a second
		if now - (m[k] as float) > 1.0 or not is_instance_valid(instance_from_id(k)):
			m.erase(k); m[me] = now; return true
	return false

# Barriers (fences, walls, low cover): a hunter stuck against one for stats.climb_after seconds measures it with rays. Up to stats.vault_max high it
# hops over (Actions zombie_vault), up to stats.climb_max it climbs (zombie_climb); taller stops it. The jump itself is a scripted hop along a line.
var _climb_t: float = 0.0
var _climb_len: float = 1.0
var _climb_from: Vector3
var _climb_last: Vector3                     # where the hop last put it (a move by anything else cancels the hop)
var _climb_to: Vector3
var _climb_arc: float = 0.0
var _blocked_t: float = 0.0
func _try_climb(dir: Vector3) -> void:
	_blocked_t = 0.0
	dir.y = 0.0
	if dir.length() < 0.1: return
	dir = dir.normalized()
	var sp := get_world_3d().direct_space_state
	var base := global_position
	var top := -1.0                                                      # height of the barrier: the lowest ray height that passes clear
	var steps := _steps_near(base)                                       # zombies standing as steps here lift the height a climber can manage
	for h: float in [0.5, 0.9, 1.3, 1.7, 2.1, 2.5, 2.9, 3.3, 3.7]:
		var q := PhysicsRayQueryParameters3D.create(base + Vector3(0, h, 0), base + Vector3(0, h, 0) + dir * 1.1, 1, [get_rid()])
		if sp.intersect_ray(q).is_empty(): top = h; break
	if top < 0.0 or top > stats.climb_max + steps * stats.pile_step:
		_join_pile(base)                                                 # too tall alone: it is one of the crowd stuck here
		return
	var tall := top > stats.vault_max
	var depth := 0.0                                                     # thickness: find where the ground is free again, up to 2.5 m
	var land := Vector3.ZERO
	for dd: float in [1.2, 1.6, 2.0, 2.5]:
		var from := base + dir * dd + Vector3(0, top + 1.5, 0)
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -(top + 3.0), 0), 1, [get_rid()])
		var r := sp.intersect_ray(q)
		if not r.is_empty() and absf((r.position as Vector3).y - base.y) < 0.6 and not test_move(Transform3D(global_basis, r.position + Vector3(0, 0.1, 0)), Vector3(0, 0.01, 0)):
			land = r.position; depth = dd; break
	if depth == 0.0: return
	var secs := Actions.play(self, "zombie_climb" if tall else "zombie_vault")
	_climb_len = maxf(secs, 0.5); _climb_t = _climb_len; _climb_from = base; _climb_last = global_position; _climb_to = land + Vector3(0, 0.05, 0); _climb_arc = top * 0.9 + 0.15
	rotation.y = atan2(-dir.x, -dir.z)

# Pile-up at a barrier (data: stats.pile_min / pile_steps / pile_step): zombies stuck at a barrier that is too tall register here. When pile_min of them
# are within 2.5 m, the first pile_steps of them (lowest id) become steps (they stand bowed for pile_hold seconds, a flag, no physics); each step adds
# pile_step metres to what the others can climb. The pile dissolves when the holds run out.
static var _pile := {}                                                  # zombie instance id -> [position, time stuck, step until]
func _steps_near(at: Vector3) -> int:
	var now := Time.get_ticks_msec() * 0.001; var n := 0
	for k: int in _pile.keys():
		var r := _pile[k] as Array
		if (r[2] as float) > now and (r[0] as Vector3).distance_to(at) < 3.0 and is_instance_valid(instance_from_id(k)): n += 1
	return n
func _join_pile(at: Vector3) -> void:
	var now := Time.get_ticks_msec() * 0.001
	_pile[get_instance_id()] = [at, now, (_pile.get(get_instance_id(), [0, 0, 0.0]) as Array)[2]]
	var near: Array = []
	for k: int in _pile.keys():
		var r := _pile[k] as Array
		if (now - (r[1] as float) > 4.0 and (r[2] as float) < now) or not is_instance_valid(instance_from_id(k)): _pile.erase(k); continue
		if (r[0] as Vector3).distance_to(at) < 2.5: near.append(k)
	if near.size() < stats.pile_min: return
	near.sort()
	for i in mini(stats.pile_steps, near.size()):
		var z := instance_from_id(near[i] as int) as Node3D
		if (_pile[near[i]] as Array)[2] as float < now:
			(_pile[near[i]] as Array)[2] = now + stats.pile_hold
			z.set("_stagger", stats.pile_hold)                           # a step stands still, bowed

# The horde surge (docs/design-horde-snowball.md): a member of a horde that has locked on (the record of this actor, sim/zombie_sim.gd) runs at
# the player with the rest, even before it sees him. Read only; when the horde disbands it gives up like any searcher.
func _check_surge() -> void:
	_surging = false
	if dead or not has_meta("rec"): return
	var sim := get_tree().get_first_node_in_group("zombie_sim")
	if sim == null: return
	var rec := get_meta("rec") as int
	var hid := ((sim.get("r") as Object).get("horde") as PackedInt32Array)[rec]
	var hordes := sim.get("hordes") as Dictionary
	if hid == 0 or not hordes.has(hid) or (hordes[hid] as Dictionary).get("state", "") != "chase": return
	_surging = true
	if state != &"chase" and state != &"attack":
		var p := main.get("player") as Node3D
		goal = p.global_position; state = &"search"; _lost = 0.0; _travel = 0.0

# Height above the straight line at share k of a hop: a flat-topped arc (square root of a sine), so the feet clear the barrier on the way up and down.
static func hop_height(k: float, arc: float) -> float:
	return sqrt(maxf(sin(clampf(k, 0.0, 1.0) * PI), 0.0)) * arc

# Where round its prey this zombie heads when close: attackers share the circle evenly (max_attackers places), the queue spreads on a wider one.
func _ring_place(reach: float) -> Vector3:
	var m: Dictionary = _slots.get(tgt.get_instance_id(), {})
	var ids := m.keys(); ids.sort()
	var i := ids.find(get_instance_id())
	var a := TAU * (float(i) / maxf(ids.size(), 1.0)) if i >= 0 else TAU * fposmod(float(get_instance_id()) * 0.618034, 1.0)
	var rad := maxf(stats.keep_off + 0.1, reach * 0.9) if i >= 0 else reach * 1.8
	return tgt.global_position + Vector3(cos(a), 0, sin(a)) * rad

func _wander() -> void:
	var a := randf() * TAU
	goal = global_position + Vector3(cos(a), 0, sin(a)) * randf_range(2.0, stats.wander_radius)
	if _panic <= 0.0 and randf() < stats.signal_pull:                    # drift toward the loudest noise lately (signal_grid.gd), a stroll's length at a time
		var loud := SignalGrid.strongest(global_position, stats.signal_reach, stats.signal_min, stats.signal_halflife)
		if loud != Vector3.INF:
			var to := loud - global_position; to.y = 0.0
			goal = global_position + to.limit_length(stats.wander_radius)
	state = &"wander"; _timer = 8.0

func _rest() -> void:
	state = &"idle"; tgt = null; _timer = randf_range(stats.wander_pause.x, stats.wander_pause.y)

# --- every physics frame ----------------------------------------------------------
func _physics_process(dt: float) -> void:
	if lod > 1:                                                           # far zombies think and move at a lower rate
		_ptick += 1
		var every := 2 if lod == 2 else 6                               # mid: 30 Hz; far or off screen: 10 Hz
		if _ptick % every != 0: return
		dt *= every
	if _climb_t > 0.0 and global_position.distance_to(_climb_last) > 1.5: _climb_t = 0.0      # something else moved it mid-hop (a teleport): the hop is off, never carry it back
	if _climb_t > 0.0:                                                    # hopping or climbing over a barrier: a hop along the line, no physics
		_climb_t -= dt
		var k := 1.0 - maxf(_climb_t, 0.0) / _climb_len
		global_position = _climb_from.lerp(_climb_to, k) + Vector3(0, hop_height(k, _climb_arc), 0)
		_climb_last = global_position
		if _climb_t <= 0.0: velocity = Vector3.ZERO; _blocked_t = 0.0
		return
	apply_gravity(dt)
	if dead:
		velocity.x = 0.0; velocity.z = 0.0; move_and_slide(); return
	_sway += dt
	last_known_age += dt
	if _burn > 0.0:                                                       # alight: it takes burn damage and runs about in a panic
		_burn -= dt; hp -= stats.burn_dps * dt; _panic -= dt
		if hp <= 0.0 and not dead: last_zone = &"torso"; die(); return
		if _burn <= 0.0: _panic = 0.0
	var pull := sin(_sway * 3.0)                                          # crawl stroke: right arm, then left
	var hunting := state == &"chase" or state == &"attack"
	_voice_t -= dt                                                        # groans now and then; more often while hunting
	if _voice_t <= 0.0:
		_voice_t = randf_range(3.0, 8.0) if hunting else randf_range(5.0, 14.0)
		say("chase" if hunting else "idle")
	var swing := 0.0                                                      # attack: -1 arms drawn back .. +1 thrown forward
	if state == &"attack": swing = -1.0 if _wind > 0.0 else 1.0
	if crawling:
		var chest := global_transform.affine_inverse() * (skeleton.global_transform * skeleton.get_bone_global_pose(_neck).origin)
		if arms.right_target != null: (arms.right_target as Node3D).position = Vector3(chest.x + 0.22, 0.08, chest.z - 0.45 - 0.2 * pull)
		if arms.left_target != null: (arms.left_target as Node3D).position = Vector3(chest.x - 0.22, 0.08, chest.z - 0.45 + 0.2 * pull)
	else:
		var k := clampf(dt * 14.0, 0.0, 1.0)
		if arms.right_target != null:
			var r := arms.right_target as Node3D
			r.position = r.position.lerp(Vector3(0.2, 1.28 + sin(_sway * 2.1) * 0.06 - swing * 0.2, -0.5 - swing * 0.28), k)
		if arms.left_target != null:
			var l := arms.left_target as Node3D
			l.position = l.position.lerp(Vector3(-0.2, 1.22 + sin(_sway * 1.7 + 1.0) * 0.06 - swing * 0.2, -0.5 - swing * 0.28), k)
	# arms hang while it stands around, come up when it has prey (always used when crawling)
	arms.active = _stagger <= 0.0
	var swiping := state == &"attack" and not crawling                    # the swipe clip moves the arms itself
	arms.influence = move_toward(arms.influence, 1.0 if ((hunting and not swiping) or crawling) else 0.0, dt * (8.0 if swiping else 3.0))
	_burst = maxf(0.0, _burst - dt * 6.0)
	if _kd > 0:                                                           # knocked down: fall, lie, get up
		_stagger = 0.2; _kd_t -= dt
		if _kd_t <= 0.0:
			_kd += 1
			if _kd == 2: anim.play("KnockDown_Loop", 0.1); _kd_t = stats.knock_time
			elif _kd == 3: say("getup"); anim.play("KnockDown_End", 0.1); anim.speed_scale = 1.3; _kd_t = 2.03 / 1.3
			else: _kd = 0; pose.influence = 1.0; _set_prone(false)
	var v := Vector3.ZERO
	var pace := 0.0
	if _stagger > 0.0:
		_stagger -= dt
	else:
		if pose.influence < 1.0 and _kd == 0 and not crawling: pose.influence = move_toward(pose.influence, 1.0, dt * 3.0)
		if _panic > 0.0 and (state != &"wander" or _timer <= 0.0 or is_on_wall()): _wander(); _timer = 1.0; tgt = null     # panic: a new random dash every second
		_think -= dt
		if _think <= 0.0:
			_think = (0.3 + randf() * 0.2) * (1.0 if lod < 2 else (2.0 if lod == 2 else 3.0))
			_look_around(); _check_surge()
		if tgt != null and (not is_instance_valid(tgt) or (tgt.get("dead") as bool)):
			if is_instance_valid(tgt) and not crawling and _kd == 0 and global_position.distance_to(tgt.global_position) < stats.attack_range * 1.6:
				_stagger = Actions.play(self, "zombie_bite")                  # its prey is down: it feeds (triggered action)
			if state == &"chase" or state == &"attack": _rest()
			else: tgt = null                                                 # already off after a noise: forget the dead prey, keep searching
		hunting = tgt != null and (state == &"chase" or state == &"attack")
		if not hunting and (state == &"chase" or state == &"attack"): _rest()
		var top := stats.runner_speed if runner and hunting else speed
		if _surging: top = maxf(top, stats.surge_speed * (genes["speed"] as float))
		top *= 1.0 - _limp * stats.limp_slow
		var reach := stats.attack_range
		if crawling:
			top = stats.crawl_speed * (0.3 + 0.7 * absf(pull)); reach += stats.crawl_reach     # moves in pulls
		if hunting: goal = tgt.global_position
		var d := goal - global_position; d.y = 0.0
		var dist := d.length()
		match state:
			&"idle":
				_timer -= dt
				if _timer <= 0.0: _wander()
			&"wander":
				_timer -= dt; pace = top * (stats.wander_pace if _panic <= 0.0 else stats.panic_pace)
				if dist < 0.5 or _timer <= 0.0 or (is_on_wall() and _timer < 7.0): _rest()
			&"search":
				if dist > 0.8:                                                  # walking to the spot
					_travel += dt; pace = top * 0.85
					if _travel > stats.search_travel: _rest()
				else:                                                           # there: look around for a few seconds, then give up
					_lost += dt; rotation.y += sin(_lost * 2.2) * dt * 1.6
					if _lost > stats.search_look: _rest()
			&"chase":
				pace = top
				if dist <= reach * 1.4 and not _claim_slot():                    # the front ring is full: it shuffles in behind the others and waits for a free place
					pace = top * 0.45; face(d, dt, 4.0)                          # it walks to its own place on the wider circle instead of piling up on one spot
				elif dist <= reach:
					state = &"attack"; _wind = stats.attack_windup; _struck = false; say("attack")
					if not crawling:
						var ac := _variant(["Attack_LightCombo01A", "Zombie_Attack"]); anim.play(ac, 0.1); anim.speed_scale = anim.get_animation(ac).length / maxf(stats.attack_interval, 0.3)
			&"attack":
				_claim_slot(); _wind -= dt
				if _wind <= 0.0 and not _struck:
					_struck = true
					if dist <= reach * 1.3:
						var hit_dmg := stats.attack_damage * (genes["strength"] as float)
						var fin: Variant = tgt.get("hp")
						if tgt != main.get("player") and randf() < stats.infect_chance: Infection.of(main).infect(tgt)     # infected first: if this blow kills, the infection timer (not the cause-of-death roll) decides
						tgt.call("damage", hit_dmg, tgt.global_position - global_position)        # stepping back in time dodges it
						if fin != null and (fin as float) <= hit_dmg and not crawling and _kd == 0:       # the killing blow: it goes for the neck (triggered action)
							_stagger = Actions.play(self, "zombie_neck_bite")
				if _wind <= stats.attack_windup - stats.attack_interval: state = &"chase"
		var step := 1.0                                                     # uneven gait: one quick step, one slow drag
		if pace > 0.0 and not crawling and anim.current_animation_length > 0.0:
			var ph := anim.current_animation_position / anim.current_animation_length * TAU
			step = 1.0 + _gait * sin(ph); pose.lurch = sin(ph) * stats.lurch
			var si := int(ph / PI)                                          # two foot-falls per walk cycle
			if si != _step_i:
				_step_i = si
				if lod <= 1: say("step_run" if pace > 2.4 else "step_shuffle")
		else: pose.lurch = lerpf(pose.lurch, 0.0, clampf(dt * 5.0, 0.0, 1.0))
		if pace > 0.0 and dist > 0.05:
			var heading := d                                                # walk the navmesh path round walls; straight in when close
			if hunting and not crawling and dist < reach * 2.5: heading = _ring_place(reach) - global_position; heading.y = 0.0
			_way_t -= dt
			if dist > reach * 2.0:
				if _way_t <= 0.0:
					_way_t = 0.35 + randf() * 0.15
					_way = main.level.next_point(global_position, goal)
				var w := _way - global_position; w.y = 0.0
				if w.length() > 0.2 and _way != Vector3.ZERO: heading = w
			else: _way = Vector3.ZERO
			v = heading.normalized() * pace * step; face(heading, dt, 2.0 if crawling else 4.0)
		elif state == &"attack": face(d, dt, 8.0)
		if not crawling:
			if v.length() > 0.1:
				if pace > 2.4:
					var rc := _variant(["Run_F", "Zombie_Run", "Run_F"]); play(rc, clampf(pace * step / _cspeed(rc, stats.run_clip_speed), 0.5, 1.6))     # fast but never a blur
				else:
					var wc := _variant(["Walk_F", "Zombie_Walk", "Zombie_Walk", "Walk_F"]); play(wc, pace * step / _cspeed(wc, stats.walk_clip_speed))
			elif state == &"idle" and not crawling and _kd == 0 and lod <= 2: _idle_variation(dt)   # standing around: now and then a different idle
			elif state != &"attack": _idle_dir.cancel(); play(_idle_base())          # the swipe clip plays through an attack
			model.rotation.z = sin(_sway * 4.0) * 0.12 * _limp if v.length() > 0.1 else 0.0   # limp: lurches side to side
			model.rotation.x = lerpf(model.rotation.x, -0.05 - (0.25 if swing > 0.0 else 0.0), clampf(dt * 12.0, 0.0, 1.0))   # lunges into the hit
	if state == &"attack" and tgt != null and not crawling and _stagger <= 0.0:      # while swinging it edges to its own place on the circle
		var go := _ring_place(stats.attack_range) - global_position; go.y = 0.0
		if go.length() > 0.2: v = go.normalized() * minf(go.length() * 2.0, 1.2)
	if hunting and tgt != null and not crawling:                          # never inside its prey: it backs off to keep_off
		var off := global_position - tgt.global_position; off.y = 0.0
		if off.length() < stats.keep_off: v = (off.normalized() if off.length() > 0.05 else global_basis.z) * 1.2
	if not _solid and not dead: v += crowd_push * stats.crowd_push       # a far zombie does not collide: steer away from its neighbours instead
	velocity.x = lerpf(velocity.x, v.x, 0.2); velocity.z = lerpf(velocity.z, v.z, 0.2)
	if lod < 3: step_up(dt)                                               # far zombies skip the curb hop (3 physics queries)
	_blocked_t = _blocked_t + dt if (pace > 0.0 and not crawling and (hunting or _surging) and is_on_wall()) else 0.0
	if _blocked_t > stats.climb_after and _kd == 0 and not dead and lod < 3: _try_climb(goal - global_position)
	move_and_slide()
