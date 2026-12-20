extends RefCounted
# Graphics quality presets (data). Pause menu button cycles them; the choice is saved in user://settings.cfg.
# High is how the game looked before presets existed.
const NAMES := ["Low", "Medium", "High"]
const PRESETS := [
	{"scale3d": 0.67, "atlas": 1024, "msaa": Viewport.MSAA_DISABLED, "fxaa": true, "splits": DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, "shadow_dist": 30.0,
	 "zombie_shadow": 0.0, "shadow_max": 0, "pop_cap": 25, "sim_per_zone": 70, "sim_near_max": 24, "anim_full": 6, "lod_dist": [8.0, 20.0, 40.0], "anim_hz": [0.0, 20.0, 12.0, 5.0]},
	{"scale3d": 0.85, "atlas": 2048, "msaa": Viewport.MSAA_DISABLED, "fxaa": true, "splits": DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, "shadow_dist": 60.0,
	 "zombie_shadow": 14.0, "shadow_max": 6, "pop_cap": 50, "sim_per_zone": 120, "sim_near_max": 40, "anim_full": 10, "lod_dist": [10.0, 25.0, 50.0], "anim_hz": [0.0, 30.0, 15.0, 6.0]},
	{"scale3d": 1.0, "atlas": 4096, "msaa": Viewport.MSAA_2X, "fxaa": false, "splits": DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, "shadow_dist": -1.0,
	 "zombie_shadow": 20.0, "shadow_max": 10, "pop_cap": 90, "sim_per_zone": 180, "sim_near_max": 60, "anim_full": 16, "lod_dist": [12.0, 30.0, 60.0], "anim_hz": [0.0, 30.0, 20.0, 8.0]},
]

# `scale` = 3D resolution scale (0.5..1); negative = the preset's own. Below 1 the 3D view renders smaller and FSR scales it up (UI stays sharp).
static func apply(root: Node, level: int, scale: float = -1.0) -> void:
	var p: Dictionary = PRESETS[clampi(level, 0, 2)]
	var vp := root.get_viewport()
	vp.msaa_3d = p["msaa"] as Viewport.MSAA
	var sc := clampf(scale if scale > 0.0 else (p["scale3d"] as float), 0.5, 1.0)
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if sc < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = sc
	vp.positional_shadow_atlas_size = p["atlas"] as int
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if (p["fxaa"] as bool) else Viewport.SCREEN_SPACE_AA_DISABLED
	for l: Node in root.get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		var light := l as DirectionalLight3D
		if not light.has_meta("gfx_dist"): light.set_meta("gfx_dist", light.directional_shadow_max_distance)   # remember the level's own value
		light.directional_shadow_mode = p["splits"] as DirectionalLight3D.ShadowMode
		var d := p["shadow_dist"] as float
		light.directional_shadow_max_distance = light.get_meta("gfx_dist") as float if d < 0.0 else minf(d, light.get_meta("gfx_dist") as float)
	var z := load("res://enemies/zombie.tres") as Resource                  # the one shared stats resource of all zombies
	z.set("pop_cap", p["pop_cap"]); z.set("shadow_range", p["zombie_shadow"]); z.set("shadow_max", p["shadow_max"]); z.set("anim_full", p["anim_full"])
	z.set("sim_near_max", p["sim_near_max"])
	var per_changed := (z.get("sim_per_zone") as int) != (p["sim_per_zone"] as int)
	z.set("sim_per_zone", p["sim_per_zone"])                                 # the street crowd's size per zone (x the zone's density): a preset number, like every other count
	if per_changed:
		var sim := root.get_tree().get_first_node_in_group("zombie_sim")
		if sim != null: sim.call("regenerate")
	z.set("lod_dist", PackedFloat32Array(p["lod_dist"])); z.set("anim_hz", PackedFloat32Array(p["anim_hz"]))
