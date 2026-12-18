extends Node3D
# Shooting effects, built from the Synty Particle FX meshes: muzzle flash, smoke, tracer, shell
# casings, impacts, and the gun sounds. Anything that fires calls into this (group "fx").
const DIR := "res://weapons/fx_src/"
const Surfaces := preload("res://weapons/surfaces.gd")
const MAX_BITS := 320
const MAX_HOLES := 60
const FADE_STEPS := 6
const VOICES := 32               # a shot is 4 layers and tails overlap in full auto
const TRACER_SPEED := 240.0
const TRACER_LEN := 5.0

class Bit:
	var node: MeshInstance3D
	var vel: Vector3
	var life: float
	var age: float = 0.0
	var gravity: float = 0.0
	var spin: Vector3 = Vector3.ZERO
	var grow: float = 0.0          # scale change per second (relative)
	var floor_y: float = -1e9      # bounce plane, used by shell casings
	var base: Vector3 = Vector3.ONE
	var drag: float = 0.0          # how fast it slows down (smoke)
	var fade: Array = []           # materials from solid to clear, stepped through over the life (smoke)
	var casing: bool = false
	var bounces: int = 0

var _bits: Array[Bit] = []
var _mesh := {}
var _mat := {}
var _players: Array[AudioStreamPlayer] = []
var _next: int = 0
var _holes: Array[MeshInstance3D] = []
var _fades := {}
var _solids := {}
var _shot_n: int = 0
var _tink: AudioStreamWAV
var plays: int = 0                # sounds started so far (tests read this)
var last_flash: float = 0.0        # size of the latest muzzle flash (tests read this)
var last_impact: String = ""      # surface kind of the latest impact (tests read this)

func _ready() -> void:
	add_to_group("fx")
	for n: String in ["FX_Sphere_Spikes_01", "FX_Sphere_Spikes_02", "FX_Bullet_Trail_01", "SM_Wep_Ammo_BulletLarge_01", "FX_Spark_01", "SM_GoreChunk_01", "FX_Shard_Rock_Small_01", "SM_Particle_Smoke_01", "FX_WoodChip_01", "FX_Sphere_01"]:
		var s := (load(DIR + n + ".fbx") as PackedScene).instantiate()
		var mi := s.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		_mesh[n] = mi.mesh; s.free()
	_mat["flash"] = _flat(Color(1.0, 0.78, 0.35), true)
	_mat["tracer"] = _flat(Color(1.0, 0.9, 0.6), true)
	_mat["spark"] = _flat(Color(1.0, 0.7, 0.25), true)
	_mat["brass"] = _flat(Color(0.75, 0.6, 0.25), false)
	_mat["flash_core"] = _flat(Color(1.0, 0.95, 0.8), true)
	_mat["hole"] = _flat(Color(0.07, 0.065, 0.06), false)
	_tink = _make_tink()
	for i in VOICES:
		var p := AudioStreamPlayer.new(); add_child(p); _players.append(p)

func _flat(c: Color, glow: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c
	if glow:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = 3.0
	return m

func _solid(c: Color) -> StandardMaterial3D:
	if not _solids.has(c): _solids[c] = _flat(c, false)
	return _solids[c]

# Smoke fades by stepping through a few shared materials, so puffs need no material of their own.
func _smoke_mats(c: Color, alpha: float) -> Array:
	var key := Color(c.r, c.g, c.b, alpha)
	if not _fades.has(key):
		var list := []
		for i in FADE_STEPS:
			var m := _flat(Color(c.r, c.g, c.b, alpha * (1.0 - float(i) / FADE_STEPS)), false)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; list.append(m)
		_fades[key] = list
	return _fades[key]

# The pack has no casing sound, so a small brass "tink" is synthesised: three high partials that die fast.
func _make_tink() -> AudioStreamWAV:
	var rate := 44100; var n := int(rate * 0.16)
	var data := PackedByteArray(); data.resize(n * 2)
	for i in n:
		var t := float(i) / rate
		var v := (sin(TAU * 3150.0 * t) * 0.5 + sin(TAU * 5320.0 * t) * 0.3 + sin(TAU * 8100.0 * t) * 0.2) * exp(-t * 42.0)
		v += randf_range(-1.0, 1.0) * exp(-t * 900.0) * 0.5        # the click of the first contact
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 20000.0))
	var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = rate; w.data = data
	return w

