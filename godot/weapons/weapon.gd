extends Node3D
# A held gun: model by art key, hand targets, muzzle, firing, ammo and the reload motion.
# Space: forward -Z, up +Y. The owner parents it to its aim pivot and sets `hold`.
const Art := preload("res://core/art.gd")
const WeaponStats := preload("res://weapons/weapon_stats.gd")
const Recoil := preload("res://weapons/recoil.gd")
const Attachment := preload("res://weapons/attachment.gd")
const Loadout := preload("res://weapons/loadout.gd")
const AmmoTable := preload("res://weapons/ammo_table.gd")
const GameMode := preload("res://ui/game_mode.gd")      # creative mode: unlimited ammo
const ItemDefs := preload("res://ui/items.gd")
const Horde := preload("res://enemies/horde.gd")
const LOADOUT := preload("res://weapons/loadout.tres")      # preloaded, not loaded on the first switch

signal fired(from: Vector3, to: Vector3, hit: Dictionary)
signal switched(slot: int)
signal holster_changed()
signal melee_hit(collider: Object, killed: bool, head: bool)   # a swing landed (guns use `fired`; a swing is not a gunshot)

var stats: WeaponStats
var ammo: int = 0
var hold: Vector3 = Vector3.ZERO        # where the owner wants the gun (relative to the aim pivot)
var fp_hands: bool = false              # set by the holder in first person: uses the *_fp_shift hand offsets
var aim_point: Vector3 = Vector3.INF    # world point the barrel should converge on (the crosshair point); INF = none
var aim_weight: float = 1.0             # 0 = ignore aim_point (sprint carry), 1 = barrel on the crosshair point
var _conv: Vector3 = Vector3.ZERO       # smoothed pitch/yaw that turns the barrel onto aim_point
var carry_pitch_deg: float = -18.0      # world pitch of the muzzle in carry poses (low-ready, sprint); negative = down. Level or below, never above the horizon.
var carry_weight: float = 0.0           # 0 = pose rotation as is, 1 = muzzle pitch forced to carry_pitch_deg whatever the body animation does
var hold_rot: Vector3 = Vector3.ZERO    # carry rotation the owner wants (for example the sprint carry)
var floor_y: float = 0.0                # ground height under the holder, for falling casings
var grip: Marker3D
var support: Marker3D
var muzzle: Marker3D
var flash: OmniLight3D
var _cool: float = 0.0
var recoil: Recoil
var aimed: bool = false                 # set by the holder: steadier, so less recoil
var braced: bool = false
var _base: Vector3 = Vector3.ZERO       # smoothed hold position, before recoil
var _rbase: Vector3 = Vector3.ZERO      # smoothed rotation from the reload motion
var _heat: float = 0.0                  # barrel heat in shots; drives the lingering smoke
var _since_shot: float = 99.0
var _wisp: float = 0.0
var _reload_k: float = 0.0              # how far the reload was last frame (0..1), to fire its sounds once
var _dry_wait: float = 0.0              # after a dry click: time until the reload starts
var dry_fires: int = 0
var reload_by_clip: bool = false         # the holder plays an authored reload clip: skip the code reload motion (the timing and ammo stay)
var _pump: float = 0.0                  # seconds left of the pump stroke after a shotgun is full (0 = none)
var _reload: float = 0.0                # seconds left of the reload, 0 = not reloading
var suppressed: bool = false           # a fitted attachment is quietening the gun
var attachments := {}                   # slot -> Attachment
var _att_nodes := {}                    # slot -> its model
var positional_sound: bool = false      # true for anyone who is not the player (sound comes from the gun)
var _fx: Node
var _vis: Node3D                        # the gun model
var box_taker: Callable                 # set by the holder that has a limited ammo supply (the player): func(ammo id) -> bool, takes one box from the inventory. Not set = unlimited (squad, NPCs).
var box_counter: Callable               # func(ammo id) -> int boxes carried (for the HUD and for the empty check)
static var _loose := {}                 # ammo id -> loose rounds already taken out of a box
var loadout: Loadout                    # the guns carried (number keys); loaded on the first switch
var slot: int = 0
var _ammo_in := {}                      # rounds left in each carried gun, by slot
var inventory: RefCounted               # the holder's inventory (the player's): the melee weapon in it hangs on the back
var _slung := {}                        # WeaponStats -> {att, vis}: the copy of each carried weapon on the body (refresh_holster)
var back_skeleton: Skeleton3D           # the holder's skeleton, for the back holster
var _back_att: BoneAttachment3D
var _back_vis: Node3D
var _back_stats: WeaponStats
var _prev_ranged: int = 0               # the gun slot to return to when the melee weapon is put away
var clip_driven: bool = false           # set by the holder while an authored swing clip moves its hand: the swing offsets below shrink (animation/)
var _swing: float = -1.0                # seconds into a melee swing, -1 = not swinging
var stamina: float = 1.0                # melee stamina pool 0..1: each swing spends melee_stamina, it refills over time
var _q_shape: SphereShape3D
var _q: PhysicsShapeQueryParameters3D
var strike_shapes: int = -1             # bodies the last melee swing overlapped (tests read this)
var _swing_cam: Vector3 = Vector3.ZERO  # the swing's camera motion (radians: pitch, yaw, roll); the first-person view adds it
var _swing_done: bool = false           # the blow of this swing has landed
var _swing_dir: Vector3 = Vector3.FORWARD
var _swing_ex: Array[RID] = []
var _swing_mask: int = 3
var _switch: float = 0.0                # seconds left of a weapon switch, 0 = not switching
var _switch_to: int = -1
var _since_pull: float = 99.0           # seconds since the trigger was last held (to tell a fresh pull)

