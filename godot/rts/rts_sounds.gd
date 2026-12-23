extends Node
# RTS interface sounds (selection and move feedback), played through the shared ui/sfx.gd. The keys below are registered as synthesised
# placeholders; recorded clips are a data change (a "clip" path in the row). Volume trim lives in rts/rts.tres (sound_db).
const Sfx := preload("res://ui/sfx.gd")
const KEYS := {&"select": "rts_select", &"order": "rts_move_ack", &"cancel": "ui_back", &"build": "rts_build"}
const ROWS := {
	"rts_select": {"bus": "SFX", "db": 0.0, "tone": [1100.0, 0.035]},
	"rts_move_ack": {"bus": "SFX", "db": 0.0, "tone": [880.0, 0.08]},
	"rts_build": {"bus": "SFX", "db": 0.0, "tone": [520.0, 0.09]},
}
var ctl: Node
var _last: Dictionary = {}                 # key -> last play time (ms): a whole squad confirming does not stack one sound per unit
var plays: int = 0

func setup(c: Node) -> void:
	ctl = c
	Sfx.setup(c.get("main") as Node)                                 # no-op when main already made the pool
	for k: String in ROWS:
		if not Sfx.has(k): Sfx.register(k, ROWS[k])                  # a row someone else set (with a real clip) is kept

func play(key: StringName) -> void:
	if not KEYS.has(key): return
	var now := Time.get_ticks_msec()
	if now - (_last.get(key, -1000) as int) < 90: return
	_last[key] = now
	var db := (ctl.get("stats").get("sound_db") as float) if ctl != null and ctl.get("stats") != null else -12.0
	Sfx.play(KEYS[key] as String, db, randf_range(0.97, 1.03)); plays += 1
