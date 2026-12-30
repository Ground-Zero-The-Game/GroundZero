extends RefCounted
# Dog / wolf clip table for Behaviour's dogs (enemies/dogs/dog.gd): the Quaternius Husky and Wolf have only
# Attack, Death, Eating, Gallop, Gallop_Jump, Idle, Idle_2, Idle_2_HeadLow, Idle_HitReact1/2, Jump_ToIdle, Walk.
# Anything else Behaviour wants (trot, sit, lie, sniff) is a STAND-IN from those clips, flagged here and in docs/missing-assets.md,
# so the real clip is a change to this table only. DogClips.pick(anim, "trot") -> {"clip", "speed"} (empty dict when the player lacks the clip).
const TABLE := {
	"idle":     {"clips": ["Idle", "Idle_2"], "speed": 1.0},
	"stand_low": {"clips": ["Idle_2_HeadLow"], "speed": 1.0, "note": "head lowered: wary / stalking"},
	"walk":     {"clips": ["Walk"], "speed": 1.0, "ref": 1.2},
	"trot":     {"clips": ["Walk"], "speed": 1.7, "ref": 2.0, "placeholder": true, "note": "no trot clip: the walk played faster"},
	"run":      {"clips": ["Gallop"], "speed": 1.0, "ref": 4.5},
	"jump":     {"clips": ["Gallop_Jump"], "speed": 1.0},
	"land":     {"clips": ["Jump_ToIdle"], "speed": 1.0},
	"attack":   {"clips": ["Attack"], "speed": 1.5},
	"hurt":     {"clips": ["Idle_HitReact1", "Idle_HitReact2"], "speed": 1.5},
	"die":      {"clips": ["Death"], "speed": 1.0},
	"sniff":    {"clips": ["Eating"], "speed": 1.0, "note": "head to the ground"},
	"sit":      {"clips": ["Idle_2_HeadLow"], "speed": 0.5, "placeholder": true, "note": "no sit clip: the slow head-low idle as a resting pose"},
	"lie":      {"clips": ["Eating"], "speed": 0.4, "placeholder": true, "note": "no lie-down clip: the slow head-down pose (a real lying pose is wanted)"},
}

static func keys() -> Array: return TABLE.keys()

# The clip (a random one of the entry's clips) and speed for a key on this AnimationPlayer; {} when none of them exist.
static func pick(anim: AnimationPlayer, key: String) -> Dictionary:
	if anim == null or not TABLE.has(key): return {}
	var e: Dictionary = TABLE[key]
	var have: Array = []
	for c: String in e.clips: if anim.has_animation(c): have.append(c)
	if have.is_empty(): return {}
	return {"clip": have[randi() % have.size()], "speed": e.speed as float, "placeholder": e.get("placeholder", false)}

# A move speed (m/s) -> the clip key to play and the playback speed that keeps the feet from sliding: walk below 1.6, trot to 3, gallop above.
static func locomotion(speed: float) -> Dictionary:
	if speed < 0.2: return {"key": "idle", "speed": 1.0}
	var key := "walk" if speed < 1.6 else ("trot" if speed < 3.0 else "run")
	var e: Dictionary = TABLE[key]
	return {"key": key, "speed": speed / (e.ref as float) * (e.speed as float)}      # ground speed / the clip's own ground speed, times the clip's playback multiplier
