extends RefCounted
# Which clip plays in which situation, as data. The player reads this; to change a look, change a row here.
# loop rows: "clip" plays (speed scaled by ground speed / "ref" m/s when "ref" is set).
# one-shot rows: "clip" plays once from "from" seconds for at most "max_s" seconds, at "speed", then locomotion resumes.
const T_DEFAULT := {
	"idle":      {"clips": ["Rifle_Idle", "Rifle_Idle_1"], "loops": [3, 1]},        # variants alternate: 3 loops of the first, 1 of the second
	"crouch_idle": {"clip": "Idle_Crouching"},
	"fidget":    {"role": "search", "clip": "Rifle_Rubbing_Eyes", "after_s": 10.0, "after_s_hurt": 4.0, "hurt_below": 0.35, "speed": 1.0, "max_s": 1.8, "from": 0.0},
	"walk":      {"clip": "Walk_With_Rifle", "ref": 2.14},
	"run":       {"clip": "Rifle_Run", "ref": 3.64},
	"crouch_walk": {"clip": "Rifle_Crouch_Walk", "ref": 0.51, "max_scale": 2.0},
	"aim_walk":  {"clip": "Shoot_Rifle", "ref": 1.76},
	"start_run": {"role": "start_run", "clip": "Rifle_Start_Run", "speed": 1.0, "max_s": 0.9, "from": 0.0},
	"hit":       {"role": "hit", "clip": "Rifle_Shielding_Face", "speed": 2.0, "max_s": 1.2, "from": 0.0},
	"holster":   {"role": "holster", "clip": "Put_Back_Rifle", "speed": 3.0, "max_s": 0.25, "from": 0.0},     # first half of a weapon switch
	"draw":      {"role": "draw", "clip": "Grab_Rifle_From_Back", "speed": 3.0, "max_s": 0.25, "from": 2.0},  # second half of a weapon switch
	"death":     {"clip": "Rifle_Death"},
}

# Clips whose authored arm pose wins: while one plays, arm_ik.gd does not pull the hands onto the gun (the gun follows the clip's right hand instead).
# "in"/"out": seconds to blend from the code pose to the clip's hands and back. Authored in Blender (see synty/blender-pack/README.md).
const KEEP_HANDS_DEFAULT := {
	"Rifle_Aim":    {"in": 0.12, "out": 0.15},
	"Rifle_Reload": {"in": 0.15, "out": 0.20},
}
# Authored clips the game uses in place of the code versions when they exist in polygon_anims.res (falls back to code when absent):
#   Rifle_Aim (standing, aiming, third person)   Rifle_Reload (while the weapon reloads, third person)   Rifle_Recoil (added on top after each shot)
# Any clip that fits one of these ROLES also keeps its hands (an authored aim/reload of any gun class): role -> blend times
const KEEP_HANDS_ROLES_DEFAULT := {"aim": {"in": 0.12, "out": 0.15}, "reload": {"in": 0.15, "out": 0.20}}
# The live copies: the defaults above, with whatever animation/tuning.json says on top (see animation/tuning.gd; F4 reloads while playing).
static var T: Dictionary = T_DEFAULT.duplicate(true)
# Per-clip facts from the bake (animation/clip_meta.json): class, roles, move direction, gait, tags. Read before the name rules below, which stay for the older clips.
const META_PATH := "res://animation/clip_meta.json"
static var META: Dictionary = _load_meta()
static func _load_meta() -> Dictionary:
	if not FileAccess.file_exists(META_PATH): return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(META_PATH))
	return d as Dictionary if typeof(d) == TYPE_DICTIONARY else {}
static func reload_meta() -> void: META = _load_meta()

