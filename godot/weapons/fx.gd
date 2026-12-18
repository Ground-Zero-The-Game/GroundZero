extends Node3D
# Shooting effects, built from the Synty Particle FX meshes: muzzle flash, smoke, tracer, shell
# casings, impacts, and the gun sounds. Anything that fires calls into this (group "fx").
const DIR := "res://weapons/fx_src/"
const MAX_BITS := 240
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

var _bits: Array[Bit] = []
var _mesh := {}
var _mat := {}
var _players: Array[AudioStreamPlayer] = []
var _next: int = 0

func _ready() -> void:
	add_to_group("fx")
	for n: String in ["FX_Sphere_Spikes_01", "FX_Bullet_Trail_01", "SM_Wep_Ammo_BulletLarge_01", "FX_Spark_01", "SM_GoreChunk_01", "FX_Shard_Rock_Small_01", "SM_Particle_Smoke_01"]:
		var s := (load(DIR + n + ".fbx") as PackedScene).instantiate()
		var mi := s.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		_mesh[n] = mi.mesh; s.free()
	_mat["flash"] = _flat(Color(1.0, 0.78, 0.35), true)
	_mat["tracer"] = _flat(Color(1.0, 0.9, 0.6), true)
	_mat["spark"] = _flat(Color(1.0, 0.7, 0.25), true)
	_mat["brass"] = _flat(Color(0.75, 0.6, 0.25), false)
	_mat["rock"] = _flat(Color(0.5, 0.48, 0.45), false)
	_mat["blood"] = _flat(Color(0.45, 0.03, 0.03), false)
	var sm := _flat(Color(0.8, 0.78, 0.75, 0.45), false); sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat["smoke"] = sm
	var idx := AudioServer.bus_count           # suppressed shots: quieter and muffled
	AudioServer.add_bus(idx); AudioServer.set_bus_name(idx, "Suppressed")
	var lp := AudioEffectLowPassFilter.new(); lp.cutoff_hz = 1500.0; AudioServer.add_bus_effect(idx, lp)
	for i in 8:
		var p := AudioStreamPlayer.new(); add_child(p); _players.append(p)

func _flat(c: Color, glow: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c
	if glow:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = 3.0
	return m

func _bit(mesh_key: String, mat_key: String, pos: Vector3, vel: Vector3, life: float, scale: float) -> Bit:
	if _bits.size() >= MAX_BITS:
		var old: Bit = _bits.pop_front(); old.node.queue_free()
	var b := Bit.new()
	b.node = MeshInstance3D.new(); b.node.mesh = _mesh[mesh_key]; b.node.material_override = _mat[mat_key]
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
		if p.y < b.floor_y:                       # casing hits the ground: one damped bounce, then rest
			p.y = b.floor_y; b.vel = Vector3(b.vel.x * 0.4, -b.vel.y * 0.3, b.vel.z * 0.4); b.spin *= 0.4
			if absf(b.vel.y) < 0.4: b.vel = Vector3.ZERO; b.gravity = 0.0; b.spin = Vector3.ZERO
		b.node.global_position = p
		if b.spin != Vector3.ZERO: b.node.rotation += b.spin * dt
		if b.grow != 0.0: b.node.scale = b.base * maxf(0.05, 1.0 + b.grow * b.age)
		i += 1

func _rand_dir(spread: float) -> Vector3:
	return Vector3(randf_range(-spread, spread), randf_range(-spread, spread), randf_range(-spread, spread))

# --- the pieces of one shot ---------------------------------------------------------------
func muzzle_flash(muzzle: Node3D, suppressed: bool) -> void:
	var mi := MeshInstance3D.new(); mi.mesh = _mesh["FX_Sphere_Spikes_01"]; mi.material_override = _mat["flash"]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	muzzle.add_child(mi)
	var s := (0.02 if suppressed else 0.055) * randf_range(0.8, 1.25)
	mi.scale = Vector3(s, s, s * 1.5); mi.rotation.z = randf() * TAU
	mi.position = Vector3(0, 0, -0.05)
	get_tree().create_timer(0.045).timeout.connect(mi.queue_free)
	var fwd := -muzzle.global_basis.z
	for k in (1 if suppressed else 2):
		var b := _bit("SM_Particle_Smoke_01", "smoke", muzzle.global_position + fwd * 0.1, fwd * randf_range(0.6, 1.4) + Vector3(0, 0.5, 0) + _rand_dir(0.3), 0.6, 0.4)
		b.grow = 3.5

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

func shell(eject: Transform3D, floor_y: float) -> void:
	var right := eject.basis.x; var up := eject.basis.y
	var b := _bit("SM_Wep_Ammo_BulletLarge_01", "brass", eject.origin, right * randf_range(2.0, 3.0) + up * randf_range(1.5, 2.4) + _rand_dir(0.4), 3.0, 1.1)
	b.gravity = 12.0; b.spin = Vector3(randf_range(-18, 18), randf_range(-18, 18), randf_range(-18, 18)); b.floor_y = floor_y + 0.01

func impact(pos: Vector3, normal: Vector3, flesh: bool) -> void:
	if flesh:
		for k in 5:
			var g := _bit("SM_GoreChunk_01", "blood", pos, normal * randf_range(1.0, 3.0) + _rand_dir(1.6), 0.7, randf_range(0.3, 0.6))
			g.gravity = 12.0; g.spin = _rand_dir(10.0)
		return
	for k in 5:
		var s := _bit("FX_Spark_01", "spark", pos, normal * randf_range(3.0, 7.0) + _rand_dir(3.0), randf_range(0.12, 0.25), 0.1)
		s.gravity = 9.0
		if s.vel.length() > 0.1 and absf(s.vel.normalized().y) < 0.99: s.node.look_at(pos + s.vel, Vector3.UP)
	for k in 3:
		var r := _bit("FX_Shard_Rock_Small_01", "rock", pos, normal * randf_range(1.0, 2.5) + _rand_dir(1.5), 0.7, randf_range(0.25, 0.5))
		r.gravity = 12.0; r.spin = _rand_dir(12.0)
	var dust := _bit("SM_Particle_Smoke_01", "smoke", pos + normal * 0.05, normal * 0.6, 0.5, 0.5)
	dust.grow = 4.0

# --- sound -------------------------------------------------------------------------------
func play(stream: AudioStream, volume_db: float, pitch: float, bus: String = "Master") -> void:
	if stream == null: return
	var p := _players[_next]; _next = (_next + 1) % _players.size()
	p.stream = stream; p.volume_db = volume_db; p.pitch_scale = pitch; p.bus = bus; p.play()

func play_at(stream: AudioStream, pos: Vector3, volume_db: float, pitch: float) -> void:
	if stream == null: return
	var p := AudioStreamPlayer3D.new(); p.stream = stream; p.unit_size = 14.0; p.max_distance = 150.0
	p.volume_db = volume_db; p.pitch_scale = pitch
	add_child(p); p.global_position = pos; p.play(); p.finished.connect(p.queue_free)
