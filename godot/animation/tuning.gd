extends RefCounted
# Animation tuning as data (docs/live-dev-plan.md, layer 1 D): the clip table rows (speeds, start times, idle loops, fidget timing), the keep-hands
# blend times, the hit-reaction speed and the animation LOD distances live in animation/tuning.json. Whatever the file holds overrides the
# defaults in clip_table.gd / reactions.gd / lod.gd; a missing key keeps its default. apply() runs at start and again on F4 / when the file changes.
const ClipTable := preload("res://animation/clip_table.gd")
const Reactions := preload("res://animation/reactions.gd")
const AnimLod := preload("res://animation/lod.gd")
const PATH := "res://animation/tuning/tuning.json"

static func apply() -> void:
	ClipTable.T = ClipTable.T_DEFAULT.duplicate(true)
	ClipTable.KEEP_HANDS = ClipTable.KEEP_HANDS_DEFAULT.duplicate(true)
	ClipTable.KEEP_HANDS_ROLES = ClipTable.KEEP_HANDS_ROLES_DEFAULT.duplicate(true)
	if not FileAccess.file_exists(PATH): return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if typeof(d) != TYPE_DICTIONARY: push_warning("animation/tuning/tuning.json is not valid JSON; keeping the defaults"); return
	var j: Dictionary = d
	for k: String in (j.get("clip_table", {}) as Dictionary).keys():
		if ClipTable.T.has(k): (ClipTable.T[k] as Dictionary).merge(j["clip_table"][k], true)
	for k: String in (j.get("keep_hands", {}) as Dictionary).keys(): ClipTable.KEEP_HANDS[k] = j["keep_hands"][k]
	for k: String in (j.get("keep_hands_roles", {}) as Dictionary).keys(): ClipTable.KEEP_HANDS_ROLES[k] = j["keep_hands_roles"][k]
	if j.has("two_handed"): ClipTable.TWO_HANDED = (j["two_handed"] as Array).duplicate()
	ClipTable.MELEE_CONTACT = (j.get("melee_contact", {}) as Dictionary).duplicate()
	var r: Dictionary = j.get("reactions", {})
	Reactions.SPEED = r.get("speed", Reactions.SPEED) as float
	Reactions.HEAVY_DAMAGE = r.get("heavy_damage", Reactions.HEAVY_DAMAGE) as float
	var l: Dictionary = j.get("lod", {})
	AnimLod.CHECK = l.get("check_s", AnimLod.CHECK) as float
	AnimLod.ANIM_RANGE = l.get("anim_range", AnimLod.ANIM_RANGE) as float
	AnimLod.IK_RANGE = l.get("ik_range", AnimLod.IK_RANGE) as float
	AnimLod.NEAR_ALWAYS = l.get("near_always", AnimLod.NEAR_ALWAYS) as float

# Connect once (the player does): reload when the file changes or F4 is pressed.
static func watch(main: Node) -> void:
	var dr: Object = main.get("data_reload")
	if dr == null: return
	dr.call("watch_dir", "res://animation/tuning")
	(dr.get("reloaded") as Signal).connect(func(paths: Array) -> void:
		for p: Variant in paths:
			if String(p).contains("animation/tuning/tuning.json"): apply(); return)
