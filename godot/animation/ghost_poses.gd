extends RefCounted
# Static poses for RTS move-order ghosts (and any NPC that must hold a cover pose): GhostPoses.apply(actor, "peek_l", "rifle") puts the actor in that pose, GhostPoses.apply(actor, "stand") resets it.
# actor = anything with an `anim` AnimationPlayer; if it also has `arms` (ArmIK) the procedural parts are set (lean = peek around a corner, prone = lying down).
# Poses are data: clip role to look for (by weapon class) + the ArmIK values.
const ClipTable := preload("res://animation/clip_table.gd")
const POSES := {
	"stand":     {"roles": ["idle"], "lean": 0.0, "prone": 0.0},
	"stand_aim": {"roles": ["aim", "idle"], "lean": 0.0, "prone": 0.0},
	"crouch":    {"roles": ["crouch_idle"], "lean": 0.0, "prone": 0.0},
	"crouch_aim": {"roles": ["aim_crouch", "crouch_idle"], "lean": 0.0, "prone": 0.0},
	"peek_l":    {"roles": ["aim", "idle"], "lean": 0.36, "prone": 0.0},
	"peek_r":    {"roles": ["aim", "idle"], "lean": -0.36, "prone": 0.0},
	"crouch_peek_l": {"roles": ["aim_crouch", "crouch_idle"], "lean": 0.36, "prone": 0.0},
	"crouch_peek_r": {"roles": ["aim_crouch", "crouch_idle"], "lean": -0.36, "prone": 0.0},
	"prone":     {"roles": ["idle"], "lean": 0.0, "prone": 1.0, "plain_idle": true},
}

static func keys() -> Array: return POSES.keys()

# Returns the clip it played ("" when the actor has no anim). wclass: "rifle", "pistol", "melee" or "unarmed".
static func apply(actor: Object, key: String, wclass: String = "rifle") -> String:
	if not POSES.has(key): return ""
	var a := actor.get("anim") as AnimationPlayer
	if a == null: return ""
	var p: Dictionary = POSES[key]
	var names: Array = []
	for n: Variant in a.get_animation_list(): names.append(String(n))
	var clip := ""
	if p.get("plain_idle", false):      # lying down: the plain idle for every class (a class idle's bladed stance rolls the torso)
		clip = (ClipTable.T.idle.clips as Array)[0] as String
	else:
		for role: String in p.roles:
			var l := ClipTable.role_clips(names, role, wclass)
			if not l.is_empty(): clip = l[0] as String; break
	if clip != "" and a.has_animation(clip):
		a.play(clip, 0.15); a.speed_scale = 1.0
	var arms: Object = actor.get("arms") as Object
	if arms != null:
		arms.set("lean", p.lean as float)
		arms.set("prone", p.prone as float)
	return clip