func setup(s: WeaponStats) -> void:
	grip = _marker(Vector3.ZERO, Basis(Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)))   # palm left, fingers forward
	var fingers := Vector3(0.85, 0.0, -0.5).normalized()
	var y := Vector3.DOWN; var z := -fingers
	support = _marker(Vector3.ZERO, Basis(y.cross(z).normalized(), y, z))                    # palm up, fingers across
	muzzle = _marker(Vector3.ZERO, Basis())
	flash = OmniLight3D.new(); flash.light_color = Color(1.0, 0.8, 0.4); flash.light_energy = 0.0
	muzzle.add_child(flash)
	equip(s); ammo = s.mag_size
	_hook_reload.call_deferred()

# Live data: when a weapons/*.tres changes on disk (main.data_reload), the gun is rebuilt from the new numbers (hold points,
# muzzle, flash, model); ammo, suppressor and slot are kept. Recoil, damage, spread, ammo rows are read live from the stats.
func _hook_reload() -> void:
	var n: Node = self                                          # up the tree to the node that owns data_reload (main)
	while n != null and n.get("data_reload") == null: n = n.get_parent()
	var dr: Object = n.get("data_reload") if n != null else null
	if dr != null and dr.has_signal("reloaded") and not dr.is_connected("reloaded", _on_data_reloaded): dr.connect("reloaded", _on_data_reloaded)

func _on_data_reloaded(paths: Array) -> void:
	var mine := false
	for p: String in paths: if p.begins_with("res://weapons/"): mine = true; break
	if not mine or stats == null: return
	var keep_ammo := ammo; var keep_sup := suppressed
	equip(stats); ammo = keep_ammo
	if keep_sup: set_suppressed(true)
	refresh_holster()

# Becomes another gun: new model, hold points, recoil and numbers. The hand markers stay the same nodes.
func equip(s: WeaponStats) -> void:
	for sl: String in attachments.keys(): detach(sl)
	if _vis != null: remove_child(_vis); _vis.queue_free()
	stats = s; recoil = Recoil.new(s); _reload = 0.0; _dry_wait = 0.0; _heat = 0.0
	_vis = Art.visual(s.art_key); _vis.rotation.y = PI; add_child(_vis)
	for part: String in s.hide_parts:
		for n: Node in _vis.find_children("*" + part + "*", "Node3D", true, false): (n as Node3D).visible = false
	grip.position = s.grip; support.position = s.support; muzzle.position = s.muzzle
	flash.omni_range = s.flash_range; flash.visible = s.flash_light > 0.0      # no muzzle light unless the gun's data asks for one
	if s.suppressed: set_suppressed(true)

# Number keys: lower this gun, raise the one in `index` of the loadout. Each gun keeps its own magazine.
func switch_to(index: int) -> void:
	if loadout == null:
		loadout = LOADOUT as Loadout
		for i in loadout.guns.size(): _ammo_in[i] = loadout.guns[i].mag_size
		slot = maxi(0, loadout.guns.find(stats)); _ammo_in[slot] = ammo
	if index < 0 or index >= loadout.guns.size() or index == slot or _switch > 0.0: return
	_switch = loadout.switch_time; _switch_to = index; _reload = 0.0; _dry_wait = 0.0

