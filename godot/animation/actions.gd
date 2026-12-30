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
	"hammer":      {"role": "hammer", "cls": "melee", "clip": "Attack_LightCombo01A", "speed": 1.0, "dur": 1.6, "hand": "mid",  "note": "nail a plank or drive a stake: the axe pack's overhead blow"},
	# builders (docs/design-procedural-barricades.md): pick up a sandbag, carry it, put it down, dig / stack it
	"pickup":      {"role": "pickup", "cls": "farm", "clip": "Idle_Crouching", "speed": 1.2, "dur": 2.0, "hand": "low", "note": "bend down and pick something up (Farm_Pick_Fruit x3)"},
	"carry_idle":  {"role": "carry_idle", "cls": "farm", "clip": "Idle_Standing", "speed": 1.0, "dur": 3.0, "hand": "mid", "note": "stand holding a load (loops)"},
	"carry_walk":  {"role": "carry_walk", "cls": "farm", "clip": "Walk_F", "speed": 1.0, "dur": 3.0, "hand": "mid", "note": "walk holding a load (Farm_Holding_Walk, box, wheelbarrow; loops, scale by speed / its meta speed)"},
	"place":       {"role": "place", "cls": "farm", "clip": "Idle_Crouching", "speed": 1.2, "dur": 2.5, "hand": "low", "note": "crouch and set / plant it down (Farm_Plant_A_Plant, plant tree, dig and plant)"},
	"put_down":    {"role": "put_down", "cls": "farm", "clip": "Idle_Crouching", "speed": 1.0, "dur": 2.0, "hand": "low", "note": "tip a load out (wheelbarrow dump)"},
	# zombies (the Zombies thread calls these): Actions.play(zombie, "zombie_scream") returns how long it lasts
	"zombie_scream":    {"role": "roar", "cls": "zombie", "clip": "Idle_Standing", "speed": 1.0, "dur": 2.8, "hand": "mid", "note": "scream when it spots you (Zombie_Scream)"},
	"zombie_bite":      {"role": "bite", "cls": "zombie", "clip": "Idle_Standing", "speed": 1.0, "dur": 4.0, "hand": "low", "note": "feeding (Zombie_Biting x2)"},
	"zombie_neck_bite": {"role": "bite_kill", "cls": "zombie", "clip": "Idle_Standing", "speed": 1.0, "dur": 4.0, "hand": "mid", "note": "the kill on a grabbed victim (Zombie_Neck_Bite)"},
	"zombie_crawl":     {"role": "crawl", "cls": "zombie", "clip": "Idle_Standing", "speed": 1.0, "dur": 5.0, "hand": "low", "note": "dragging itself along (Zombie_Crawl, loops; scale by speed / its meta speed)"},
	"zombie_crawl_run": {"role": "crawl_run", "cls": "zombie", "clip": "Idle_Standing", "speed": 1.0, "dur": 1.0, "hand": "low", "note": "a fast crawl (Zombie_Running_Crawl, loops)"},
	# zombies going over obstacles: the packs have no zombie vault/climb clip, so they reuse the human one (role vault/climb; Jump_Idle stand-in until real clips arrive). dur matches player/vault.gd CLASSES.
	"zombie_vault": {"role": "vault", "clip": "Jump_Idle", "speed": 1.0, "dur": 0.75, "hand": "mid", "note": "hop a low barrier (same clip as the human vault)"},
	# PLACEHOLDER (docs/missing-assets.md): a zombie hop with tucked legs does not exist in the packs; the human jump clip at a snappier pace stands in until a real clip arrives.
	"zombie_hop":   {"role": "jump", "clip": "Jump_Idle", "speed": 1.3, "dur": 0.6, "hand": "mid", "placeholder": true, "note": "hop over a low obstacle (stand-in: the human jump, straight legs)"},
	"zombie_climb": {"role": "climb", "clip": "Jump_Idle", "speed": 0.7, "dur": 1.5, "hand": "high", "note": "pull up and over a tall one (same clip as the human climb)"},
	# zombie hit / death variety from the human packs (zombie.gd keeps them in its slim library). "from" = the side the blow comes from. Zombies decide when to use them.
	"zombie_hit_gut":   {"clip": "Melee_Standing_React_Large_Gut", "speed": 1.0, "dur": 1.2, "hand": "mid", "note": "doubles over from a heavy body blow"},
	"zombie_hit_left":  {"clip": "Melee_Standing_React_Large_From_Left", "speed": 1.0, "dur": 1.2, "hand": "mid", "note": "staggers from a big blow from the left"},
	"zombie_hit_right": {"clip": "Melee_Standing_React_Large_From_Right", "speed": 1.0, "dur": 1.2, "hand": "mid", "note": "staggers from a big blow from the right"},
	"zombie_death_front": {"clip": "Rifle_Death_From_The_Front", "speed": 1.0, "dur": 2.5, "hand": "low", "note": "shot from the front: falls backward"},
	"zombie_death_back":  {"clip": "Rifle_Death_From_The_Back", "speed": 1.0, "dur": 2.5, "hand": "low", "note": "shot from behind: falls forward"},
	"zombie_death_right": {"clip": "Rifle_Death_From_Right", "speed": 1.0, "dur": 2.5, "hand": "low", "note": "shot from the right"},
	"zombie_death_head_front": {"clip": "Rifle_Death_From_Front_Headshot", "speed": 1.0, "dur": 2.5, "hand": "low", "note": "headshot from the front"},
	"zombie_death_head_back":  {"clip": "Rifle_Death_From_Back_Headshot", "speed": 1.0, "dur": 2.5, "hand": "low", "note": "headshot from behind"},
	# barricade board-up (hammer a plank over a window or door): no hammering clip in the packs, so the axe pack's light swings at a faster pace repeat for `dur` seconds (the caller loops the clip while it works)
	"board_up":    {"clip": "Melee_Standing_Melee_Attack_Downward", "speed": 1.6, "dur": 4.0, "hand": "mid", "span": [0.45, 1.25], "reach": 1.0, "note": "nail a plank over an opening: the overhead downward blow, only its raise-strike-recover part (the clip's own start and end are a long ready stance and a step back), looped by calling Actions.loop_tick while working; stand `reach` metres from the board; stand-in until a hammering clip arrives"},
	"board_up_low": {"role": "repair", "cls": "farm", "clip": "Idle_Crouching", "speed": 1.2, "dur": 4.0, "hand": "low", "note": "kneel and nail a low plank / sandbag line"},
	"repair":      {"role": "repair", "cls": "farm", "clip": "Idle_Crouching", "speed": 1.0, "dur": 4.0, "hand": "low", "note": "dig / stack / pack earth (Farm_Dig_And_Plant_Seeds)"},
	"stealth_kill": {"role": "melee", "clip": "Attack_LightCombo01A", "speed": 1.4, "dur": 1.0, "hand": "mid",  "note": "quick strike from behind"},
}

