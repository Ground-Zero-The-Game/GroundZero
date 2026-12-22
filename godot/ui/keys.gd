extends RefCounted
# Input actions as data. Defaults here; the player's own choices are saved in user://settings.cfg [keys].
# Gameplay code asks `Input.is_action_pressed("fire")` / `event.is_action_pressed("reload")`: never raw keys.
# Settings > Controls lists ACTIONS and rebinds them. Esc, M, F1, F3 and F8 stay fixed (system keys, listed there as read-only).
# Entry: [action, label, default events]. An event is "k:<KEY_ constant name>" or "m:<MOUSE_BUTTON number>".
const ACTIONS := [
	["move_fwd", "Move forward", ["k:W"]], ["move_back", "Move back", ["k:S"]], ["move_left", "Move left", ["k:A"]], ["move_right", "Move right", ["k:D"]],
	["sprint", "Sprint", ["k:SHIFT"]], ["walk", "Walk slowly", ["k:ALT"]], ["crouch", "Crouch", ["k:CTRL", "k:C"]], ["jump", "Jump", ["k:SPACE"]],
	["fire", "Fire", ["m:1"]], ["aim", "Aim", ["m:2"]], ["reload", "Reload", ["k:R"]], ["suppressor", "Suppressor", ["k:T"]],
	["view", "View (first / third person)", ["k:V"]], ["rts", "RTS view", ["k:TAB"]], ["inventory", "Inventory", ["k:I"]], ["interact", "Interact / search", ["k:E"]], ["log", "Message log", ["k:L"]], ["objectives", "Objectives", ["k:O"]],
	["weapon_1", "Weapon 1", ["k:1"]], ["weapon_2", "Weapon 2", ["k:2"]], ["weapon_3", "Weapon 3", ["k:3"]],
	["weapon_4", "Weapon 4", ["k:4"]], ["weapon_5", "Weapon 5", ["k:5"]],
	["weapon_6", "Weapon 6", ["k:6"]], ["weapon_7", "Weapon 7", ["k:7"]], ["weapon_8", "Weapon 8", ["k:8"]], ["weapon_9", "Weapon 9", ["k:9"]], ["weapon_10", "Weapon 10", ["k:0"]],
	["rts_hold", "RTS: hold position", ["k:H"]], ["rts_stop", "RTS: stop", ["k:X"]], ["rts_amove", "RTS: attack-move", ["k:F"]],
	["rts_patrol", "RTS: patrol", ["k:P"]], ["rts_ambush", "RTS: ambush", ["k:U"]], ["rts_build", "RTS: build a sandbag line", ["k:B"]], ["rts_formation", "RTS: cycle formation", ["k:G"]],
	["rts_select_all", "RTS: select whole squad", ["k:BACKSPACE"]],
	["prone", "Prone (lie down / get up)", ["k:Y"]], ["lean_l", "Lean / peek left (hold)", ["k:BracketLeft"]], ["lean_r", "Lean / peek right (hold)", ["k:BracketRight"]], ["kick", "Kick", ["k:Q"]], ["taunt", "Taunt", ["k:Z"]], ["emote", "Emote (wave, nod, point, cheer, dance...)", ["k:B"]],
	["edit_mode", "Map editor on / off", ["k:F10"]], ["edit_play", "Map editor: play from cursor", ["k:F9"]],
	["reload_data", "Dev: reload data files", ["k:F4"]], ["god_mode", "Dev: god mode on / off", ["k:F11"]], ["capture_hide_ui", "Capture: hide / show all UI", ["k:F7"]], ["capture_shot", "Capture: save a screenshot", ["k:F6"]],
]
const FIXED := [["Pause / settings", "Esc"], ["Mute", "M"], ["Controls hint on / off", "F1"], ["Hide the HUD (screenshots)", "F2"], ["Performance overlay", "F3"], ["Bug report", "F8"]]
const PATH := "user://settings.cfg"
static var _ready_done := false

static func _make(code: String) -> InputEvent:
	var kind := code.substr(0, 1); var v := code.substr(2)
	if kind == "m":
		var m := InputEventMouseButton.new(); m.button_index = v.to_int() as MouseButton; return m
	var k := InputEventKey.new(); var kc := OS.find_keycode_from_string(v)
	k.physical_keycode = kc; return k

static func default_of(action: String) -> Array:
	for a: Array in ACTIONS:
		if a[0] == action: return a[2] as Array
	return []

# Creates the actions (idempotent) and applies saved bindings. Call once at startup.
static func setup() -> void:
	if _ready_done: return
	_ready_done = true
	var cf := ConfigFile.new(); cf.load(PATH)
	for a: Array in ACTIONS:
		var name := a[0] as String
		if not InputMap.has_action(name): InputMap.add_action(name)
		bind(name, cf.get_value("keys", name, a[2]) as Array)

# Replaces all events of an action.
static func bind(action: String, codes: Array) -> void:
	InputMap.action_erase_events(action)
	for c in codes: InputMap.action_add_event(action, _make(c as String))

# The codes currently bound to `action`, in the same text form.
static func codes_of(action: String) -> Array:
	var out: Array = []
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey: out.append("k:" + OS.get_keycode_string((ev as InputEventKey).physical_keycode))
		elif ev is InputEventMouseButton: out.append("m:%d" % (ev as InputEventMouseButton).button_index)
	return out

static func code_of_event(e: InputEvent) -> String:
	if e is InputEventKey: return "k:" + OS.get_keycode_string((e as InputEventKey).physical_keycode if (e as InputEventKey).physical_keycode != 0 else (e as InputEventKey).keycode)
	if e is InputEventMouseButton: return "m:%d" % (e as InputEventMouseButton).button_index
	return ""

static func label_of(codes: Array) -> String:
	var parts: PackedStringArray = []
	for c in codes:
		var s := c as String
		if s.begins_with("m:"): parts.append(["", "Left mouse", "Right mouse", "Middle mouse", "Wheel up", "Wheel down"][clampi(s.substr(2).to_int(), 0, 5)] as String)
		else: parts.append(s.substr(2))
	return " / ".join(parts)

# Key prompt icon (ui/art/icons/key_*.png) for a binding, or "" when the key is just shown as text.
const PROMPT_ICONS := {"m:1": "key_mouse_left", "m:2": "key_mouse_right", "m:3": "key_mouse_middle", "k:Tab": "key_tab", "k:Space": "key_space", "k:Enter": "key_enter"}
static func prompt_icon(codes: Array) -> String:
	return PROMPT_ICONS.get(codes[0] as String, "") as String if codes.size() > 0 else ""

static func save_all() -> void:
	var cf := ConfigFile.new(); cf.load(PATH)
	for a: Array in ACTIONS: cf.set_value("keys", a[0] as String, codes_of(a[0] as String))
	cf.save(PATH)

static func reset_all() -> void:
	for a: Array in ACTIONS: bind(a[0] as String, a[2] as Array)