func is_switching() -> bool: return _switch > 0.0

# Camera motion of a melee swing for the first-person view (zero when not swinging).
func swing_cam() -> Vector3: return _swing_cam

# --- number keys and the back holster ----------------------------------------------------------
# Key 1 = rifle, key 2 = the melee weapon from the inventory (it hangs on the back), keys 3.. = pistol, shotgun and so on.
# Pressing the key of the weapon in hand puts a melee weapon away again (back to the last gun).
func press_key(k: int) -> void:
	if loadout == null: switch_to(-1)
	if k == 1:
		var m := _find_melee()
		if m == null: return
		var i := loadout.guns.find(m)
		if i < 0: return
		if slot == i: switch_to(_prev_ranged)
		else: switch_to(i)
	else:      # keys 1, 3, 4, 5: the locked launch guns (rifle, pistol, shotgun, bolt rifle); further keys fall back to the loadout order
		var gi := 0
		if not loadout.launch_guns.is_empty():
			var li := 0 if k == 0 else k - 1
			if li >= loadout.launch_guns.size(): return
			gi = loadout.guns.find(loadout.launch_guns[li])
		else: gi = 0 if k == 0 else k - 1
		if gi < 0 or gi >= loadout.guns.size(): return
		if loadout.guns[gi].weapon_class == "melee" and slot == gi: switch_to(_prev_ranged)
		else: switch_to(gi)

# The first melee weapon in the inventory (null when there is none or no inventory: NPCs).
func _find_melee() -> WeaponStats:
	if inventory == null: return null
	var eq := (inventory.get("equipment") as Dictionary).get("melee", "") as String      # the gear screen's melee slot wins
	if eq != "":
		var eg := Items_gun(eq)
		if eg != null and eg.weapon_class == "melee": return eg
	for sl: Dictionary in inventory.get("slots") as Array:
		var g := Items_gun(sl["id"] as String)
		if g != null and g.weapon_class == "melee": return g
	return null

func Items_gun(id: String) -> WeaponStats:
	var path := ItemDefs.def(id).get("gun", "") as String
	return load(path) as WeaponStats if path != "" else null

# (Re)builds the back copy: call when the inventory changed or the weapon in hand changed. Not per frame.
func refresh_holster() -> void:
	if back_skeleton == null: return
	# One system for everything carried on the body while it is not in hand: the melee weapon from the inventory and every gun with holster_show (rifle on the back, pistol on the
	# thigh). Each takes its bone and offset from its own stats (holster_bone / pos / rot / scale), is built once and only shown or hidden: it stays exactly where it hangs.
	var want: Array = []
	var m := _find_melee()
	if m != null: want.append(m)
	var lo: Loadout = loadout if loadout != null else (LOADOUT as Loadout)      # (the loadout is only created on the first weapon switch: the guns on the body must show from the start)
	if lo != null:
		for g: WeaponStats in lo.guns:
			if g.holster_show and g.weapon_class != "melee" and not want.has(g): want.append(g)
	for k: Variant in _slung.keys():      # a melee weapon that left the inventory
		if not want.has(k):
			((_slung[k] as Dictionary).att as Node).queue_free(); _slung.erase(k)
	for g: WeaponStats in want:
		if not _slung.has(g):
			var att := BoneAttachment3D.new(); att.bone_name = g.holster_bone; back_skeleton.add_child(att)
			var vis := make_slung(g, att)
			_slung[g] = {"att": att, "vis": vis}
		((_slung[g] as Dictionary).vis as Node3D).visible = stats != g          # in hand = off the body
	_back_stats = m; _back_vis = ((_slung[m] as Dictionary).vis as Node3D) if m != null and _slung.has(m) else null      # (the melee copy, for the tests and the gear screen)

# A carried weapon on the body: the model at its holster_* data plus a visible mount so it never floats: a leather panel on the torso side and two loops around the shaft
# (melee weapons only; a gun hangs on its sling). The mount is part of the same node, so it follows the bone and the weapon together.
func make_slung(g: WeaponStats, att: Node3D) -> Node3D:
	var vis := Art.visual(g.art_key); att.add_child(vis)
	vis.position = g.holster_pos; vis.rotation = g.holster_rot; vis.scale = g.holster_scale
	if g.weapon_class == "melee": _mount(g, vis)
	return vis