func _bit(mesh_key: String, mat_key: String, pos: Vector3, vel: Vector3, life: float, scale: float) -> Bit:
	if _bits.size() >= MAX_BITS:
		var old: Bit = _bits.pop_front(); old.node.queue_free()
	var b := Bit.new()
	b.node = MeshInstance3D.new(); b.node.mesh = _mesh[mesh_key]
	if mat_key != "": b.node.material_override = _mat[mat_key]
	b.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(b.node); b.node.global_position = pos
	b.base = Vector3.ONE * scale; b.node.scale = b.base
	b.vel = vel; b.life = life
	_bits.append(b)
	return b

func _process(dt: float) -> void:
	var i := 0
	while i < _bits.size():
		var b := _bits[i]
		b.age += dt
		if b.age >= b.life:
			b.node.queue_free(); _bits.remove_at(i); continue
		b.vel.y -= b.gravity * dt
		var p := b.node.global_position + b.vel * dt
		if b.drag > 0.0: b.vel *= maxf(0.0, 1.0 - b.drag * dt)
		if p.y < b.floor_y:
			p.y = b.floor_y
			if b.casing: _casing_land(b, p)
			else: b.vel = Vector3.ZERO; b.gravity = 0.0; b.spin = Vector3.ZERO
		if not b.fade.is_empty(): b.node.material_override = b.fade[mini(int(b.age / b.life * FADE_STEPS), FADE_STEPS - 1)]
		b.node.global_position = p
		if b.spin != Vector3.ZERO: b.node.rotation += b.spin * dt
		if b.grow != 0.0: b.node.scale = b.base * maxf(0.05, 1.0 + b.grow * b.age)
		i += 1

func _rand_dir(spread: float) -> Vector3:
	return Vector3(randf_range(-spread, spread), randf_range(-spread, spread), randf_range(-spread, spread))

# --- the pieces of one shot ---------------------------------------------------------------
# `size` scales the flash (1 = a bare rifle), `smoke` the smoke; attachments pass smaller numbers.
func muzzle_flash(muzzle: Node3D, size: float = 1.0, smoke: float = 1.0, sparks: bool = true) -> void:
	_shot_n += 1; last_flash = size
	var big := size >= 0.8 and _shot_n % 3 == 0             # every third shot blooms wider, so a burst flickers
	_flash_part(muzzle, "FX_Sphere_Spikes_01" if randf() < 0.5 else "FX_Sphere_Spikes_02", "flash",
		Vector3(1, 1, 1.3) * 0.05 * size * randf_range(0.8, 1.2) * (1.35 if big else 1.0), 0.05)
	_flash_part(muzzle, "FX_Sphere_Spikes_02", "flash_core", Vector3(0.45, 0.45, 2.4) * 0.05 * size * randf_range(0.8, 1.3), 0.034)   # long hot tongue
	var fwd := -muzzle.global_basis.z
	var at := muzzle.global_position + fwd * 0.08
	if sparks:
		for k in randi_range(1, 3):                         # a few burning grains thrown forward
			var sp := _bit("FX_Spark_01", "spark", at, fwd * randf_range(8.0, 16.0) + _rand_dir(2.5), randf_range(0.05, 0.12), 0.05)
			sp.gravity = 6.0; _aim(sp)
	for k in (2 if smoke >= 0.8 else 1):
		var b := _bit("SM_Particle_Smoke_01", "", at, fwd * randf_range(0.8, 2.2) + Vector3(0, 0.35, 0) + _rand_dir(0.35), randf_range(0.7, 1.1), 0.3 * smoke + 0.1)
		b.grow = 3.0; b.drag = 3.0; b.fade = _smoke_mats(Color(0.82, 0.8, 0.77), 0.4); b.spin = _rand_dir(1.5)

func _flash_part(muzzle: Node3D, mesh_key: String, mat_key: String, scale: Vector3, life: float) -> void:
	var mi := MeshInstance3D.new(); mi.mesh = _mesh[mesh_key]; mi.material_override = _mat[mat_key]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	muzzle.add_child(mi)
	mi.scale = scale; mi.rotation.z = randf() * TAU; mi.position = Vector3(0, 0, -0.03)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", scale * 0.35, life).set_ease(Tween.EASE_IN)
	tw.tween_callback(mi.queue_free)

