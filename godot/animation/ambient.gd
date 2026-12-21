extends RefCounted
# Idle pools and ambient actions for NPCs (squad, colonists, guards, civilians; backlog A9 additions). All data-driven: a new clip joins a
# pool or an ambient action by the WORDS in its file name, so uploading "Bored_Look_Around.fbx" is enough.
const ClipTable := preload("res://animation/clip_table.gd")

# The idle pool of each state: clips whose name holds one of these words (any gun class; armed idles also join "alert").
const STATE_WORDS := {
	"relaxed": ["relaxed", "lean", "stretch", "talk", "look_around", "idle_1", "idle_2", "idle_3", "breathing", "casual", "happy", "idle_looking"],
	"alert":   ["alert", "scan", "ready", "watch", "guard", "look_around", "rifle_idle_1", "pistol_idle_1"],
	"wounded": ["wounded", "injured", "limp", "hurt", "shuffle", "sway", "drunk", "pain"],
	"tired":   ["tired", "yawn", "exhaust", "rubbing", "sway", "drunk", "weary"],
	"afraid":  ["scared", "afraid", "fear", "cower", "panic", "shielding", "terrified", "shy"],
	"bored":   ["bored", "impatient", "look_around", "check", "rubbing", "kick", "waiting", "fidget"],
}
const DELAY_MIN := 8.0       # seconds standing still before a variation, random between these
const DELAY_MAX := 30.0
const BLEND := 0.3

# Ambient actions: any clip can get a behaviour even when no role exists for it. A caller (colony needs, a seat, a wall...) names the trigger
# when it asks `ambient_clip(names, key)`; the clip plays for dur seconds (or its own length if dur = 0) and blends back to the idle.
#   state: whose pool it belongs to   trigger: what makes it start (data for the caller)   words: clip name words   dur: [min, max] seconds
const AMBIENT := {
	"sit":      {"words": ["sit", "seated", "chair"],            "state": "tired",   "trigger": "near_seat_when_tired",  "dur": [20.0, 60.0], "loop": true},
	"lean":     {"words": ["lean", "leaning"],                   "state": "relaxed", "trigger": "near_wall_idle_long",   "dur": [15.0, 45.0], "loop": true},
	"drink":    {"words": ["drink", "drinking", "bottle"],       "state": "relaxed", "trigger": "thirst_need",           "dur": [0.0, 0.0],   "loop": false},
	"eat":      {"words": ["eat_", "eating"],                     "state": "relaxed", "trigger": "hunger_need",           "dur": [0.0, 0.0],   "loop": false},
	"talk":     {"words": ["talk", "talking", "conversation"],   "state": "relaxed", "trigger": "near_other_npc",        "dur": [8.0, 25.0],  "loop": true},
	"look":     {"words": ["look_", "looking", "scan"],    "state": "alert",   "trigger": "idle_long",             "dur": [0.0, 0.0],   "loop": false},
	"work":     {"words": ["work", "repair", "hammer", "craft", "farm_dig", "farm_plant", "farm_pull", "farm_pick", "farm_water", "farm_cow"], "state": "relaxed", "trigger": "work_order",            "dur": [10.0, 30.0], "loop": true},
	"harvest":  {"words": ["farm_pick"],                         "state": "relaxed", "trigger": "harvest_job",           "dur": [0.0, 0.0],   "loop": false},
	"plant":    {"words": ["farm_plant", "farm_dig"],            "state": "relaxed", "trigger": "planting_job",          "dur": [0.0, 0.0],   "loop": false},
	"weed":     {"words": ["farm_pull"],                         "state": "relaxed", "trigger": "weeding_job",           "dur": [0.0, 0.0],   "loop": false},
	"water":    {"words": ["farm_watering"],                     "state": "relaxed", "trigger": "watering_job",          "dur": [0.0, 0.0],   "loop": false},
	"milk":     {"words": ["farm_cow"],                          "state": "relaxed", "trigger": "animal_job",            "dur": [0.0, 0.0],   "loop": false},
	"dump":     {"words": ["wheelbarrow_dump"],                  "state": "relaxed", "trigger": "haul_job",              "dur": [0.0, 0.0],   "loop": false},
	# backpack stand-ins until real clips exist (docs/missing-assets.md): shrug it on / swing it off (shoulder equip), reach into it (grab from back)
	"pack_on":    {"words": ["equip_over_shoulder"], "state": "bored", "trigger": "gear", "dur": [0.0, 0.0], "loop": false},
	"pack_off":   {"words": ["equip_underarm"],      "state": "bored", "trigger": "gear", "dur": [0.0, 0.0], "loop": false},
	"pack_reach": {"words": ["grab_rifle_from_back"], "state": "bored", "trigger": "gear", "dur": [0.0, 0.0], "loop": false},
	"taunt":    {"words": ["taunt"],                             "state": "bored",   "trigger": "challenge_or_win",      "dur": [0.0, 0.0],   "loop": false},
	"dance":    {"words": ["dance", "dancing"],                  "state": "relaxed", "trigger": "celebration",           "dur": [10.0, 40.0], "loop": true},
	"cheer":    {"words": ["cheer", "celebrat", "victory"],      "state": "relaxed", "trigger": "win_or_kill",           "dur": [0.0, 0.0],   "loop": false},
	"cry":      {"words": ["cry", "sob", "grief"],               "state": "afraid",  "trigger": "friend_died",           "dur": [10.0, 30.0], "loop": true},
	"cold":     {"words": ["cold", "shiver", "freez"],           "state": "tired",   "trigger": "cold_weather",          "dur": [10.0, 40.0], "loop": true},
	"pray":     {"words": ["pray"],                              "state": "afraid",  "trigger": "grief_or_devotion",     "dur": [10.0, 30.0], "loop": true},
	"stretch":  {"words": ["stretch", "yawn"],                   "state": "tired",   "trigger": "just_woke_or_rested",   "dur": [0.0, 0.0],   "loop": false},
	"angry":    {"words": ["angry", "menacing", "tantrum"],      "state": "bored",   "trigger": "anger_or_insult",       "dur": [0.0, 0.0],   "loop": false},
	"beckon":   {"words": ["beckon"],                            "state": "relaxed", "trigger": "recruit_invite",        "dur": [0.0, 0.0],   "loop": false},
	"nod":      {"words": ["nod_"],                              "state": "relaxed", "trigger": "agree_or_thanks",       "dur": [0.0, 0.0],   "loop": false},
	"refuse":   {"words": ["refuse_"],                           "state": "afraid",  "trigger": "refuse_or_distrust",    "dur": [0.0, 0.0],   "loop": false},
	"plead":    {"words": ["plead"],                             "state": "afraid",  "trigger": "begging_for_help",      "dur": [0.0, 0.0],   "loop": false},
	"salute":   {"words": ["salute"],                            "state": "alert",   "trigger": "squad_bark_ack",        "dur": [0.0, 0.0],   "loop": false},
	"point":    {"words": ["point_"],                            "state": "alert",   "trigger": "squad_bark_target",     "dur": [0.0, 0.0],   "loop": false},
	"shrug":    {"words": ["shrug"],                             "state": "relaxed", "trigger": "dont_know",             "dur": [0.0, 0.0],   "loop": false},
	"calm":     {"words": ["calmdown"],                          "state": "alert",   "trigger": "calm_down_order",       "dur": [0.0, 0.0],   "loop": false},
	"roar":     {"words": ["roar"],                              "state": "alert",   "trigger": "boss_roar",             "dur": [0.0, 0.0],   "loop": false},
	"wave":     {"words": ["wave", "waving", "salute"],          "state": "relaxed", "trigger": "meet_friend",           "dur": [0.0, 0.0],   "loop": false},
}