func _mount(g: WeaponStats, vis: Node3D) -> void:
	var box := AABB(); var first := true
	for mi: Node in vis.find_children("*", "MeshInstance3D", true, false) + ([vis] if vis is MeshInstance3D else []):
		var bb: AABB = (mi as MeshInstance3D).get_aabb()
		if mi != vis: bb = (vis.global_transform.affine_inverse() * (mi as Node3D).global_transform) * bb
		box = bb if first else box.merge(bb); first = false
	if first: return
	var ax := 0
	if box.size.y >= box.size.x and box.size.y >= box.size.z: ax = 1
	elif box.size.z >= box.size.x: ax = 2
	var axis: Vector3 = [Vector3.RIGHT, Vector3.UP, Vector3.BACK][ax]
	var len_l := box.size[ax]
	var c := box.get_center()
	var grip := Vector3(-g.grip.x, g.grip.y, -g.grip.z)
	var e0 := c - axis * len_l * 0.5; var e1 := c + axis * len_l * 0.5
	var handle := e0 if e0.distance_to(grip) <= e1.distance_to(grip) else e1
	var dir := (c - handle).normalized()                   # handle -> tip
	var sc := maxf(vis.scale.x, 0.01)
	var player := get_parent().get_parent() as Node3D if get_parent() != null and get_parent().get_parent() is Node3D else null
	var fwd := (-player.global_basis.z) if player != null else Vector3.FORWARD
	var to_body := vis.global_basis.inverse() * fwd
	to_body = (to_body - dir * to_body.dot(dir)).normalized()      # perpendicular to the shaft, pointing into the torso
	var side := dir.cross(to_body).normalized()
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.17, 0.12, 0.08); mat.roughness = 1.0
	var thick := 0.012 / sc; var wide := 0.075 / sc
	var panel := MeshInstance3D.new(); var pm := BoxMesh.new(); panel.mesh = pm; panel.material_override = mat
	var plen := len_l * 0.62
	var pb := Basis(side, dir, to_body)                      # x across, y along the shaft, z into the torso
	pm.size = Vector3(wide, plen, thick); panel.transform = Transform3D(pb, handle + dir * (len_l * 0.12 + plen * 0.5) + to_body * (0.028 / sc)); panel.name = "SlingPanel"
	vis.add_child(panel)
	for f: float in [0.2, 0.55]:      # two loops (a flat band round the shaft)
		var ring := MeshInstance3D.new(); var rm := BoxMesh.new(); ring.mesh = rm; ring.material_override = mat
		rm.size = Vector3(wide * 1.15, 0.022 / sc, 0.075 / sc)
		ring.transform = Transform3D(pb, handle + dir * (len_l * f) + to_body * (0.012 / sc)); ring.name = "SlingLoop"
		vis.add_child(ring)

# Fits an attachment (replacing whatever is in its slot). Its model comes from its art key.
func attach(a: Attachment) -> void:
	detach(a.slot)
	attachments[a.slot] = a
	var vis := Art.visual(a.art_key); vis.rotation.y = PI; add_child(vis)
	if a.slot == "muzzle": vis.position = stats.muzzle
	_att_nodes[a.slot] = vis
	_refresh()

func detach(slot: String) -> void:
	if not attachments.has(slot): return
	(_att_nodes[slot] as Node).queue_free()
	attachments.erase(slot); _att_nodes.erase(slot)
	_refresh()

func _refresh() -> void:
	var m := attachments.get("muzzle") as Attachment
	muzzle.position = stats.muzzle + Vector3(0, 0, -(m.length if m != null else 0.0))
	suppressed = false
	for a: Attachment in attachments.values():
		if a.suppresses: suppressed = true

# Product of one number over every fitted attachment (for example "flash_mult").
func _mult(prop: String) -> float:
	var v := 1.0
	for a: Attachment in attachments.values(): v *= a.get(prop) as float
	return v

func set_suppressed(on: bool) -> void:
	if stats.suppressor == null: return
	if on: attach(stats.suppressor)
	else: detach(stats.suppressor.slot)

func _effects() -> Node:
	if _fx == null: _fx = get_tree().get_first_node_in_group("fx")
	return _fx

