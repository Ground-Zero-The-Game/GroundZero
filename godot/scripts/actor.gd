extends CharacterBody3D
# Shared base for anything that walks: collision capsule, model (by art key), animation player.
const Art := preload("res://scripts/art.gd")
const ArmIK := preload("res://scripts/arm_ik.gd")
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

# Call before move_and_slide(): if a low ledge blocks the way, lift onto it.
func step_up(dt: float) -> void:
	if not is_on_floor(): return
	var h := Vector3(velocity.x, 0.0, velocity.z)
	if h.length() < 0.2: return
	var probe := h.normalized() * maxf(h.length() * dt, 0.1)
	if not test_move(global_transform, probe): return            # nothing in the way
	var up := Vector3(0.0, STEP_HEIGHT, 0.0)
	if test_move(global_transform, up): return                   # no headroom
	var raised := global_transform.translated(up)
	if test_move(raised, probe): return                          # still blocked up there: a wall
	var over := raised.translated(probe)
	var col := KinematicCollision3D.new()
	if test_move(over, -up, col) and col.get_normal().y > 0.7:   # there is ground to stand on
		global_position = over.origin + col.get_travel()

func face(dir: Vector3, dt: float, rate: float = 10.0) -> void:
	if dir.length() < 0.01: return
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), clampf(dt * rate, 0.0, 1.0))