static func _has(name: String, words: Array) -> bool:
	var n := ClipTable._norm(name)
	for w: String in words: if n.contains(w): return true
	return false

# The idle variations for a state: named clips + (for "alert") every armed idle of the gun class. The plain idle itself is not a variation.
static func pool(names: Array, state: String, wclass: String, base: String = "") -> Array:
	var out: Array = []
	for n: String in names:
		var cls := ClipTable.clip_class(n)
		if cls == "zombie" or cls == "farm": continue      # a zombie's or a farmer's clips are never a person's idle
		if n == base or not ClipTable.clip_roles(n).has("idle") and not _has(n, STATE_WORDS.get(state, [])): continue
		if _has(n, STATE_WORDS.get(state, [])) or (state == "alert" and cls == wclass and wclass != "unarmed"): out.append(n)
	out.sort()
	return out

# The clip for an ambient action key (or "" when none was uploaded): the first clip whose name holds one of the action's words.
static func ambient_clip(names: Array, key: String) -> String:
	if not AMBIENT.has(key): return ""
	var sorted := names.duplicate(); sorted.sort()
	for n: String in sorted:
		if _has(n, AMBIENT[key].words as Array): return n
	return ""

# A gesture for talking and recruiting: a random clip of the action ("beckon", "nod", "wave", "refuse", "plead", "point", "salute", "shrug", "calm").
# Returns the clip name ("" when none exists). Callers play it and wait for its length.
static func gesture_clip(names: Array, key: String, rng: RandomNumberGenerator = null) -> String:
	if not AMBIENT.has(key): return ""
	var l: Array = []
	for n: String in names:
		if _has(n, AMBIENT[key].words as Array): l.append(n)
	if l.is_empty(): return ""
	l.sort()
	return l[(rng.randi() if rng != null else randi()) % l.size()] as String

# One per character. tick() says when to start a variation; cancel() cuts it at once (orders, alerts, damage, moving).
class Director extends RefCounted:
	var rng := RandomNumberGenerator.new()
	var wait := 0.0
	var last := ""
	var until := 0.0           # seconds left of the variation being played (0 = none)
	func _init(seed_value: int = 0) -> void:
		if seed_value != 0: rng.seed = seed_value
		else: rng.randomize()
		_new_wait()
	func _new_wait() -> void: wait = rng.randf_range(DELAY_MIN, DELAY_MAX)
	func playing() -> bool: return until > 0.0
	func cancel() -> void:
		until = 0.0; _new_wait()
	# still: standing still right now. pool: the clips of the character's current state. length_of: seconds a clip lasts.
	# Returns the clip to start now, or "" (nothing to do, or one is still playing).
	func tick(dt: float, still: bool, pool_clips: Array, length_of: Callable) -> String:
		if not still: cancel(); return ""
		if until > 0.0:
			until -= dt
			if until <= 0.0: until = 0.0; _new_wait()
			return ""
		wait -= dt
		if wait > 0.0 or pool_clips.is_empty(): return ""
		var choices := pool_clips.filter(func(c): return c != last)
		if choices.is_empty(): choices = pool_clips
		last = choices[rng.randi() % choices.size()] as String
		until = maxf(length_of.call(last) as float, 0.5)
		return last
