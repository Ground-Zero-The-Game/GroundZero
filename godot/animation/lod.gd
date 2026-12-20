extends RefCounted
# Animation level of detail for actors that are not the player (squad, colonists, guards, civilians): on a timer (not every frame),
# an actor that is off screen or far away stops animating and stops running arm IK and the ambient idle pool; arm IK also stops for
# unarmed actors and for armed ones beyond IK_RANGE. From the RTS camera (high up) only the screen test applies.
#   var lod := AnimLod.new()  ...  in _physics_process:  lod.tick(self, dt);  if lod.ambient_ok: ...
static var CHECK := 0.3          # seconds between looks
static var ANIM_RANGE := 110.0   # metres from a ground-level camera beyond which the clip stops
static var IK_RANGE := 40.0      # metres beyond which the hands are no longer pulled onto the gun
static var NEAR_ALWAYS := 10.0   # closer than this the actor animates even just off screen (it is about to come into view)
var ambient_ok := true
var animating := true
var _t := randf() * CHECK     # actors check at different moments, not all in one frame

func tick(actor: Node3D, dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t = CHECK
	var cam := actor.get_viewport().get_camera_3d()
	if cam == null: return
	var pos := actor.global_position + Vector3(0, 1.0, 0)
	var d := cam.global_position.distance_to(pos)
	var ground_cam := cam.global_position.y < 40.0
	var in_view := not cam.is_position_behind(pos) and cam.is_position_in_frustum(pos)
	var on := d < NEAR_ALWAYS or (in_view and (not ground_cam or d < ANIM_RANGE))
	animating = on; ambient_ok = on
	var ap := actor.get("anim") as AnimationPlayer
	if ap != null and ap.active != on: ap.active = on
	var arms = actor.get("arms")
	if arms != null and not (actor.get("dead") as bool):
		var armed := actor.get("weapon") != null
		var ik_on := on and armed and (not ground_cam or d < IK_RANGE)
		if (arms as Node).get("active") != ik_on: arms.set("active", ik_on)
