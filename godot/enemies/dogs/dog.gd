extends CharacterBody3D
# A zombie dog or a wolf: stands or trots about, chases what it sees, bites, dies. Numbers in dog_stats.gd; model clips are the Quaternius set
# (Idle, Walk, Gallop, Attack, Idle_HitReact1, Death). Not spawned by the game yet: a pack needs a `kind` on the horde record (Spawning).
const Stats := preload("res://enemies/dogs/dog_stats.gd")
const HitBody := preload("res://enemies/dogs/dog_hitbody.gd")
var main: Node
var kind: String
var cfg: Dictionary
var stats: Resource
var hp: float = 1.0
var dead: bool = false
var state: StringName = &"idle"
var tgt: Node3D
var goal: Vector3
var model: Node3D
var anim: AnimationPlayer
var _think: float = 0.0
var _timer: float = 1.0
var _lost: float = 0.0
var _bite: float = 0.0
var _bitten: bool = false
var _hurt: float = 0.0
var _hitbody: StaticBody3D

func setup(m: Node, k: String) -> void:
	main = m; kind = k; stats = Stats.new(); cfg = (stats.get("kinds") as Dictionary)[k]; hp = cfg["hp"] as float
	collision_layer = 32; collision_mask = 1 | 32; floor_snap_length = 0.3
	model = (load(cfg["model"] as String) as PackedScene).instantiate() as Node3D
	var box := AABB(); var first := true
	add_child(model)
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var b := model.global_transform.affine_inverse() * (mi.global_transform * mi.get_aabb())
		box = b if first else box.merge(b); first = false
	var sc := (cfg["length"] as float) / maxf(box.size.z, 0.1)
	model.scale = Vector3.ONE * sc; model.rotation.y = PI                    # the file faces +Z, the game's forward is -Z
	var tint := cfg["rot"] as Color
	if tint.a > 0.0:
		var mat := StandardMaterial3D.new(); mat.albedo_color = tint; mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false): mi.material_overlay = mat
	anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	for c: String in ["Idle", "Walk", "Gallop"]:
		if anim.has_animation(c): anim.get_animation(c).loop_mode = Animation.LOOP_LINEAR
	var cs := CollisionShape3D.new(); var cap := CapsuleShape3D.new(); cap.radius = 0.28; cap.height = 0.8; cs.shape = cap; cs.position.y = 0.4; add_child(cs)
	_hitbody = HitBody.new(); _hitbody.set("dog", self); _hitbody.collision_layer = 2; _hitbody.collision_mask = 0
	var hs := CollisionShape3D.new(); var hb := BoxShape3D.new(); hb.size = Vector3(0.4, 0.7, cfg["length"] as float); hs.shape = hb; hs.position.y = 0.45
	_hitbody.add_child(hs); add_child(_hitbody)
	_play("Idle")

func _play(c: String, speed: float = 1.0) -> void:
	if anim == null or not anim.has_animation(c): return
	if anim.current_animation != c: anim.play(c, 0.15)
	anim.speed_scale = speed

func hurt(dmg: float) -> void:
	if dead: return
	hp -= dmg
	if hp <= 0.0:
		dead = true; state = &"dead"; collision_layer = 0; collision_mask = 1; _hitbody.collision_layer = 0; _play("Death")
		get_tree().create_timer(30.0).timeout.connect(queue_free)
	else:
		_hurt = 0.35; _play("Idle_HitReact1", 1.5)

func can_see(t: Node3D) -> bool:
	var d := t.global_position - global_position
	var dist := d.length()
	if dist > (cfg["sight"] as float): return false
	d.y = 0.0
	if dist > (stats.get("feel_range") as float) and (-global_basis.z).dot(d.normalized()) < cos(deg_to_rad((stats.get("fov") as float) * 0.5)): return false
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.6, 0), t.global_position + Vector3(0, 1.0, 0), 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

# The nearest of the player and the squad that it can actually see: looking only at the nearest one left it standing when that one was behind a
# wall and another was in plain view.
func nearest_seen() -> Node3D:
	var all: Array = (main.get("squad") as Array).duplicate(); all.append(main.get("player"))
	var best: Node3D = null; var bd := 1e9
	for t: Variant in all:
		if t == null or not is_instance_valid(t) or (t as Object).get("dead") as bool: continue
		var dd := (t as Node3D).global_position.distance_squared_to(global_position)
		if dd < bd and can_see(t as Node3D): bd = dd; best = t as Node3D
	return best

func _physics_process(dt: float) -> void:
	if not is_on_floor(): velocity.y -= 18.0 * dt
	if dead:
		velocity.x = 0.0; velocity.z = 0.0; move_and_slide(); return
	_think -= dt
	if _think <= 0.0:
		_think = 0.25 + randf() * 0.1
		var cand := nearest_seen()
		if cand != null:
			tgt = cand; _lost = 0.0; goal = cand.global_position
			if state != &"chase" and state != &"attack": state = &"chase"
	if tgt != null and (not is_instance_valid(tgt) or (tgt.get("dead") as bool)): tgt = null; state = &"idle"; _timer = 1.0
	var pace := 0.0
	var d := Vector3.ZERO
	if tgt != null:
		goal = tgt.global_position; _lost += dt
		if _lost > (stats.get("give_up") as float): tgt = null; state = &"idle"; _timer = 1.0
	d = goal - global_position; d.y = 0.0
	match state:
		&"idle":
			_timer -= dt
			if _timer <= 0.0:
				var a := randf() * TAU; var r := stats.get("wander_radius") as float
				goal = global_position + Vector3(cos(a), 0, sin(a)) * randf_range(2.0, r); state = &"wander"; _timer = 8.0
		&"wander":
			_timer -= dt; pace = cfg["walk"] as float
			if d.length() < 0.5 or _timer <= 0.0 or is_on_wall(): state = &"idle"; _timer = randf_range(1.0, 5.0)
		&"chase":
			pace = cfg["run"] as float
			if d.length() <= (stats.get("bite_range") as float): state = &"attack"; _bite = stats.get("bite_time") as float; _bitten = false; _play("Attack", 1.5)
		&"attack":
			_bite -= dt
			if not _bitten and _bite <= (stats.get("bite_time") as float) * 0.5:
				_bitten = true
				if tgt != null and d.length() <= (stats.get("bite_range") as float) * 1.3: tgt.call("damage", cfg["damage"] as float, d)
			if _bite <= 0.0: state = &"chase"
	if _hurt > 0.0: _hurt -= dt; pace = 0.0
	var v := Vector3.ZERO
	if d.length() > 0.05:
		if pace > 0.0: v = d.normalized() * pace
		if pace > 0.0 or state == &"attack": rotation.y = rotate_toward(rotation.y, atan2(-d.x, -d.z), 8.0 * dt)
	velocity.x = lerpf(velocity.x, v.x, 0.25); velocity.z = lerpf(velocity.z, v.z, 0.25)
	move_and_slide()
	if _hurt <= 0.0 and state != &"attack":
		if v.length() > 3.0: _play("Gallop", v.length() / 4.5)
		elif v.length() > 0.2: _play("Walk", v.length() / 1.2)
		else: _play("Idle")