func _marker(p: Vector3, b: Basis) -> Marker3D:
	var m := Marker3D.new(); m.transform = Transform3D(b, p); add_child(m)
	return m

func is_reloading() -> bool: return _reload > 0.0
# True while a burst is going on and for a moment after each shot (or during a melee swing): lets the holder keep its aim/fire pose instead of idle.
func is_firing() -> bool: return _since_shot < 0.35 or _swing >= 0.0

func reload() -> void:
	if _reload <= 0.0 and ammo < stats.mag_size and reserve() > 0:      # nothing to load: the gun stays as it is
		_reload = stats.reload_time; _reload_k = 0.0; _dry_wait = 0.0

func limited() -> bool: return box_taker.is_valid() and stats.ammo_type != "" and not GameMode.creative

# Rounds the holder can still load: loose ones plus the boxes carried. Unlimited holders report a huge number.
func reserve() -> int:
	if not limited(): return 1 << 20
	return (_loose.get(stats.ammo_type, 0) as int) + (box_counter.call(stats.ammo_type) as int if box_counter.is_valid() else 0) * AmmoTable.table().rounds(stats.ammo_type)

# Moves up to `n` rounds from the reserve into the gun, opening boxes as needed.
func _take_rounds(n: int) -> int:
	if not limited(): return n
	var id := stats.ammo_type; var got := 0
	while got < n:
		if (_loose.get(id, 0) as int) <= 0:
			if not (box_taker.call(id) as bool): break
			_loose[id] = AmmoTable.table().rounds(id)
		var take := mini(n - got, _loose[id] as int)
		_loose[id] = (_loose[id] as int) - take; got += take
	return got

func _sound(l: Resource) -> void:
	var fx := _effects()
	if fx != null: fx.call("play_layer", l, muzzle.global_position if positional_sound else Vector3.INF)

func can_fire() -> bool: return _cool <= 0.0 and _switch <= 0.0 and ammo > 0 and _pump <= 0.0 and (_reload <= 0.0 or stats.reload_per_round)

# Hitscan from the camera (origin, dir); the tracer starts at the muzzle. Returns true if a shot left.
func try_fire(origin: Vector3, dir: Vector3, exclude: Array[RID], mask: int) -> bool:
	if stats.weapon_class == "melee": return _try_swing(dir, exclude, mask)
	var fresh := _since_pull > 0.05          # the trigger was up a moment ago: this is a new pull
	_since_pull = 0.0
	if not stats.automatic and not fresh: return false
	if not can_fire():
		if ammo <= 0 and _reload <= 0.0 and _switch <= 0.0 and _dry_wait <= 0.0:     # empty: the hammer clicks, then the reload starts by itself
			_sound(stats.dry_sound); dry_fires += 1; _dry_wait = stats.dry_reload_delay
		return false
	_reload = 0.0                            # firing breaks off a round-by-round reload
	_cool = stats.fire_interval + clampf(_cool, -0.05, 0.0)      # keep the part of the last frame already past the shot time: the rate does not drift with FPS (docs/reference-skills/fps-shooter)
	if not GameMode.creative: ammo -= 1
	flash.light_energy = stats.flash_light * _mult("light_mult")
	_heat = minf(_heat + 1.0, stats.smoke_heat_max); _since_shot = 0.0
	recoil.shot((stats.recoil_aim_mult if aimed else 1.0) * (stats.recoil_crouch_mult if braced else 1.0) * _mult("recoil_mult"))
	var fx := _effects()
	var mpos := muzzle.global_position
	if fx != null:
		var sparks := true
		for a: Attachment in attachments.values(): sparks = sparks and a.sparks
		fx.call("muzzle_flash", muzzle, stats.flash_size * _mult("flash_mult"), _mult("smoke_mult"), sparks)
		fx.call("shell", global_transform * Transform3D(Basis(), stats.eject), floor_y, stats.casing_scale, stats.casing_color)
		fx.call("play_layers", stats.suppressed_layers if suppressed else stats.shot_layers, mpos if positional_sound else Vector3.INF)
	var space := get_world_3d().direct_space_state
	var side := dir.cross(Vector3.UP).normalized() if absf(dir.y) < 0.99 else Vector3.RIGHT
	var up := side.cross(dir).normalized()
	for i in stats.pellets:
		var d := dir
		if stats.spread > 0.0:               # each projectile strays a little, evenly over a disc
			var r := sqrt(randf()) * tan(deg_to_rad(stats.spread)); var a := randf() * TAU
			d = (dir + side * cos(a) * r + up * sin(a) * r).normalized()
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin, origin + d * stats.max_range, mask, exclude))
		var end: Vector3 = hit.position if not hit.is_empty() else origin + d * stats.max_range
		if fx != null:
			fx.call("tracer", mpos, end, stats.tracer_chance)
			if not hit.is_empty(): fx.call("impact", hit.position, hit.normal, hit.collider)
		fired.emit(mpos, end, hit)
	return true

