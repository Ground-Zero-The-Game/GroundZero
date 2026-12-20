extends SceneTree
# Writes animation/intake_report.md: every clip in polygon_anims.res with its length, loop flag, root motion, the roles its name fits
# (clip_table.gd ROLE_RULES) and whether the game code plays that role yet. Run by animation/intake.sh after the bake.
const Art := preload("res://core/art.gd")
const ClipTable := preload("res://animation/clip_table.gd")
const Ambient := preload("res://animation/ambient.gd")
# Where the game plays each role today (the report prints this per clip).
const WHERE := {"idle": "player idle (all variants), NPC idle base", "walk": "player walk", "run": "player run", "sprint": "player sprint", "start_run": "player run start", "crouch_idle": "player crouch idle", "crouch_walk": "player crouch walk", "fire": "player walking with the gun up", "draw": "weapon switch (raise)", "holster": "weapon switch (lower)", "hit": "player flinch", "death": "player death (no direction)", "search": "player idle fidget, squad search_body", "loot": "squad work action loot", "open_door": "squad work action open_door", "hammer": "squad work action hammer", "melee": "squad work action stealth_kill", "aim": "authored aim, any gun class (hands kept)", "reload": "authored reload, any gun class (hands kept)", "recoil": "authored recoil on every shot, any gun class", "jump": "player jump (rising)", "fall": "player in the air", "turn": "player turning on the spot", "vault": "player vault over a low barrier", "climb": "player climb over a tall barrier", "strafe_l": "player strafe left (class clips only; generic Synty ones play by name)", "strafe_r": "player strafe right (class clips only)", "strafe_back": "player walking backward (class clips only)", "move": "player 8-way locomotion (by gait and direction, clip_meta.json)", "walk_arc": "player walking a curve (turning while moving; pistol, injured)", "run_arc": "player running a curve (pistol, injured)", "start_walk": "player setting off at a walk", "stop_walk": "player stopping from a walk", "jump_move": "player jumping while moving (forward / back)", "land": "player landing", "crouch_enter": "player kneeling down (pistol)", "crouch_exit": "player standing up from a kneel", "crouch_turn": "player turning on the spot crouched", "block": "player guarding with a melee weapon (right mouse)", "block_react": "player hit while guarding", "hit_heavy": "player takes a big blow", "taunt": "player taunt key (Z)", "attack": "melee swings by weapon weight, kick key (Q), run-jump lunge", "look": "idle variation", "wounded": "player hurt: limping idles, walks, runs, jumps, turns", "aim_crouch": "player aiming while crouched", "fire_pose": "player shooting from the hip (rifle)", "crawl": "zombie clip pool (not yet played: crawling uses its own pose)", "crawl_run": "zombie clip pool (not yet played)", "bite": "zombie idle pool (chewing)", "bite_kill": "zombie idle pool (neck bite)", "roar": "zombie idle pool (scream), NPC ambient roar", "death_slow": "zombie death variety", "work": "survivor idle busy-work, ambient work action", "harvest": "ambient action harvest", "plant": "ambient action plant", "weed": "ambient action weed", "water": "ambient action water", "milk": "ambient action milk", "dump": "ambient action dump", "salute": "gestures (recruit talk, emote key B)", "cheer": "emote key B, ambient cheer", "angry": "taunt, ambient angry", "dance": "emote key B"}
# roles the player/squad code already plays from the clip table (the rest are mapped, waiting for a game feature to call them)
const WIRED := ["variation", "idle", "walk", "run", "sprint", "start_run", "crouch_idle", "crouch_walk", "fire", "draw", "holster", "hit", "death", "search", "loot", "open_door", "hammer", "melee", "aim", "reload", "recoil", "jump", "fall", "turn", "vault", "climb", "strafe_l", "strafe_r", "strafe_back", "move", "walk_arc", "run_arc", "start_walk", "stop_walk", "jump_move", "land", "crouch_enter", "crouch_exit", "crouch_turn", "block", "block_react", "hit_heavy", "taunt", "attack", "look", "wounded", "aim_crouch", "fire_pose", "bite", "bite_kill", "roar", "death_slow", "work", "harvest", "plant", "weed", "water", "milk", "dump", "salute", "cheer", "angry", "dance"]

func _init() -> void:
	var lib := load(Art.ANIMS) as AnimationLibrary
	var names: Array = []
	for n in lib.get_animation_list(): names.append(String(n))
	names.sort()
	var rows := PackedStringArray()
	var unused := PackedStringArray()
	for n: String in names:
		var a := lib.get_animation(n)
		var travel := 0.0
		for i in a.get_track_count():
			if a.track_get_type(i) == Animation.TYPE_POSITION_3D and String(a.track_get_path(i)).ends_with(":Hips") and a.track_get_key_count(i) > 1:
				var p0: Vector3 = a.track_get_key_value(i, 0); var p1: Vector3 = a.track_get_key_value(i, a.track_get_key_count(i) - 1)
				travel = Vector2(p1.x - p0.x, p1.z - p0.z).length()
		var roles: Array = ClipTable.clip_roles(n)
		var cls := ClipTable.clip_class(n)
		var use := ""
		if roles.is_empty(): use = "UNUSED" + (" (" + String(ClipTable.UNUSED[n]) + ")" if ClipTable.UNUSED.has(n) else " (no role matched: rename it or add a rule)")
		else:
			var wired: Array = roles.filter(func(r): return WIRED.has(r))
			use = ", ".join(roles) + ("" if wired.size() == roles.size() else "  [not yet played by the game: " + ", ".join(roles.filter(func(r): return not WIRED.has(r))) + "]")
		var where: Array = []
		for r in roles: if WHERE.has(r): where.append(WHERE[r])
		for st: String in Ambient.STATE_WORDS.keys():
			if Ambient._has(n, Ambient.STATE_WORDS[st] as Array): where.append("NPC idle pool: " + st)
		for ak: String in Ambient.AMBIENT.keys():
			if Ambient._has(n, Ambient.AMBIENT[ak].words as Array): where.append("ambient action: %s (trigger %s)" % [ak, Ambient.AMBIENT[ak].trigger])
		var wtxt := "; ".join(where) if not where.is_empty() else ("not played yet: mapped role waits for a game feature" if not roles.is_empty() else "-")
		if roles.is_empty() and where.is_empty() and not ClipTable.UNUSED.has(n): unused.append(n)
		rows.append("| %s | %s | %.2f s | %s | %s | %s | %s |" % [n, cls, a.length, "loops" if a.loop_mode != Animation.LOOP_NONE else "once", "in place" if travel < 0.05 else "%.2f m" % travel, use, wtxt])
	var out := "# Animation intake report\n\nGenerated by `animation/intake.sh` from `polygon_anims.res`. %d clips.\n\n| clip | class | length | loop | root motion | roles | used where now |\n|---|---|---|---|---|---|---|\n" % names.size()
	out += "\n".join(rows) + "\n"
	if not unused.is_empty(): out += "\n## Unmatched clips (need a rename or a rule)\n" + ", ".join(unused) + "\n"
	var f := FileAccess.open("res://animation/intake_report.md", FileAccess.WRITE)
	f.store_string(out); f.close()
	print("INTAKE report: ", names.size(), " clips, ", unused.size(), " unmatched")
	quit()
