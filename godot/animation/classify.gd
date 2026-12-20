extends RefCounted
# Decides, for each Mixamo clip from the Drive packs, what it is: weapon class, roles, move direction, gait, tags. The bake (bake_anims.gd) calls this and writes
# animation/clip_meta.json, which ClipTable reads first (the name-word rules in clip_table.gd stay for the older clips). Data, not guesses at play time.
#
# Result keys: class (rifle pistol melee unarmed injured zombie farm), roles (list), dir (f b l r fl fr bl br, for moving clips), gait (walk run sprint crouch),
# arc ("l"/"r" is filled in later from the measured hip turn), tags (extra words: block, kick, combo, headshot, back, front, left, right, aim, look ...).
#
# direction words: forward/back/backward(s)/left/right. A bare "left strafe" is a sidestep: dir l.

static func _has(t: Array, w: String) -> bool: return t.has(w)
static func _any(t: Array, ws: Array) -> bool:
	for w: String in ws: if t.has(w): return true
	return false

static func _dir(t: Array) -> String:
	var f := _any(t, ["forward"]); var b := _any(t, ["back", "backward", "backwards"])
	var l := _has(t, "left"); var r := _has(t, "right")
	if b and l: return "bl"
	if b and r: return "br"
	if b: return "b"
	if f and l: return "fl"
	if f and r: return "fr"
	if l: return "l"
	if r: return "r"
	return "f"

static func _gait(t: Array) -> String:
	if _has(t, "sprint"): return "sprint"
	if _any(t, ["run", "running"]): return "run"
	if _any(t, ["walk", "walking"]): return "walk"
	return ""