# --- melee ----------------------------------------------------------------------------------
func _try_swing(dir: Vector3, exclude: Array[RID], mask: int) -> bool:
	if _swing >= 0.0 or _cool > 0.0 or _switch > 0.0 or stamina < stats.melee_stamina: return false      # too tired to swing
	stamina -= stats.melee_stamina
	_cool = stats.fire_interval; _swing = 0.0; _swing_done = false
	_swing_dir = dir; _swing_ex = exclude; _swing_mask = mask
	var fx := _effects()
	if fx != null:
		if stats.swing_layers.is_empty(): fx.call("swing_whoosh", stats.swing_pitch, positional_sound, global_position)
		else: fx.call("play_layers", stats.swing_layers, global_position if positional_sound else Vector3.INF)
	return true

func _melee_strike() -> void:
	var eye := (get_parent() as Node3D).global_position
	var space := get_world_3d().direct_space_state
	if _q_shape == null: _q_shape = SphereShape3D.new(); _q = PhysicsShapeQueryParameters3D.new(); _q.shape = _q_shape      # made once, reused by every swing
	_q_shape.radius = stats.melee_radius
	var q := _q; q.collision_mask = _swing_mask; q.exclude = _swing_ex
	q.transform = Transform3D(Basis(), eye + _swing_dir * stats.melee_reach * 0.65)
	var found: Array = []
	var raw := space.intersect_shape(q, 24)
	strike_shapes = raw.size()
	for r: Dictionary in raw:
		var c := r.collider as Node3D
		if c == null or not c.has_method("hit"): continue
		var to := c.global_position - eye
		var flat := Vector3(to.x, 0.0, to.z); var sdir := Vector3(_swing_dir.x, 0.0, _swing_dir.z)      # the arc is horizontal: a swing reaches a leg or a head at the same distance
		if flat.length() < 0.05 or sdir.length() < 0.05 or sdir.angle_to(flat) > deg_to_rad(stats.melee_arc): continue
		found.append([to.length(), c])
	found.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as float) < (b[0] as float))
	var fx := _effects()
	var struck: Array = []; var hit_any := false
	for f: Array in found:
		var c := f[1] as Node3D
		if struck.has(c.get_parent()): continue            # one hit per enemy (its body has several hit areas)
		if struck.size() >= stats.melee_targets: break
		struck.append(c.get_parent()); hit_any = true
		var zb := c.get_parent() as CharacterBody3D
		if zb != null and stats.melee_knockback > 0.0:
			var away := Vector3(_swing_dir.x, 0.0, _swing_dir.z).normalized()
			zb.velocity += away * stats.melee_knockback
		var pos := c.global_position
		if c.get_method_argument_count("hit") >= 4: c.call("hit", stats.damage, false, pos, _swing_dir)
		else: c.call("hit", stats.damage, false)
		var dead := c.get("dead") as bool
		if fx != null:
			fx.call("impact", pos, -_swing_dir, c)
			if stats.hit_layers.is_empty(): fx.call("melee_thud", dead, positional_sound, pos)
			else: fx.call("play_layers", stats.hit_layers, pos if positional_sound else Vector3.INF)
		melee_hit.emit(c, dead, false)
		recoil.jolt(1.2)
	if not hit_any:                                          # nothing alive: did it strike a wall?
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + _swing_dir * stats.melee_reach, _swing_mask, _swing_ex))
		if not hit.is_empty() and fx != null:
			fx.call("impact", hit.position, hit.normal, hit.collider); fx.call("melee_thud", false, positional_sound, hit.position); recoil.jolt(0.6)
	if stats.noise_id != "":
		var holder: Node = self
		while holder != null and not (holder is CharacterBody3D): holder = holder.get_parent()
		Horde.of(self).call("noise", stats.noise_id, eye, holder)