# When the blow of a repeating action lands, in seconds from the start: the clip's measured contact time (clip_meta "contact" / tuning melee_contact) divided by the speed,
# then once per clip length. Callers spawn the nail / thud / plank-settle at these moments so the hammer hand and the board agree. [] for an action with no measured contact.
static func strike_times(key: String) -> Array:
	if not T.has(key): return []
	var r: Dictionary = T[key]
	var c := r.get("clip", "") as String
	var ct: float = float(ClipTable.META.get(c, {}).get("contact", ClipTable.MELEE_CONTACT.get(c, -1.0)))
	if ct < 0.0: return []
	var spd := r.speed as float
	var out: Array = []
	var start := 0.0
	var period := 1.0
	var lib := load("res://core/art.gd").get("ANIMS") as String
	var al := load(lib) as AnimationLibrary
	if al != null and al.has_animation(c): period = al.get_animation(c).length
	if r.has("span"): start = (r.span as Array)[0] as float; period = ((r.span as Array)[1] as float) - start
	var t := (ct - start) / spd
	while t < (r.dur as float):
		if t >= 0.0: out.append(t)
		t += period / spd
	return out

# For an action with a "span": call this every frame while it is running; when the clip passes the end of the span it jumps back to the start, so a short blow repeats.
static func loop_tick(actor: Object, key: String) -> void:
	if not T.has(key) or not (T[key] as Dictionary).has("span"): return
	var a := actor.get("anim") as AnimationPlayer
	if a == null or a.current_animation != (T[key] as Dictionary).clip: return
	var sp: Array = (T[key] as Dictionary).span
	if a.current_animation_position >= (sp[1] as float) or a.current_animation_position < (sp[0] as float) - 0.05: a.seek(sp[0] as float, true)

# Plays an action on anything with an AnimationPlayer called `anim` (Actor, squad units, NPCs). Returns the seconds it lasts, or 0 for an unknown key.
static func play(actor: Object, key: String, wclass: String = "unarmed") -> float:
	if not T.has(key): return 0.0
	var a := actor.get("anim") as AnimationPlayer
	if a == null: return 0.0
	var r: Dictionary = T[key]
	var names: Array = []
	for n in a.get_animation_list(): names.append(String(n))
	if r.has("cls"):      # clips of one class the packs made for this job (farm: builders and carriers; melee: the overhead blow)
		var l := ClipTable.class_clips(names, r.role as String, r.cls as String)
		if not l.is_empty():
			var c := l[randi() % l.size()] as String
			a.play(c, 0.15); a.speed_scale = r.speed as float
			return minf(a.get_animation(c).length / (r.speed as float), 99.0) if not r.has("max") else minf(a.get_animation(c).length / (r.speed as float), r.max as float)
	var clip := ClipTable.role_clip(names, r.get("role", "") as String, wclass) if r.has("role") else ""      # an uploaded clip for the job beats the placeholder
	var own := clip != "" and (ClipTable.clip_class(clip) == wclass or ClipTable.clip_class(clip) == "unarmed")      # not another class's clip by fallback (a rifle fidget is not a body search)
	a.play(clip if own else r.clip as String, 0.15)
	a.speed_scale = r.speed as float
	if r.has("span"): a.seek((r.span as Array)[0] as float, true)
	return r.dur as float
