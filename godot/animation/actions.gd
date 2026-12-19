extends RefCounted
# Squad/NPC work actions as data (backlog O1-O4): which clip, how long, how fast, which hand height it works at.
# Every clip here is a PLACEHOLDER from the existing library; swapping in real Mixamo looting/hammering/stealth-kill
# clips is a change to this table only. A caller does:  var secs := Actions.play(actor, "loot_low")  and waits that long.
# "hold": the clip is cut short / frozen at this many seconds in (the work pose), "dur" is how long the action lasts.
const T := {
	"loot_low":    {"clip": "Idle_Crouching",       "speed": 1.0, "dur": 2.0, "hand": "low",  "note": "kneel at a drawer or bottom shelf"},
	"loot_mid":    {"clip": "Rifle_Rubbing_Eyes",   "speed": 1.0, "dur": 1.8, "hand": "mid",  "note": "rummage at a counter or cabinet"},
	"loot_high":   {"clip": "Grab_Rifle_From_Back", "speed": 1.5, "dur": 1.9, "hand": "high", "note": "reach up to a high shelf"},
	"search_body": {"clip": "Idle_Crouching",       "speed": 1.0, "dur": 2.5, "hand": "low",  "note": "kneel over a body"},
	"open_door":   {"clip": "Grab_Rifle_From_Back", "speed": 2.0, "dur": 1.0, "hand": "mid",  "note": "reach and push a door"},
	"hammer":      {"clip": "Attack_LightCombo01A", "speed": 0.8, "dur": 1.6, "hand": "mid",  "note": "nail a plank (sword swing as a stand-in)"},
	"stealth_kill": {"clip": "Attack_LightCombo01A", "speed": 1.4, "dur": 1.0, "hand": "mid",  "note": "quick strike from behind"},
}

# Plays an action on anything with an AnimationPlayer called `anim` (Actor, squad units, NPCs). Returns the seconds it lasts, or 0 for an unknown key.
static func play(actor: Object, key: String) -> float:
	if not T.has(key): return 0.0
	var a := actor.get("anim") as AnimationPlayer
	if a == null: return 0.0
	var r: Dictionary = T[key]
	a.play(r.clip as String, 0.15)
	a.speed_scale = r.speed as float
	return r.dur as float