func _process(dt: float) -> void:
	if _swing < 0.0: stamina = minf(1.0, stamina + dt * stats.melee_regen)
	_cool -= dt; _since_pull += dt
	recoil.update(dt)
	# a hot barrel keeps smoking for a moment after a long burst
	_since_shot += dt; _heat = maxf(0.0, _heat - dt * stats.smoke_cool)
	if _heat > stats.smoke_heat_min and _since_shot > 0.2:
		_wisp -= dt
		if _wisp <= 0.0:
			_wisp = 0.07
			var fx := _effects()
			if fx != null: fx.call("barrel_smoke", muzzle)
	flash.light_energy = maxf(0.0, flash.light_energy - dt * stats.flash_light * 13.0)
	var p := hold
	var rot := hold_rot
	if stats.weapon_class == "melee": rot += stats.ready_rot
	support.position = stats.support + (stats.support_fp_shift if fp_hands else Vector3.ZERO)
	grip.position = stats.grip + (stats.grip_fp_shift if fp_hands else Vector3.ZERO)
	if _dry_wait > 0.0:
		_dry_wait -= dt
		if _dry_wait <= 0.0 and ammo <= 0: reload()
	if _reload > 0.0:
		_reload -= dt
		var k := 1.0 - _reload / stats.reload_time            # 0..1 through the reload
		for i in mini(stats.reload_sounds.size(), stats.reload_sound_times.size()):     # each sound as the motion reaches it
			if _reload_k <= stats.reload_sound_times[i] and k > stats.reload_sound_times[i]: _sound(stats.reload_sounds[i])
		if _reload_k <= stats.reload_rack_time and k > stats.reload_rack_time: recoil.jolt(0.4)
		_reload_k = k
		var dip := sin(clampf(k, 0.0, 1.0) * PI)               # gun tilts down and rolls, then returns
		if not reload_by_clip:
			match stats.reload_style:
				"bolt": rot += Vector3(-0.4 * dip, 0.0, -0.55 * dip); p += Vector3(0.09 * dip, -0.27 * dip, -0.22 * dip)      # drops off the face and pushes out, so the stock clears head and shoulder
				"pump": rot += Vector3(-0.5 * dip, 0.0, 0.6 * dip); p += Vector3(0.03 * dip, -0.14 * dip, -0.06 * dip)
				_: rot += Vector3(-0.35 * dip, 0.0, 0.5 * dip); p += Vector3(0, -0.06 * dip, 0)
			if stats.reload_style == "bolt":      # the trigger hand leaves the grip for the bolt handle: lift, pull back, push forward, down
				var lift := clampf(sin(clampf((k - 0.08) / 0.84, 0.0, 1.0) * PI) * 2.5, 0.0, 1.0)
				var stroke := smoothstep(0.28, 0.4, k) - smoothstep(0.48, 0.6, k)
				grip.position = stats.grip + Vector3(0.0, 0.05, -0.07) * lift + Vector3(0, 0, 0.1) * stroke
		var grab := sin(clampf((k - 0.15) / 0.7, 0.0, 1.0) * PI)     # left hand: to the magazine, pull down, back
		var pull := sin(clampf((k - 0.3) / 0.4, 0.0, 1.0) * PI)
		if not reload_by_clip: support.position = stats.support.lerp(stats.magazine + Vector3(0, (-0.03 if stats.reload_style == "bolt" else -0.12) * pull, 0), clampf(grab * 1.6, 0.0, 1.0))
		if _reload <= 0.0:
			if stats.reload_per_round:
				ammo += _take_rounds(1)
				if ammo < stats.mag_size and reserve() > 0: _reload = stats.reload_time; _reload_k = 0.0
				elif stats.reload_style == "pump": _pump = 0.5; recoil.jolt(0.3)
			else: ammo += _take_rounds(stats.mag_size - ammo)
	if _pump > 0.0 and not reload_by_clip:      # pump stroke: the forend hand slides back along the barrel and forward again
		_pump = maxf(0.0, _pump - dt)
		var pt := 1.0 - _pump / 0.5
		support.position = stats.support + Vector3(0, 0, 0.16 * sin(pt * PI))
		rot += Vector3(-0.1 * sin(pt * PI), 0.0, 0.0)
	if _switch > 0.0:                         # switching: the gun drops out of view, changes, comes back up
		var half := loadout.switch_time * 0.5
		var was := _switch; _switch -= dt
		if was > half and _switch <= half:
			_ammo_in[slot] = ammo; slot = _switch_to
			equip(loadout.guns[slot]); ammo = _ammo_in[slot]; switched.emit(slot); _sound(stats.draw_sound)
			if stats.weapon_class != "melee": _prev_ranged = slot
			refresh_holster()
		var down := 1.0 - absf(_switch - half) / half
		p += Vector3(0, -0.35 * down, 0.05 * down); rot += Vector3(-0.9 * down, 0, 0)
	_base = _base.lerp(p, clampf(dt * 16.0, 0.0, 1.0))
	_rbase = _rbase.lerp(rot, clampf(dt * 16.0, 0.0, 1.0))
	# recoil goes on top, unsmoothed: the gun swings with the view (so the sights stay on the aim), then kicks
	var v := recoil.view()
	var sw_pos := Vector3.ZERO; var sw_rot := Vector3.ZERO; var cam_k := Vector3.ZERO
	if _swing >= 0.0:
		_swing += dt
		var u := _swing / stats.swing_time; var w := stats.swing_hit_at * 0.6
		if not _swing_done and u >= stats.swing_hit_at: _swing_done = true; _melee_strike()
		if u < w:
			var k := sin(clampf(u / w, 0.0, 1.0) * PI * 0.5)              # wind up, easing out
			sw_pos = stats.swing_wind_pos * k; sw_rot = stats.swing_wind_rot * k; cam_k = stats.swing_cam_wind * k
		elif u < stats.swing_hit_at:
			var k := pow((u - w) / (stats.swing_hit_at - w), 2.0)         # strike, accelerating
			sw_pos = stats.swing_wind_pos.lerp(stats.swing_hit_pos, k); sw_rot = stats.swing_wind_rot.lerp(stats.swing_hit_rot, k); cam_k = stats.swing_cam_wind.lerp(stats.swing_cam_hit, k)
		else:
			var k := smoothstep(0.0, 1.0, (u - stats.swing_hit_at) / (1.0 - stats.swing_hit_at))   # recover
			sw_pos = stats.swing_hit_pos * (1.0 - k); sw_rot = stats.swing_hit_rot * (1.0 - k); cam_k = stats.swing_cam_hit * (1.0 - k)
		if u >= 1.0: _swing = -1.0
		if clip_driven: sw_pos = Vector3.ZERO; sw_rot *= 0.35      # the holder's swing clip carries the hand along its own arc; only a little blade tilt stays
	_swing_cam = cam_k * (deg_to_rad(1.0) * stats.swing_cam_scale)
	position = Basis.from_euler(Vector3(v.x, v.y, 0.0)) * (_base + Vector3(0, 0, recoil.back) + sw_pos)
	# Convergence: whatever the pose, the barrel points at the crosshair point (hold offsets only move where the
	# gun is, never where it points). Poses that want the muzzle off the aim (sprint carry, reload tilt) lower aim_weight.
	var conv := Vector3.ZERO
	if aim_point.is_finite() and aim_weight > 0.0 and get_parent() is Node3D and stats.weapon_class != "melee":
		var to_t: Vector3 = (get_parent() as Node3D).to_local(aim_point) - _base
		if to_t.length() > 0.5:
			var d := to_t.normalized()
			conv = Vector3(asin(clampf(d.y, -1.0, 1.0)), atan2(-d.x, -d.z), 0.0) * aim_weight
	_conv = _conv.lerp(conv, clampf(dt * 20.0, 0.0, 1.0))
	rotation = _rbase + _conv + Vector3(v.x + recoil.tip, v.y, recoil.roll) + sw_rot
	if carry_weight > 0.001:      # carry poses: the muzzle's world pitch is set outright, so torso lean and clips cannot tip it up or down
		var fwd: Vector3 = -global_basis.z
		var ty := sin(deg_to_rad(carry_pitch_deg))
		var hz := Vector2(fwd.x, fwd.z)
		hz = hz.normalized() if hz.length() > 0.001 else Vector2(0, -1)
		var target := Vector3(hz.x * sqrt(1.0 - ty * ty), ty, hz.y * sqrt(1.0 - ty * ty))
		var turn := Quaternion(fwd, fwd.slerp(target, clampf(carry_weight, 0.0, 1.0)))
		global_basis = Basis(turn) * global_basis