static func classify(pack: String, title: String) -> Dictionary:
	var t: Array = []
	for w in title.to_lower().replace("(", " ").replace(")", " ").replace(".", " ").replace("_", " ").split(" ", false): t.append(w)
	var tags: Array = []
	var cls := "unarmed"
	match pack:
		"Pro_Rifle", "Rifle_8Way_Locomotion", "Shooter": cls = "rifle"
		"Pistol_Handgun_Locomotion": cls = "pistol"
		"Male_Injured": cls = "injured"
		"Scary_Zombie": cls = "zombie"
		"Farming": cls = "farm"
		"Pro_Melee_Axe": cls = "melee" if _has(t, "standing") else "unarmed"
	var roles: Array = []
	var dir := ""
	var gait := ""
	var crouch := _any(t, ["crouching", "kneeling", "kneel", "crouch"])
	var aim := _any(t, ["aiming", "aim"])
	var look := _any(t, ["looking"])
	# ---- zombie ----
	if cls == "zombie":
		if _has(t, "idle"): roles = ["idle"]
		elif _has(t, "scream"): roles = ["roar"]
		elif _has(t, "crawl"):
			roles = ["crawl"]
			if _has(t, "running"): roles = ["crawl", "crawl_run"]
		elif _has(t, "run"): roles = ["run"]; gait = "run"; dir = "f"
		elif _has(t, "walk"): roles = ["walk"]; gait = "walk"; dir = "f"
		elif _has(t, "attack"): roles = ["melee", "attack"]
		elif _has(t, "neck"): roles = ["bite", "bite_kill"]
		elif _has(t, "biting"): roles = ["bite"]
		elif _has(t, "death"): roles = ["death"]
		elif _has(t, "dying"): roles = ["death", "death_slow"]
		return {"class": cls, "roles": roles, "dir": dir, "gait": gait, "tags": tags}
	# ---- farm ----
	if cls == "farm":
		for tag: String in ["box", "holding", "wheelbarrow", "kneeling"]: if _has(t, tag): tags.append(tag)
		if _has(t, "idle"):
			roles = ["idle"]
			if _any(t, ["box", "holding"]): roles = ["idle", "carry_idle"]
		elif _any(t, ["walk"]):
			roles = ["walk"]; gait = "walk"; dir = "f"
			if _has(t, "arc"): roles = ["walk_arc"]; tags.append("arc")
			if _any(t, ["box", "holding", "wheelbarrow"]): roles.append("carry_walk")
		elif _has(t, "turn"):
			roles = ["turn"]
			if _any(t, ["box", "holding", "wheelbarrow"]): roles.append("carry_turn")
		elif _has(t, "dump"): roles = ["dump", "put_down"]
		elif _has(t, "milking"): roles = ["milk", "work"]
		elif _has(t, "dig"): roles = ["dig", "work", "place", "repair"]
		elif _has(t, "pick"): roles = ["harvest", "work", "pickup"]
		elif _has(t, "pull"): roles = ["pull", "work"]
		elif _has(t, "plant"): roles = ["plant", "work", "place"]
		elif _has(t, "watering"): roles = ["water", "work"]
		return {"class": cls, "roles": roles, "dir": dir, "gait": gait, "tags": tags}
	# ---- movement ----
	var turn := _has(t, "turn")
	var gt := _gait(t)
	var moving := (gt != "" or _has(t, "strafe")) and not _any(t, ["start", "stop", "jump", "death", "dying", "attack", "to"])
	if moving and (not turn or gt != ""):
		gait = gt
		if gait == "": gait = "run" if not _any(t, ["walk", "walking"]) else "walk"
		dir = _dir(t)
		var arc := ""
		if turn or _has(t, "arc"):      # walking or running along a curve
			arc = "l" if (_has(t, "left") and turn) else ("r" if (_has(t, "right") and turn) else "")
			if turn: dir = "b" if _any(t, ["back", "backward", "backwards"]) else "f"
			roles = ["walk_arc" if gait == "walk" else "run_arc"]
			tags.append("arc")
			if dir == "b": tags.append("back")
		elif _has(t, "strafe") and dir == "f": dir = "strafe"      # a sidestep whose side the name does not say: the bake measures it
		if roles.is_empty():
			if dir == "f": roles = ["crouch_walk" if (crouch and gait == "walk") else gait]
			elif dir == "strafe": roles = ["strafe_pending"]
			else: roles = ["move"]
			if dir == "l": roles.append("strafe_l")
			elif dir == "r": roles.append("strafe_r")
			elif dir == "b": roles.append("strafe_back")
		if crouch: tags.append("crouch")
		if cls == "injured": roles.append("wounded")
		return {"class": cls, "roles": roles, "dir": dir, "gait": gait, "tags": tags, "arc": arc}
	# ---- the rest ----
	if _has(t, "death") or _has(t, "dying"):
		roles = ["death"]
		if _has(t, "headshot"): tags.append("headshot")
		for tag: String in ["front", "back", "right", "left"]: if _has(t, tag): tags.append(tag)
		if crouch: tags.append("crouch")
		if _has(t, "walking"): tags.append("moving")
	elif _has(t, "block"):
		roles = ["block_react"] if _has(t, "react") else ["block"]
	elif _has(t, "idle"):
		roles = ["idle"]
		if crouch: roles = ["crouch_idle"]
		if aim: roles = ["aim"] if not crouch else ["crouch_idle", "aim_crouch"]
		if look: roles = ["idle", "look", "variation"]; tags.append("look")
		if _has(t, "hurting"): roles = ["idle", "wounded", "variation"]; tags.append("hurt")
		if _has(t, "stumble"): roles = ["idle", "wounded", "variation"]; tags.append("stumble")
		if _has(t, "wave"): roles = ["idle", "wounded", "variation", "salute"]; tags.append("wave")
		if cls == "injured" and roles == ["idle"]: roles = ["idle", "wounded"]
	elif _has(t, "react"):
		roles = ["hit", "hit_heavy"]
		if _has(t, "left"): tags.append("left")
		if _has(t, "right"): tags.append("right")
		if _has(t, "gut"): tags.append("front")
	elif _has(t, "disarm"):
		roles = ["holster"]; tags.append("over_shoulder" if _has(t, "over") else "underarm")
	elif _has(t, "equip"):
		roles = ["draw"]; tags.append("over_shoulder" if _has(t, "over") else "underarm")
	elif _has(t, "taunt"):
		roles = ["taunt", "angry"] if _has(t, "battlecry") else ["taunt", "cheer"]
	elif _has(t, "attack"):
		roles = ["melee", "attack"]
		for tag: String in ["kick", "combo", "360", "high", "low", "downward", "horizontal", "backhand", "jump"]: if _has(t, tag): tags.append(tag)
		if _has(t, "downward"): roles.append("hammer")      # an overhead blow also does for hammering planks and stakes
	elif _has(t, "jump"):
		roles = ["jump"]
		if _any(t, ["forward", "running"]):
			roles = ["jump_move"]; tags.append("forward")
		if _has(t, "backward"):
			roles = ["jump_move"]; tags.append("back")
		if _has(t, "up"): roles = ["jump"]
		if _has(t, "loop"): roles = ["fall"]
		if _has(t, "down"): roles = ["land"]
		if cls == "injured": roles.append("wounded")
	elif _has(t, "turn"):
		roles = ["turn"]
		dir = "l" if _has(t, "left") else "r"
		if crouch: roles = ["crouch_turn"]
		if cls == "injured": roles.append("wounded")
		if _any(t, ["backwards"]): tags.append("back")
	elif _has(t, "start"):
		roles = ["start_walk"]
		if _any(t, ["backward", "backwards"]): tags.append("back")
	elif _has(t, "stop"):
		roles = ["stop_walk"]
		if _any(t, ["backward", "backwards"]): tags.append("back")
	elif _has(t, "kneel") and _has(t, "stand"):
		roles = ["crouch_enter"] if (t.find("stand") < t.find("kneel")) else ["crouch_exit"]
	elif _has(t, "firing"):
		roles = ["fire_pose"]
	return {"class": cls, "roles": roles, "dir": dir, "gait": gait, "tags": tags}
