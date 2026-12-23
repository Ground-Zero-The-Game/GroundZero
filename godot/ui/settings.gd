extends RefCounted
# All player settings as data: key -> {section, default}. Saved to user://settings.cfg, applied on launch by pause.gd.
# Other sections in the file (e.g. [atmosphere]) are preserved. Read values with `settings.v["fov"]` or `pause_menu.fov`.
const PATH := "user://settings.cfg"
const DEFS := {
	"quality": {"section": "graphics", "key": "quality2", "default": 1},       # 0 Low, 1 Medium, 2 High (ui/gfx.gd)
	"render_scale": {"section": "graphics", "key": "render_scale", "default": 0.85},   # 3D resolution scale; picking a preset sets it
	"view_distance": {"section": "graphics", "key": "view_distance", "default": 1500.0},
	"shadows": {"section": "graphics", "key": "shadows", "default": true},
	"master": {"section": "audio", "key": "volume", "default": 0.5},
	"music": {"section": "audio", "key": "music", "default": 1.0},
	"sfx": {"section": "audio", "key": "sfx", "default": 1.0},
	"ambient": {"section": "audio", "key": "ambient", "default": 1.0},
	"ui": {"section": "audio", "key": "ui", "default": 1.0},
	"mouse_sens": {"section": "input", "key": "mouse_sens", "default": 1.0},
	"fov": {"section": "input", "key": "fov", "default": 70.0},
	"invert_y": {"section": "input", "key": "invert_y", "default": false},
	"crosshair": {"section": "hud", "key": "crosshair", "default": 0},         # 0 Cross, 1 Dot, 2 Off
	"compass": {"section": "hud", "key": "compass", "default": true},          # heading strip at the top (not in RTS view)
	"hint": {"section": "hud", "key": "hint", "default": true},                # compact controls line (F1)
	"ui_scale": {"section": "access", "key": "ui_scale", "default": 1.0},
	"colorblind": {"section": "access", "key": "colorblind", "default": false},
	"subtitles": {"section": "access", "key": "subtitles", "default": true},     # sound captions ([Gunshot] ...)
	"minimap": {"section": "hud", "key": "minimap", "default": true},
	"aim_toggle": {"section": "input", "key": "aim_toggle", "default": false},   # false = hold RMB to aim
}
var v: Dictionary = {}

func _init() -> void:
	for k: String in DEFS: v[k] = (DEFS[k] as Dictionary)["default"]
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK: return
	for k: String in DEFS:
		var d: Dictionary = DEFS[k]
		var val: Variant = cf.get_value(d["section"] as String, d["key"] as String, d["default"])
		if typeof(val) == typeof(d["default"]): v[k] = val          # ignore a wrong-typed value from a hand-edited file

func save() -> void:
	var cf := ConfigFile.new(); cf.load(PATH)      # keep other sections
	for k: String in DEFS:
		var d: Dictionary = DEFS[k]
		cf.set_value(d["section"] as String, d["key"] as String, v[k])
	cf.save(PATH)

func reset() -> void:
	for k: String in DEFS: v[k] = (DEFS[k] as Dictionary)["default"]