# A thin wisp off a hot barrel; the weapon calls this for a moment after a long burst.
func barrel_smoke(muzzle: Node3D) -> void:
	var b := _bit("SM_Particle_Smoke_01", "", muzzle.global_position, Vector3(0, randf_range(0.35, 0.6), 0) + _rand_dir(0.12), randf_range(1.0, 1.6), 0.12)
	b.grow = 1.6; b.drag = 0.6; b.fade = _smoke_mats(Color(0.85, 0.85, 0.85), 0.28); b.spin = _rand_dir(1.0)

func tracer(from: Vector3, to: Vector3) -> void:
	var d := to - from; var dist := d.length()
	if dist < 1.5: return
	var mi := MeshInstance3D.new(); mi.mesh = _mesh["FX_Bullet_Trail_01"]; mi.material_override = _mat["tracer"]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var seg := minf(TRACER_LEN, dist * 0.6)
	mi.scale = Vector3(1.4, 1.4, seg / 16.5)          # the mesh is 16.5 m long along +Z (it trails behind)
	var dir := d / dist
	var start := from + dir * seg
	mi.global_position = start
	if absf(dir.y) < 0.99: mi.look_at(start + dir, Vector3.UP)
	var tw := create_tween()
	tw.tween_property(mi, "global_position", to, maxf(0.03, (dist - seg) / TRACER_SPEED))
	tw.tween_callback(mi.queue_free)

# A spent casing: thrown out of the port, bounces and rolls on whatever is under it, tinks, then lies there.
func shell(eject: Transform3D, floor_y: float, scale: float = 0.75, color: Color = Color(0.75, 0.6, 0.25)) -> void:
	var right := eject.basis.x; var up := eject.basis.y
	var b := _bit("SM_Wep_Ammo_BulletLarge_01", "brass", eject.origin, right * randf_range(2.0, 3.2) + up * randf_range(1.4, 2.4) - eject.basis.z * randf_range(-0.6, 0.3) + _rand_dir(0.3), 7.0, scale)
	b.node.material_override = _solid(color)
	b.gravity = 12.0; b.spin = _rand_dir(22.0); b.casing = true
	var q := PhysicsRayQueryParameters3D.create(eject.origin, eject.origin + Vector3(0, -4.0, 0), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	b.floor_y = (hit.position.y if not hit.is_empty() else floor_y) + 0.008

func _casing_land(b: Bit, p: Vector3) -> void:
	var speed := absf(b.vel.y)
	if speed > 0.8 and b.bounces < 3:
		play_at(_tink, p, -14.0 - 5.0 * b.bounces + minf(speed, 4.0), randf_range(0.85, 1.25), 3.0)
	b.bounces += 1
	b.vel = Vector3(b.vel.x * 0.55, -b.vel.y * 0.38, b.vel.z * 0.55) + Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5)) * minf(speed * 0.3, 1.0)
	b.spin = _rand_dir(14.0) * minf(speed * 0.3, 1.0)
	if speed < 0.9:                                        # at rest: lying flat
		b.vel = Vector3.ZERO; b.gravity = 0.0; b.spin = Vector3.ZERO
		b.node.rotation = Vector3(0.0, randf() * TAU, 0.0)

