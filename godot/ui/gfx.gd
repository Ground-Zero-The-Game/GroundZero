extends RefCounted
# Graphics quality presets (data). Pause menu button cycles them; the choice is saved in user://settings.cfg.
# High is how the game looked before presets existed.
const NAMES := ["Low", "Medium", "High"]
const PRESETS := [
	{"msaa": Viewport.MSAA_DISABLED, "fxaa": true, "splits": DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, "shadow_dist": 30.0,
	 "res": 0.8, "atlas": 2048, "zombie_shadow": 0.0, "shadow_max": 0, "anim_full": 4, "lod_dist": [5.0, 12.0, 25.0], "anim_hz": [0.0, 10.0, 6.0, 2.0]},
	{"msaa": Viewport.MSAA_DISABLED, "fxaa": true, "splits": DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, "shadow_dist": 60.0,
	 "res": 1.0, "atlas": 4096, "zombie_shadow": 14.0, "shadow_max": 6, "anim_full": 8, "lod_dist": [6.0, 14.0, 30.0], "anim_hz": [0.0, 15.0, 8.0, 3.0]},
	{"msaa": Viewport.MSAA_2X, "fxaa": false, "splits": DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, "shadow_dist": -1.0,
	 "res": 1.0, "atlas": 4096, "zombie_shadow": 20.0, "shadow_max": 10, "anim_full": 12, "lod_dist": [6.0, 16.0, 35.0], "anim_hz": [0.0, 15.0, 10.0, 3.0]},
]

static func apply(root: Node, level: int) -> void:
	var p: Dictionary = PRESETS[clampi(level, 0, 2)]
	var vp := root.get_viewport()
	vp.msaa_3d = p["msaa"] as Viewport.MSAA
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR; vp.scaling_3d_scale = p["res"] as float       # Low renders at 80% and scales up
	RenderingServer.directional_shadow_atlas_set_size(p["atlas"] as int, true)
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if (p["fxaa"] as bool) else Viewport.SCREEN_SPACE_AA_DISABLED
	for l: Node in root.get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		var light := l as DirectionalLight3D
		if not light.has_meta("gfx_dist"): light.set_meta("gfx_dist", light.directional_shadow_max_distance)   # remember the level's own value
		light.directional_shadow_mode = p["splits"] as DirectionalLight3D.ShadowMode
		var d := p["shadow_dist"] as float
		light.directional_shadow_max_distance = light.get_meta("gfx_dist") as float if d < 0.0 else minf(d, light.get_meta("gfx_dist") as float)
	var z := load("res://enemies/zombie.tres") as Resource                  # the one shared stats resource of all zombies
	z.set("shadow_range", p["zombie_shadow"]); z.set("shadow_max", p["shadow_max"]); z.set("anim_full", p["anim_full"])
	z.set("lod_dist", PackedFloat32Array(p["lod_dist"])); z.set("anim_hz", PackedFloat32Array(p["anim_hz"]))