static var TWO_HANDED: Array = ["Fire axe", "Bat", "Crowbar", "Metal bar", "Claw hammer", "Pipe wrench"]      # melee weapons held with both hands (tuning.json "two_handed")
static var MELEE_CONTACT: Dictionary = {}      # swing clip -> the second its blow lands (tuning.json "melee_contact")
static var KEEP_HANDS: Dictionary = KEEP_HANDS_DEFAULT.duplicate(true)
static var KEEP_HANDS_ROLES: Dictionary = KEEP_HANDS_ROLES_DEFAULT.duplicate(true)
static func keep_hands(clip: String) -> Dictionary:
	if KEEP_HANDS.has(clip): return KEEP_HANDS[clip]
	if META.has(clip): return {}      # Mixamo clips from the Drive: the IK puts the hands on the gun, the clip does not carry it
	for r: String in clip_roles(clip):
		if KEEP_HANDS_ROLES.has(r): return KEEP_HANDS_ROLES[r]
	return {}
const AIM_CLIP := "Rifle_Aim"
const RELOAD_CLIP := "Rifle_Reload"
const RECOIL_CLIP := "Rifle_Recoil"


# ---- ROLES: every clip is matched to the jobs it can do, by its NAME (A9 intake) -------------------------------------------------
# Name -> roles per weapon class. A clip that fits several roles is used in all of them. A weapon class with no clip for a role falls
# back to the rifle clip, then to the code version. Rules: "a+b" = both words appear, a "-x" word must NOT appear (names are lower case,
# spaces and dashes count as "_").
const CLASSES := ["rifle", "pistol", "shotgun", "smg", "bolt", "revolver", "melee", "unarmed"]      # weapon classes; clips can also be class "injured", "zombie" or "farm" (clip_meta.json): never a fallback for anyone else
const CLASS_WORDS := {
	"smg": ["smg", "submachine"], "bolt": ["sniper", "bolt"], "revolver": ["revolver"], "pistol": ["pistol", "handgun"], "shotgun": ["shotgun"],
	"rifle": ["rifle", "carbine"],
	"melee": ["sword", "knife", "axe", "bat_", "machete", "melee", "punch", "kick", "slash", "stab", "club", "hammer", "attack", "combo", "takedown"],
}
const ROLE_RULES := {
	"idle": ["idle-crouch-crouching-jump-land-shuffle-hit-aim-reload-fire-shoot", "breathing", "standing-walk-run-idle-shuffle-hit-crouch"],
	"walk": ["walk-crouch-strafe-start-stop-turn-aim-reload-fire-shoot-dance"],
	"run": ["run-start-stop-sprint-turn-strafe-jump-drunk-aim-reload-fire-shoot-dance", "jog-start-stop"],
	"start_run": ["start+run", "start+jog", "run+start"],
	"sprint": ["sprint"],
	"crouch_idle": ["crouch+idle", "crouching"],
	"crouch_walk": ["crouch+walk", "crouch+run", "sneak", "crouch+strafef"],
	"strafe_l": ["strafe+left", "strafe+_l", "strafel", "left+strafe"],
	"strafe_r": ["strafe+right", "strafe+_r", "strafer", "right+strafe"],
	"strafe_back": ["back+strafe", "backward", "bckstrafe", "walk+back"],
	"turn": ["turn", "pivot"],
	"jump": ["jump-land-inair-over-idle_soft", "jump+idle"],
	"fall": ["inair", "fall+short", "falling", "air_loop"],
	"land": ["land", "landing"],
	"aim": ["aim", "aiming", "ready", "stance"],
	"fire": ["fire", "shoot", "firing", "shot"],
	"recoil": ["recoil"],
	"reload": ["reload"],
	"draw": ["draw", "grab", "equip", "unholster", "pull_out", "take_out"],
	"holster": ["holster", "put_back", "putback", "stow"],
	"melee": ["attack", "combo", "slash", "stab", "punch", "kick", "swing", "takedown", "stealth_kill"],
	"hit": ["hit", "react", "flinch", "impact", "shielding", "stagger"],
	"death": ["death", "dying", "die_", "dead"],
	"knockdown": ["knockdown", "knocked", "fall_back", "falling_back"],
	"getup": ["get_up", "getup", "stand_up", "standing_up", "stand_to"],
	"vault": ["vault", "over_obstacle", "jump_over", "hurdle"],
	"climb": ["climb", "ladder", "mantle", "ledge"],
	"loot": ["loot", "pick_up", "pickup", "rummag", "grab_item", "taking"],
	"search": ["search", "looking", "rubbing", "check", "inspect"],
	"open_door": ["open_door", "opening", "door", "push_button", "button"],
	"hammer": ["hammer", "nail", "repair", "chop", "build"],
	"carry": ["carry", "carrying", "hold_heavy"],
	"wounded": ["wounded", "injured", "limp", "hurt", "drunk", "sway", "shuffle", "stumble", "tired"],
	"flee": ["flee", "panic", "scared", "terrified", "run_away", "cower"],
	"salute": ["salute", "wave", "point", "come_here", "gesture", "command", "thumbs", "cheer", "talk", "clap", "nod", "beckon", "greet", "bow", "calm", "shrug"],
	"roar": ["roar", "scream", "bellow"],
	"variation": ["relaxed_", "bored_", "tired_", "alert_", "afraid_", "wounded_", "grumpy", "armsfolded", "handsonhips", "weightshift", "posture", "thoughtful", "inspect"],      # an idle variation for a state pool (ambient.gd STATE_WORDS)
	"refuse": ["refuse", "headshake", "head_shake", "wave_away"],
	"plead": ["plead", "beg"],
	"dance": ["dance"],
	"cheer": ["cheer", "celebrat", "fist_pump", "victory"],
	"eat": ["eat_", "eating"],
	"drink": ["drink_"],
	"angry": ["angry", "menacing", "tantrum"],
	"look": ["look_", "looking"],
	"stretch": ["stretch", "yawn"],
	"lean": ["lean_", "leaning"],
	"pray": ["pray"],
	"cry": ["cry", "sob"],
	"bored": ["bored", "foottap", "checkwatch"],
}
# Clips that are deliberately not mapped to a role, with the reason (the smoke test requires every clip to be mapped or listed here).
const UNUSED := {
	"Sway_Drunk_Loop": "stand-in for the wounded look; kept for the zombie side",
}

