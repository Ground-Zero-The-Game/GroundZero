extends RefCounted
# Graphics quality presets (data). Pause menu button cycles them; the choice is saved in user://settings.cfg.
# High is how the game looked before presets existed.
const NAMES := ["Low", "Medium", "High"]
const PRESETS := [
	{"msaa": Viewport.MSAA_DISABLED, "fxaa": true, "splits": DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, "shadow_dist": 30.0,
	 "zombie_shadow": 0.0, "anim_mid": 10.0, "anim_far": 4.0, "lod_mid": 15.0, "lod_far": 30.0},
	{"msaa": Viewport.MSAA_DISABLED, "fxaa": true, "splits": DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, "shadow_dist": 60.0,
	 "zombie_shadow": 14.0, "anim_mid": 15.0, "anim_far": 5.0, "lod_mid": 18.0, "lod_far": 38.0},
	{"msaa": Viewport.MSAA_2X, "fxaa": false, "splits": DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, "shadow_dist": -1.0,
	 "zombie_shadow": 20.0, "anim_mid": 15.0, "anim_far": 6.0, "lod_mid": 22.0, "lod_far": 45.0},
]

static func apply(root: Node, level: int) -> void:
	var p: Dictionary = PRESETS[clampi(level, 0, 2)]
	var vp := root.get_viewport()
	vp.msaa_3d = p["msaa"] as Viewport.MSAA
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if (p["fxaa"] as bool) else Viewport.SCREEN_SPACE_AA_DISABLED
	for l: Node in root.get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		var light := l as DirectionalLight3D
		if not light.has_meta("gfx_dist"): light.set_meta("gfx_dist", light.directional_shadow_max_distance)   # remember the level's own value
		light.directional_shadow_mode = p["splits"] as DirectionalLight3D.ShadowMode
		var d := p["shadow_dist"] as float
		light.directional_shadow_max_distance = light.get_meta("gfx_dist") as float if d < 0.0 else minf(d, light.get_meta("gfx_dist") as float)
	var z := load("res://enemies/zombie.tres") as Resource                  # the one shared stats resource of all zombies
	z.set("shadow_range", p["zombie_shadow"]); z.set("anim_hz_mid", p["anim_mid"]); z.set("anim_hz_far", p["anim_far"])
	z.set("lod_mid", p["lod_mid"]); z.set("lod_far", p["lod_far"])