# What flies off depends on what was hit (surfaces.gd). `collider` is the body the bullet struck.
func impact(pos: Vector3, normal: Vector3, collider: Object = null) -> void:
	var kind := Surfaces.kind(collider)
	var r: Dictionary = Surfaces.RECIPES[kind]
	last_impact = kind
	for k in (r["sparks"] as int):
		var s := _bit("FX_Spark_01", "spark", pos, normal * randf_range(3.0, 8.0) + _rand_dir(3.5), randf_range(0.12, 0.3), randf_range(0.1, 0.2))
		s.gravity = 9.0; _aim(s)
	var chips: Array = r["chips"]
	for k in (chips[1] as int):
		var c := _bit(chips[0], "", pos, normal * randf_range(1.0, 3.2) + _rand_dir(1.7), randf_range(0.6, 1.0), (chips[2] as float) * randf_range(0.6, 1.3))
		c.node.material_override = _solid(chips[3]); c.gravity = 12.0; c.spin = _rand_dir(12.0)
	var dust: Array = r["dust"]
	if (dust[0] as float) > 0.0:
		for k in 2:
			var d := _bit("SM_Particle_Smoke_01", "", pos + normal * 0.05, normal * randf_range(0.5, 1.6) + _rand_dir(0.4) + Vector3(0, 0.25, 0), randf_range(0.6, 1.0), (dust[0] as float) * randf_range(0.7, 1.1))
			d.grow = 3.2; d.drag = 2.5; d.fade = _smoke_mats(dust[1], 0.5); d.spin = _rand_dir(1.0)
	if r.has("glint"):                                      # a hard white pop where the round struck metal
		var g := _bit("FX_Sphere_Spikes_01", "flash_core", pos + normal * 0.02, Vector3.ZERO, 0.04, 0.035)
		if absf(normal.y) < 0.99: g.node.look_at(pos + normal, Vector3.UP)
	if (r["hole"] as float) > 0.0: _hole(pos, normal, r["hole"])

func _hole(pos: Vector3, normal: Vector3, size: float) -> void:
	if _holes.size() >= MAX_HOLES: (_holes.pop_front() as Node).queue_free()
	var mi := MeshInstance3D.new(); mi.mesh = _mesh["FX_Sphere_01"]; mi.material_override = _mat["hole"]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi); mi.global_position = pos + normal * 0.004
	if absf(normal.y) < 0.99: mi.look_at(pos + normal, Vector3.UP)
	else: mi.rotation.x = PI / 2
	var s := size * randf_range(0.8, 1.2)
	mi.scale = Vector3(s, s, s * 0.12)
	_holes.append(mi)

func _aim(b: Bit) -> void:
	if b.vel.length() > 0.1 and absf(b.vel.normalized().y) < 0.99: b.node.look_at(b.node.global_position + b.vel, Vector3.UP)

# --- sound -------------------------------------------------------------------------------
# Plays one layer (sound_layer.gd). `at` = INF plays it in the player's ears; a position plays it in the world.
func play_layer(l: Resource, at: Vector3 = Vector3.INF, gain_db: float = 0.0) -> void:
	if l == null or l.get("stream") == null: return
	if at != Vector3.INF and not (l.get("far") as bool): return
	var d := l.get("delay") as float
	if d > 0.0: await get_tree().create_timer(d).timeout
	var pv := l.get("pitch_var") as float; var vv := l.get("volume_var") as float
	var vol := (l.get("volume_db") as float) + gain_db + randf_range(-vv, vv)
	var pitch := (l.get("pitch") as float) * randf_range(1.0 - pv, 1.0 + pv)
	if at == Vector3.INF: play(l.get("stream"), vol, pitch)
	else: play_at(l.get("stream"), at, vol + 6.0, pitch)

func play_layers(list: Array, at: Vector3 = Vector3.INF, gain_db: float = 0.0) -> void:
	for l: Resource in list: play_layer(l, at, gain_db)

func play(stream: AudioStream, volume_db: float, pitch: float, bus: String = "Master") -> void:
	if stream == null: return
	var p: AudioStreamPlayer = null
	for i in _players.size():                 # a free voice if there is one, else the one that started longest ago
		var c := _players[(_next + i) % _players.size()]
		if not c.playing: p = c; _next = (_next + i + 1) % _players.size(); break
	if p == null: p = _players[_next]; _next = (_next + 1) % _players.size()
	p.stream = stream; p.volume_db = volume_db; p.pitch_scale = pitch; p.bus = bus; p.play()
	plays += 1

func play_at(stream: AudioStream, pos: Vector3, volume_db: float, pitch: float, unit_size: float = 14.0) -> void:
	if stream == null: return
	var p := AudioStreamPlayer3D.new(); p.stream = stream; p.unit_size = unit_size; p.max_distance = 150.0
	p.volume_db = volume_db; p.pitch_scale = pitch
	add_child(p); p.global_position = pos; p.play(); p.finished.connect(p.queue_free)
	plays += 1