static func _norm(s: String) -> String:
	return s.to_lower().replace(" ", "_").replace("-", "_")

# Which weapon class a clip is for, from its name (no class word = "unarmed").
static func clip_class(clip: String) -> String:
	if META.has(clip): return (META[clip] as Dictionary).get("class", "unarmed") as String
	var n := _norm(clip)
	for c: String in ["smg", "bolt", "revolver", "pistol", "shotgun", "rifle", "melee"]:      # most specific first
		for w: String in CLASS_WORDS[c]:
			if n.contains(w): return c
	return "unarmed"

# True if one rule ("a+b-c-d") fits the name.
static func _rule(n: String, rule: String) -> bool:
	var parts := rule.split("-")
	var pos := (parts[0] as String).split("+")
	for w: String in pos: if not n.contains(w): return false
	for i in range(1, parts.size()):
		if n.contains(parts[i] as String): return false
	return true

# Every role a clip name fits ([] = none).
static func clip_roles(clip: String) -> Array:
	if META.has(clip): return ((META[clip] as Dictionary).get("roles", []) as Array).duplicate()
	var n := _norm(clip)
	var out: Array = []
	for role: String in ROLE_RULES.keys():
		for rule: String in ROLE_RULES[role]:
			if _rule(n, rule): out.append(role); break
	return out

# The clip for (role, weapon class): the class's own clip, else the rifle's, else "" (the code version). `names` = the library's clip names.
static func role_clip(names: Array, role: String, wclass: String, generic: bool = true) -> String:
	var l := role_clips(names, role, wclass, generic)
	return "" if l.is_empty() else l[0] as String

# All the clips for (role, class), best class first (the class's own, else rifle's, else the generic/unarmed ones), sorted by name.
static func role_clips(names: Array, role: String, wclass: String, generic: bool = true) -> Array:
	var order: Array = [wclass, "rifle", "unarmed"] if generic else [wclass, "rifle"]
	if wclass == "melee": order = ["melee", "unarmed"] if generic else ["melee"]      # a melee weapon never borrows the rifle's poses
	for c: String in order:
		var found: Array = []
		for n: String in names:
			if clip_class(n) == c and clip_roles(n).has(role): found.append(n)
		if not found.is_empty():
			found.sort()
			return found
	return []

