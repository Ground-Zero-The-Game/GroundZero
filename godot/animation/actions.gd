extends RefCounted
# Squad/NPC work actions as data (backlog O1-O4): which clip, how long, how fast, which hand height it works at.
# Every clip here is a PLACEHOLDER from the existing library; swapping in real Mixamo looting/hammering/stealth-kill
# clips is a change to this table only. A caller does:  var secs := Actions.play(actor, "loot_low")  and waits that long.
# "hold": the clip is cut short / frozen at this many seconds in (the work pose), "dur" is how long the action lasts.
const ClipTable := preload("res://animation/clip_table.gd")
const T := {
	"loot_low":    {"role": "loot", "clip": "Idle_Crouching",       "speed": 1.0, "dur": 2.0, "hand": "low",  "note": "kneel at a drawer or bottom shelf"},
	"loot_mid":    {"role": "loot", "clip": "Rifle_Rubbing_Eyes",   "speed": 1.0, "dur": 1.8, "hand": "mid",  "note": "rummage at a counter or cabinet"},
	"loot_high":   {"role": "loot", "clip": "Grab_Rifle_From_Back", "speed": 1.5, "dur": 1.9, "hand": "high", "note": "reach up to a high shelf"},
	"search_body": {"role": "search", "clip": "Idle_Crouching",       "speed": 1.0, "dur": 2.5, "hand": "low",  "note": "kneel over a body"},
	"open_door":   {"role": "open_door", "clip": "Grab_Rifle_From_Back", "speed": 2.0, "dur": 1.0, "hand": "mid",  "note": "reach and push a door"},
	"hammer":      {"role": "hammer", "clip": "Attack_LightCombo01A", "speed": 0.8, "dur": 1.6, "hand": "mid",  "note": "nail a plank (sword swing as a stand-in)"},
	"stealth_kill": {"role": "melee", "clip": "Attack_LightCombo01A", "speed": 1.4, "dur": 1.0, "hand": "mid",  "note": "quick strike from behind"},
}

# Plays an action on anything with an AnimationPlayer called `anim` (Actor, squad units, NPCs). Returns the seconds it lasts, or 0 for an unknown key.
static func play(actor: Object, key: String, wclass: String = "unarmed") -> float:
	if not T.has(key): return 0.0
	var a := actor.get("anim") as AnimationPlayer
	if a == null: return 0.0
	var r: Dictionary = T[key]
	var names: Array = []
	for n in a.get_animation_list(): names.append(String(n))
	var clip := ClipTable.role_clip(names, r.get("role", "") as String, wclass) if r.has("role") else ""      # an uploaded clip for the job beats the placeholder
	var own := clip != "" and (ClipTable.clip_class(clip) == wclass or ClipTable.clip_class(clip) == "unarmed")      # not another class's clip by fallback (a rifle fidget is not a body search)
	a.play(clip if own else r.clip as String, 0.15)
	a.speed_scale = r.speed as float
	return r.dur as float
