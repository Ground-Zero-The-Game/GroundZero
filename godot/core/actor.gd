extends CharacterBody3D
# Shared base for anything that walks: collision capsule, model (by art key), animation player.
const Art := preload("res://core/art.gd")
const ArmIK := preload("res://animation/arm_ik.gd")
const FACE := PI        # Synty models face +Z; Godot forward is -Z
const GRAVITY := 20.0
const STEP_HEIGHT := 0.4     # curbs and steps up to this height are walked over, not jumped

var main: Node
var model: Node3D
var skeleton: Skeleton3D
var anim: AnimationPlayer
var arms: SkeletonModifier3D
var hp: float = 100.0
var dead: bool = false

func make_body(art_key: String, layer: int, mask: int, radius: float = 0.35, height: float = 1.8) -> void:
	set_meta("art_key", art_key)                       # so the infection system can raise a victim as a zombie in the same outfit
	collision_layer = layer; collision_mask = mask
	floor_snap_length = 0.3
	var cs := CollisionShape3D.new(); var cap := CapsuleShape3D.new(); cap.radius = radius; cap.height = height
	cs.shape = cap; cs.position.y = height * 0.5; add_child(cs)
	model = Node3D.new(); model.name = "Model"; add_child(model)
	var vis := Art.visual(art_key); vis.rotation.y = FACE; model.add_child(vis)
	skeleton = vis.find_child("Skeleton3D", true, false) as Skeleton3D
	anim = AnimationPlayer.new(); vis.add_child(anim)
	anim.add_animation_library("", load(Art.ANIMS) as AnimationLibrary)
	anim.playback_default_blend_time = 0.2
	arms = ArmIK.new(); skeleton.add_child(arms)

func play(clip: String, speed: float = 1.0, blend: float = 0.2) -> void:
	if anim.current_animation != clip: anim.play(clip, blend)
	anim.speed_scale = speed

func apply_gravity(dt: float) -> void:
	if not is_on_floor(): velocity.y -= GRAVITY * dt
	elif velocity.y < 0.0: velocity.y = 0.0

# Call before move_and_slide(): if a low ledge blocks the way, lift onto it. Only lifts (never pushes
# forward), and leaves walkable slopes to move_and_slide, so it cannot add speed.
func step_up(dt: float) -> void:
	if not is_on_floor(): return
	var h := Vector3(velocity.x, 0.0, velocity.z)
	if h.length() < 0.2: return
	var probe := h.normalized() * maxf(h.length() * dt, 0.1)
	if not test_move(global_transform, probe): return            # nothing in the way
	# What is in front of the feet? A ray gives the true surface (the capsule's round bottom does not).
	var feet := global_position + Vector3(0.0, 0.04, 0.0)
	var q := PhysicsRayQueryParameters3D.create(feet, feet + h.normalized() * 0.9, collision_mask, [get_rid()])
	var front := get_world_3d().direct_space_state.intersect_ray(q)
	if not front.is_empty() and (front.normal as Vector3).y > cos(floor_max_angle) + 0.01: return   # a slope move_and_slide can walk up: not a ledge
	var up := Vector3(0.0, STEP_HEIGHT, 0.0)
	if test_move(global_transform, up): return                   # no headroom
	var raised := global_transform.translated(up)
	if test_move(raised, probe): return                          # still blocked up there: a wall
	var over := raised.translated(probe)
	var col := KinematicCollision3D.new()
	if not test_move(over, -up, col): return                     # nothing to stand on
	# Where to stand: the capsule's round bottom rests on the ledge's corner, lower than its top (on a
	# lip over 0.2 m that left him bouncing against it), and mesh colliders report odd normals there.
	# So look for the flat top with rays just past the face, and lift onto that.
	var y := (over.origin + col.get_travel()).y
	var ok := col.get_normal().y > 0.7
	var face_d := 0.3 if front.is_empty() else feet.distance_to(front.position)   # no hit: a lip lower than the ray
	for d: float in [0.05, 0.2, 0.35]:
		var o := feet + h.normalized() * (face_d + d) + up
		var top := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o, o - up - Vector3(0.0, 0.1, 0.0), collision_mask, [get_rid()]))
		if not top.is_empty() and (top.normal as Vector3).y > 0.7: ok = true; y = maxf(y, (top.position as Vector3).y)
	if ok: global_position.y = y + 0.01

func face(dir: Vector3, dt: float, rate: float = 10.0) -> void:
	if dir.length() < 0.01: return
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), clampf(dt * rate, 0.0, 1.0))