# The clips for a gait ("walk", "run", "sprint") and a move direction ("f", "fl", "fr", "l", "r", "b", "bl", "br"), by class with the same fallback as role_clips,
# sorted; [] when there is none. Clips come from clip_meta.json (the Drive packs). `tag` "crouch" asks for the crouching ones (and only then), "arc" for the curved
# walks (`arc` = "l" or "r" picks the side).
static func dir_clips(names: Array, gait: String, dir: String, wclass: String, tag: String = "", arc: String = "") -> Array:
	var order: Array = [wclass, "rifle", "unarmed"]
	if wclass == "melee": order = ["melee", "unarmed"]
	elif wclass == "injured" or wclass == "zombie" or wclass == "farm": order = [wclass]
	for c: String in order:
		var found: Array = []
		for n: String in names:
			if not META.has(n): continue
			var m: Dictionary = META[n]
			if m.get("class", "") != c or m.get("gait", "") != gait or m.get("dir", "") != dir: continue
			var tags: Array = m.get("tags", [])
			if tag != "arc" and tags.has("arc"): continue
			if tag == "arc" and (not tags.has("arc") or (arc != "" and m.get("arc", "") != arc)): continue
			if tag == "crouch" and not tags.has("crouch"): continue
			if tag != "crouch" and tags.has("crouch"): continue
			found.append(n)
		if not found.is_empty():
			found.sort()
			return found
	return []
static func dir_clip(names: Array, gait: String, dir: String, wclass: String, tag: String = "", arc: String = "") -> String:
	var l := dir_clips(names, gait, dir, wclass, tag, arc)
	return "" if l.is_empty() else l[0] as String

# Clips of exactly one class that have the role (no fallback to other classes).
static func class_clips(names: Array, role: String, cls: String) -> Array:
	var out: Array = []
	for n: String in names:
		if clip_class(n) == cls and clip_roles(n).has(role): out.append(n)
	out.sort()
	return out

# Every clip of a class that has the role and the tag (any class order, no fallback): for pools (zombie, farm, taunts, kicks ...).
static func tagged_clips(names: Array, role: String, wclass: String, tag: String = "") -> Array:
	var out: Array = []
	for n: String in names:
		if clip_class(n) == wclass and clip_roles(n).has(role) and (tag == "" or ((META.get(n, {}) as Dictionary).get("tags", []) as Array).has(tag)): out.append(n)
	out.sort()
	return out

# The weapon class key for a weapon's stats (weapon_class says "sniper"/"pistol"/"rifle"..., display names tell the SMG and revolver apart).
static func class_of_weapon(display_name: String, weapon_class: String) -> String:
	var d := display_name.to_lower()
	if d.contains("smg"): return "smg"
	if d.contains("revolver"): return "revolver"
	if d.contains("bolt") or weapon_class == "sniper": return "bolt"
	return weapon_class if CLASSES.has(weapon_class) else "rifle"

# Intake helpers (bake_anims.gd): decide from the file name how a new clip is baked.
const LOOP_ROLES := ["idle", "walk", "run", "sprint", "crouch_idle", "crouch_walk", "strafe_l", "strafe_r", "strafe_back", "wounded", "carry", "flee"]
const MOVE_ROLES := ["walk", "run", "sprint", "crouch_walk", "move", "walk_arc", "run_arc", "strafe_pending", "strafe_l", "strafe_r", "strafe_back", "wounded", "carry", "flee", "crawl", "crawl_run"]
static func is_loop(clip: String) -> bool:
	if _norm(clip).contains("loop"): return true
	for r: String in clip_roles(clip):
		if LOOP_ROLES.has(r): return true
	return false
# Moving clips are baked "in place": the forward drift is removed (the game moves the body), the speed it was captured at is stored on the clip.
static func is_locomotion(clip: String) -> bool:
	for r: String in clip_roles(clip):
		if MOVE_ROLES.has(r): return true
	return false
