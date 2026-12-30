extends Node
# Atmosphere (thread GZ · Atmosphere). Time of day and street lamps. Data: atmosphere.tres (atmo_data.gd).
# Hook: main.gd adds one Atmosphere after the level. It only READS the level's environment and sun lights and nudges
# them when the clock is scrubbed; at the default time it leaves the level's own look untouched.
# Debug keys: [ and ] scrub the clock back / forward (hold Shift: faster), \ returns to the default golden hour.
# Env var GZ_TOD=<hour> starts at that hour (for screenshots).
const Data := preload("res://atmosphere/atmo_data.gd")
const Ambient := preload("res://atmosphere/ambient.gd")
const Weather := preload("res://atmosphere/weather.gd")
const Godrays := preload("res://atmosphere/godrays.gd")
const Skyfx := preload("res://atmosphere/skyfx.gd")
const Windows := preload("res://atmosphere/windows.gd")
const AmbientFx := preload("res://atmosphere/fx.gd")
const Ufo := preload("res://atmosphere/ufo.gd")
const RtsMist := preload("res://atmosphere/rtsmist.gd")
const WaterMist := preload("res://atmosphere/watermist.gd")
const Wind := preload("res://atmosphere/wind.gd")
const Blast := preload("res://atmosphere/blast.gd")
const HALO_SHADER := preload("res://atmosphere/halo.gdshader")
const POOL_SHADER := preload("res://atmosphere/pool.gdshader")
const DATA_PATH := "res://atmosphere/atmosphere.tres"

var data: Resource
var hour: float = 18.0
var touched: bool = false            # the clock moved: from now on we drive the environment
var lamp_level: float = 0.0          # 0..1 how much the lamps are lit right now

var _env: Environment
var _key: DirectionalLight3D         # warm, shadow-casting
var _fill: DirectionalLight3D        # cool fill
var _base: Dictionary = {}           # the level's own values, captured at start
var _keys: Array = []                # data.keys merged over the baseline, sorted by time
var _lamps: Array[Dictionary] = []   # {pos, color, works, flicker, phase}
var _halo_mat: ShaderMaterial
var _lights: Array[SpotLight3D] = []
var _pick_timer: float = 0.0
var _label: Label
var _label_t: float = 0.0
var auto_cycle: bool = false         # the day/night cycle runs (off by default)
var cycle_minutes: float = 20.0       # real minutes for 24 game hours while the cycle runs
var _wx_button: Button
var _hour_label: Label
var _auto_box: CheckButton
var _slider: HSlider
var _speed_label: Label
var _syncing: bool = false
var _dome_node: MeshInstance3D       # the sky dome mesh: hidden when its weight is 0 (its baked sun disc would hang in the sky)
var _dome: StandardMaterial3D        # Synty's painted sky dome (additive): tinted and turned with the time of day
var _fog_mult: float = 1.0
var _last_em: float = 1.0
var _auto_wx: bool = true
var _dome_x0: float = 0.24
var ambient: Node
var weather: Node
var godrays: Node
var skyfx: Node
var fx: Node
var ufo: Node
var rtsmist: Node
var watermist: Node
var wind_sway: Node
var blaster: Node
var lamp_look: int = 0               # 0 blue-white (default), 1 warm sodium
var fog_level: int = 2              # street fog: 0 off, 1 light (distances x1.8), 2 full (Pause > Graphics, F5)
var fog_dist: float = 1.0            # Fog distance slider (multiplier on the preset's fog end)
var fog_vis_eff: float = 40.0        # metres: eye-level visibility in the street fog right now (A12)
var fog_end_eff: float = 300.0       # metres: where fog is fully opaque right now (shared with World: main.get_meta("fog_end"))
var fog_look: int = 0                # 0 auto (blue; warm gold at golden hour), 1 blue, 2 white, 3 grey
var motion: float = 0.25             # Calm slider: 0 still .. 1 lively
var reduce_motion: bool = false
var fog_mode: int = 0                # 0 auto (by preset), 1 off, 2 simple, 3 volumetric
var _reload_hooked: bool = false
var _gfx_menu_done: bool = false
var sky_radius: float = 900.0         # sky objects (dome, sun/moon sphere) are drawn inside this radius so the camera far clip (fog end) never cuts them
var _weird: bool = true
var _fog_sig: int = 0
var _env_sig: int = 0
var _prewarm_frames: int = 0
var _prewarm_saved: Array = []
var _far_in: float = 0.0
var _dbg_seen: Dictionary = {}
var _halo_mm: MultiMesh
var _pool_mat: ShaderMaterial
var _pool_mm: MultiMesh
var _vignette: ColorRect
var _quality: int = -1
var _bg_mode: Environment.BGMode = Environment.BG_CLEAR_COLOR

func _ready() -> void:
	_add_editor_watch()
	data = load(DATA_PATH)
	hour = data.get("default_time") as float
	cycle_minutes = (data.get("day_seconds") as float) / 60.0 if (data.get("day_seconds") as float) > 0.0 else cycle_minutes
	auto_cycle = (data.get("day_seconds") as float) > 0.0
	motion = data.get("motion_default") as float
	_load_settings()
	if OS.has_environment("GZ_FOGDIST"): fog_dist = OS.get_environment("GZ_FOGDIST").to_float()
	if OS.has_environment("GZ_FOG"): fog_look = ["auto", "blue", "white", "grey"].find(OS.get_environment("GZ_FOG")); touched = true
	if OS.has_environment("GZ_LAMP"): lamp_look = 1 if OS.get_environment("GZ_LAMP") == "warm" else 0
	if OS.has_environment("GZ_TOD"):
		hour = OS.get_environment("GZ_TOD").to_float(); touched = true
	var level: Node = get_parent().get("level") as Node
	if level == null: return
	var we := _find(level, "WorldEnvironment") as WorldEnvironment
	if we != null: _env = we.environment
	for l: Node in level.find_children("*", "DirectionalLight3D", true, false):
		var dl := l as DirectionalLight3D
		if _key == null or (dl.shadow_enabled and not _key.shadow_enabled): _key = dl
	for l: Node in level.find_children("*", "DirectionalLight3D", true, false):
		if l != _key: _fill = l as DirectionalLight3D
	# the pack demo scene's sun has tiny shadow biases (converted from Unity, 0.045 / 0.2): at a low sun that stripes the streets (shadow acne)
	if _key != null:
		_key.shadow_bias = data.get("sun_shadow_bias") as float; _key.shadow_normal_bias = data.get("sun_shadow_normal_bias") as float
		_key.directional_shadow_blend_splits = true
	_capture_base()
	_build_keys()
	var city := level.get("city") as Node
	if city != null: _scan_lamps(city)
	_build_halos()
	_build_lights()
	ambient = Ambient.new(); add_child(ambient); ambient.call("setup", data, self)
	var win := Windows.new(); add_child(win); win.call("setup", data, self, city)
	fx = AmbientFx.new(); add_child(fx); fx.call("setup", data, self, city)
	rtsmist = RtsMist.new(); add_child(rtsmist); rtsmist.call("setup", data, self)
	wind_sway = Wind.new(); add_child(wind_sway); wind_sway.call("setup", self)
	watermist = WaterMist.new(); add_child(watermist); watermist.call("setup", data, self)
	blaster = Blast.new(); add_child(blaster); blaster.call("setup", data, self)
	ufo = Ufo.new(); add_child(ufo); ufo.call("setup", data, self); ufo.set("enabled", _weird)
	skyfx = Skyfx.new(); add_child(skyfx); skyfx.call("setup", data, self)
	godrays = Godrays.new(); add_child(godrays); godrays.call("setup", data, self)
	weather = Weather.new(); add_child(weather); weather.call("setup", data, self, city)
	weather.set("auto", _auto_wx)
	var w0 := weather.call("pick_weighted") as String            # the world starts grey most of the time
	weather.call("set_weather", w0); weather.set("cur", ((data.get("weathers") as Dictionary)[w0] as Dictionary).duplicate())
	if OS.has_environment("GZ_WEATHER"):             # for screenshots: start in this weather, no blend
		weather.call("set_weather", OS.get_environment("GZ_WEATHER")); weather.set("cur", ((data.get("weathers") as Dictionary)[weather.get("target")] as Dictionary).duplicate())
	_vignette = ColorRect.new(); _vignette.set_anchors_preset(Control.PRESET_FULL_RECT); _vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vm := ShaderMaterial.new(); vm.shader = preload("res://atmosphere/vignette.gdshader"); vm.set_shader_parameter("strength", data.get("vignette") as float); _vignette.material = vm
	var vcl := CanvasLayer.new(); vcl.layer = 1; add_child(vcl); vcl.add_child(_vignette)
	_label = Label.new(); _label.position = Vector2(20, 60); _label.visible = false
	var cl := CanvasLayer.new(); cl.layer = 90; add_child(cl); cl.add_child(_label)
	if _dome != null: _dome_x0 = _dome.uv1_offset.x; _dome.disable_fog = true       # the dome is the sky: fog must not paint over it
	_apply()
	_start_prewarm()

# Shader pre-warm: for the first frames every effect that is normally hidden (god-ray pass, shafts, sky sphere, UFO, halo glow) is drawn once,
# right before the frame is rendered and hidden again right after, so its pipeline compiles during loading, not as a hitch in the middle of play.
func _start_prewarm() -> void:
	_prewarm_frames = 3
	RenderingServer.frame_pre_draw.connect(_prewarm_on)
	RenderingServer.frame_post_draw.connect(_prewarm_off)

func _prewarm_targets() -> Array:
	var out: Array = []
	if godrays != null:
		out.append(godrays.get("rays")); out.append_array(godrays.get("_shafts") as Array)
	if skyfx != null: out.append(skyfx.get("_sphere"))
	if ufo != null: out.append(ufo.get("_quad"))
	if rtsmist != null: out.append(rtsmist.get("_sheet"))        # first RTS view / water plane
	if weather != null: out.append(weather.get("_bolt"))        # first lightning strike
	return out.filter(func(n: Variant) -> bool: return n != null)

func _prewarm_on() -> void:
	if _prewarm_frames <= 0: return
	_prewarm_saved.clear()
	for n in _prewarm_targets():
		_prewarm_saved.append([n, (n as Node3D).visible, (n as Node3D).scale])
		(n as Node3D).visible = true
		(n as Node3D).scale = Vector3.ONE * 0.001      # drawn, but too small to see

func _prewarm_off() -> void:
	if _prewarm_saved.is_empty(): return
	for e in _prewarm_saved:
		if is_instance_valid(e[0]): (e[0] as Node3D).visible = e[1] as bool; (e[0] as Node3D).scale = e[2] as Vector3
	_prewarm_saved.clear()
	_prewarm_frames -= 1
	if _prewarm_frames <= 0:
		RenderingServer.frame_pre_draw.disconnect(_prewarm_on); RenderingServer.frame_post_draw.disconnect(_prewarm_off)

func _find(root: Node, cls: String) -> Node:
	var r := root.find_children("*", cls, true, false)
	return r[0] if not r.is_empty() else null

# --- data -------------------------------------------------------------------------------
# Live data: when atmosphere/*.tres changes on disk, re-read it and re-apply the look without a restart.
func _on_data_reload(paths: Array) -> void:
	var hit := false
	for p in paths: if String(p).contains("atmosphere/"): hit = true
	if not hit: return
	data = ResourceLoader.load(DATA_PATH, "", ResourceLoader.CACHE_MODE_REPLACE)
	if biome != null: set_biome(biome)
	for n: Node in [ambient, weather, godrays, skyfx, fx, ufo, rtsmist, watermist, blaster]:
		if n != null: n.set("data", data)
	_build_keys()
	_env_sig = 0; _fog_sig = 0; _last_em = -1.0
	recolor_lamps(); _apply_quality_env(); _apply()
	if weather != null: weather.set("names", (data.get("weathers") as Dictionary).keys())
	print("GZ atmosphere: data reloaded")

# Biome hook (World): one profile per map. Overrides the global look with the biome's data; a null look restores atmosphere.tres.
var biome: Resource
# Fire blast hook (Weapons / RTS / Zombies): Atmosphere.blast(world_pos, "napalm" | "explosion"). Connect to `Atmosphere.blaster.blasted(pos, radius, kind)` to react.
func _player_pos() -> Vector3:
	var pl := get_parent().get("player") as Node3D
	return pl.global_position if pl != null else Vector3.ZERO

func _player_fwd() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return Vector3.FORWARD
	var f := -cam.global_transform.basis.z; f.y = 0.0
	return f.normalized() if f.length() > 0.01 else Vector3.FORWARD

func blast(pos: Vector3, kind: String = "napalm") -> bool:
	return blaster.call("blast", pos, kind) if blaster != null else false

func set_biome(look: Resource) -> void:
	biome = look
	if look != null:
		if (look.get("default_time") as float) >= 0.0: data.set("default_time", look.get("default_time"))
		if not (look.get("weather_weights") as Dictionary).is_empty(): data.set("weather_weights", look.get("weather_weights"))
		if (look.get("fog_visibility_m") as PackedFloat32Array).size() == 3: data.set("fog_visibility_m", look.get("fog_visibility_m"))
		if (look.get("fog_clear_m") as float) >= 0.0: data.set("fog_clear_m", look.get("fog_clear_m"))
	_env_sig = 0; _fog_sig = 0; _far_in = 0.0; _apply()

# The map editor pauses the tree but keeps looking around (fly camera, capture run): the sky, fog, rain and shafts must keep following its
# camera, or the dome stays behind as a hard-edged ball. This little node is always on and switches the atmosphere to ALWAYS while editing.
func _add_editor_watch() -> void:
	var w := Node.new(); w.name = "EditorWatch"; w.process_mode = Node.PROCESS_MODE_ALWAYS; add_child(w)
	var t := Timer.new(); t.wait_time = 0.1; t.autostart = true; w.add_child(t)
	t.timeout.connect(func() -> void:
		var ed: Variant = get_parent().get("map_editor")
		var on: bool = ed != null and (ed as Object).get("active") == true
		var want := Node.PROCESS_MODE_ALWAYS if on else Node.PROCESS_MODE_INHERIT
		if process_mode != want: process_mode = want)

func eff_motion() -> float:      # what drifting things multiply their speed by (Reduce motion pins it near zero)
	return data.get("reduce_motion_factor") as float if reduce_motion else motion

func _capture_base() -> void:
	_base = {"lamp": 0.0, "elev": 33.0, "az": 0.0}
	if _key != null:
		_base["sun_color"] = _key.light_color; _base["sun_energy"] = _key.light_energy
		var f := -_key.global_transform.basis.z
		_base["elev"] = rad_to_deg(asin(clampf(-f.y, -1.0, 1.0)))
		_base["base_az"] = rad_to_deg(atan2(f.x, f.z))
	if _fill != null:
		_base["fill_color"] = _fill.light_color; _base["fill_energy"] = _fill.light_energy
	if _env != null:
		_base["fog_color"] = _env.fog_light_color; _base["fog_density"] = _env.fog_density
		_base["vfog_albedo"] = _env.volumetric_fog_albedo; _base["vfog_density"] = _env.volumetric_fog_density
		_base["ambient_color"] = _env.ambient_light_color; _base["ambient_energy"] = _env.ambient_light_energy
		_base["dome"] = Color(1, 1, 1, 1); _base["sky_fog"] = 1.0; _base["sat"] = _env.adjustment_saturation; _base["contrast"] = _env.adjustment_contrast; _base["exposure"] = _env.tonemap_exposure; _base["glow"] = _env.glow_intensity; _base["mist"] = 1.0
		_base["sky"] = _env.background_color; _bg_mode = _env.background_mode

func _build_keys() -> void:
	_keys.clear()
	for k: Dictionary in data.get("keys") as Array:
		var m := _base.duplicate(); m.merge(k, true)
		_keys.append(m)
	_keys.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["t"] as float) < (b["t"] as float))

func _sample(t: float) -> Dictionary:
	var n := _keys.size()
	if n == 0: return _base
	var i1 := 0
	while i1 < n and (_keys[i1]["t"] as float) <= t: i1 += 1
	var a: Dictionary = _keys[(i1 - 1 + n) % n]; var b: Dictionary = _keys[i1 % n]
	var ta := a["t"] as float; var tb := b["t"] as float
	if i1 == 0: ta -= 24.0
	if i1 == n: tb += 24.0
	var u := clampf((t - ta) / maxf(tb - ta, 0.001), 0.0, 1.0); u = u * u * (3.0 - 2.0 * u)
	var out := {}
	for f: String in a.keys():
		var va: Variant = a[f]; var vb: Variant = b.get(f, va)
		out[f] = lerp(va, vb, u)
	return out

# --- apply ------------------------------------------------------------------------------
func _apply() -> void:
	var s := _sample(hour)
	lamp_level = s.get("lamp", 0.0) as float
	if _halo_mat != null:
		_halo_mat.set_shader_parameter("lamps_on", lamp_level)
		var sfk := data.get("street_fog") as float
		_halo_mat.set_shader_parameter("size_mult", (1.0 + 0.9 * ((weather.get("cur") as Dictionary)["grey"] as float if weather != null else 0.0)) * (1.0 + sfk * (data.get("lamp_fog_size") as float) * 0.5))
		if _pool_mat != null: _pool_mat.set_shader_parameter("lamps_on", lamp_level)
		_halo_mat.set_shader_parameter("glow_mult", 1.0 + sfk * (data.get("lamp_fog_glow") as float))
		_halo_mat.set_shader_parameter("max_dist", maxf(fog_end_eff * 1.5, 60.0) if sfk > 0.0 else (data.get("halo_max_dist") as float))
	var wx: Dictionary = weather.get("cur") as Dictionary if weather != null else {}
	if weather != null:
		var em := 1.0 + clampf((lamp_level - 0.4) / 0.6, 0.0, 1.0) * ((data.get("emission_night") as float) - 1.0)   # golden hour stays 1
		if absf(em - _last_em) > 0.005: _last_em = em; weather.call("set_emission_scale", em)
		if not touched and weather.call("active"): touched = true
	_apply_fog_look(wx)
	if (fog_look != 0 or lamp_look != 0) and not touched: touched = true
	if not touched: return                      # default hour, clock never moved: the level's own look stays exactly as it is
	_fog_colour(s)
	if not wx.is_empty(): _weather_mod(s, wx)
	if biome != null: _biome_grade(s)
	var esig := hash([s, snappedf(skyfx.get("dome_weight") as float, 0.01) if skyfx != null else 1.0, _quality])
	if esig == _env_sig: return                     # same look as last frame: skip every environment, light and material write
	_env_sig = esig
	if _dome != null and s.has("dome"):
		var dw := skyfx.get("dome_weight") as float if skyfx != null else 1.0
		_dome.albedo_color = (s["dome"] as Color) * dw
		_dome_node.visible = dw > 0.01
		_dome.uv1_offset.x = _dome_x0 + (s.get("az", 0.0) as float) / 360.0 * (data.get("dome_turn") as float)
	if _key != null:
		_key.light_color = s["sun_color"] as Color; _key.light_energy = s["sun_energy"] as float
		var el := deg_to_rad(s["elev"] as float); var az := deg_to_rad((_base.get("base_az", 0.0) as float) + (s.get("az", 0.0) as float))
		var fwd := Vector3(cos(el) * sin(az), -sin(el), cos(el) * cos(az))      # the way the light travels
		_key.global_transform = Transform3D(Basis.looking_at(fwd, Vector3.UP), _key.global_position)
	if _fill != null:
		_fill.light_color = s["fill_color"] as Color; _fill.light_energy = s["fill_energy"] as float
	if _env != null:
		_env.fog_light_color = s["fog_color"] as Color
		_env.volumetric_fog_albedo = s["vfog_albedo"] as Color; _env.volumetric_fog_density = s["vfog_density"] as float
		_env.ambient_light_color = s["ambient_color"] as Color; _env.ambient_light_energy = s["ambient_energy"] as float
		_env.fog_sky_affect = s["sky_fog"] as float; _env.adjustment_saturation = s["sat"] as float; _env.adjustment_contrast = s["contrast"] as float
		_env.tonemap_exposure = s["exposure"] as float; _env.glow_intensity = s["glow"] as float
		if absf(hour - (data.get("default_time") as float)) < 0.01:
			_env.background_mode = _bg_mode             # back at the default hour: the level's own sky
		else:
			_env.background_mode = Environment.BG_COLOR; _env.background_color = s["sky"] as Color

# Fog colour looks (menu: Auto / Blue / White / Grey). Keeps each time of day's brightness, changes only the hue and saturation.
func _fog_colour(s: Dictionary) -> void:
	var away := absf(hour - (data.get("default_time") as float)); away = minf(away, 24.0 - away)
	var gold := 1.0 - clampf((away - (data.get("golden_window") as float)) / 1.0, 0.0, 1.0)    # 1 inside the golden window
	var keep := gold if fog_look == 0 else 0.0                                                   # Auto keeps the warm gold at golden hour
	var hue := data.get("fog_blue_hue") as float; var sat := data.get("fog_blue_sat") as float
	for f: String in ["fog_color", "vfog_albedo"]:
		if not s.has(f): continue
		var c := s[f] as Color
		var v := clampf(maxf(c.v, 0.1) * (1.0 if f == "fog_color" else 1.1), 0.1, 0.95)
		if (data.get("street_fog") as float) > 0.0 and f == "fog_color": v = maxf(v, (data.get("street_fog_night_min") as float))   # a dense fog never goes black: it catches the lamp light
		var target: Color
		match fog_look:
			2: target = Color.from_hsv(0.58, 0.05, clampf(v * 1.25, 0.1, 0.97))                  # soft white mist
			3: target = Color.from_hsv(0.6, 0.13, clampf(v * 0.95, 0.08, 0.8))                    # cool light grey
			_: target = Color.from_hsv(hue + (0.03 if hour > 18.5 or hour < 6.0 else 0.0), sat * (0.8 if f == "vfog_albedo" else 1.0), v)   # vibrant blue (violet-ish after dusk)
		if (data.get("street_fog") as float) > 0.0: target.s *= 1.0 - (data.get("street_fog_desat") as float)      # heavy street fog is grey, not vivid blue
		s[f] = target.lerp(c, keep)
	if fog_look >= 2 and s.has("sky"): s["sky"] = (s["fog_color"] as Color).lerp(s["sky"] as Color, 0.25)

func _biome_grade(s: Dictionary) -> void:      # the biome's colour grade on top of time of day and weather
	s["sat"] = (s["sat"] as float) * (biome.get("sat_mult") as float)
	s["contrast"] = (s["contrast"] as float) * (biome.get("contrast_mult") as float)
	s["exposure"] = (s["exposure"] as float) * (biome.get("exposure_mult") as float)
	var ft := biome.get("fog_tint") as Color
	if ft.a > 0.0 and s.has("fog_color"): s["fog_color"] = (s["fog_color"] as Color).lerp(Color(ft.r, ft.g, ft.b, 1.0), ft.a)

func _weather_mod(s: Dictionary, wx: Dictionary) -> void:
	var g := wx["grey"] as float; var fl := weather.get("flash") as float
	for f: String in ["sun_color", "fill_color", "fog_color", "vfog_albedo", "ambient_color", "dome"]:
		if not s.has(f): continue
		var c := s[f] as Color; var lum := c.get_luminance(); s[f] = c.lerp(Color(lum, lum, lum), g)
	if (data.get("street_fog") as float) > 0.0 and s.has("lamp"):       # at night the street fog turns lamp-blue instead of grey-brown
		var nb := Color.from_hsv(0.6, 0.6, (data.get("street_fog_night_min") as float) * 1.5)
		s["fog_color"] = (s["fog_color"] as Color).lerp(nb, clampf(s["lamp"] as float, 0.0, 1.0) * (data.get("street_fog_night_blue") as float))
	s["sun_energy"] = (s["sun_energy"] as float) * (wx["sun"] as float)
	s["dome"] = (s["dome"] as Color) * (1.0 - 0.55 * g)
	if s.has("fill_energy"): s["fill_energy"] = (s["fill_energy"] as float) * lerpf(1.0, wx["sun"] as float, 0.4) + fl * 5.0
	s["fog_density"] = (s["fog_density"] as float) * (wx["fog"] as float) * (1.0 + 0.9 * (weather.get("bank") as float))
	s["vfog_density"] = (s["vfog_density"] as float) * sqrt(wx["fog"] as float)
	s["exposure"] = (s["exposure"] as float) * (wx["dark"] as float)
	s["ambient_energy"] = (s["ambient_energy"] as float) + fl * 2.5
	s["sun_energy"] = (s["sun_energy"] as float) + fl * 1.5

# --- lamps ------------------------------------------------------------------------------
func _scan_lamps(city: Node) -> void:
	var heads := data.get("lamp_heads") as Dictionary
	var cold_share := data.get("cold_share") as float; var dead := data.get("dead_share") as float; var fl := data.get("flicker_share") as float
	var st: Array[Node] = [city]
	while not st.is_empty():
		var n: Node = st.pop_back(); st.append_array(n.get_children())
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null: continue
		var key := mi.mesh.resource_path.get_file().get_basename()
		if _dome == null and key.begins_with("SM_Generic_SkyDome"): _dome = _find_dome(mi); _dome_node = mi
		if not heads.has(key): continue
		if OS.has_environment("GZ_LAMPDBG") and not _dbg_seen.has(key): _dbg_seen[key] = true; print("LAMPDBG ", key, " aabb ", mi.mesh.get_aabb(), " head ", heads[key])
		var p := mi.global_transform * (heads[key] as Vector3)
		var r := _rand(p)
		_lamps.append({"pos": p, "cold": r < cold_share, "color": Color.WHITE,
			"works": r2(r) >= dead, "flicker": 0.0 if r2(r) < dead or r3(r) >= fl else 0.35 + 0.5 * r3(r), "phase": r3(r)})

func _find_dome(mi: MeshInstance3D) -> StandardMaterial3D:
	for i in mi.mesh.get_surface_count():
		var m := (mi.get_surface_override_material(i) if mi.get_surface_override_material(i) != null else mi.mesh.surface_get_material(i)) as StandardMaterial3D
		if m != null: return m
	return null

func _rand(p: Vector3) -> float: return fposmod(sin(p.x * 12.9898 + p.z * 78.233 + p.y * 3.1) * 43758.5453, 1.0)
func r2(r: float) -> float: return fposmod(r * 91.7 + 0.37, 1.0)
func r3(r: float) -> float: return fposmod(r * 53.3 + 0.71, 1.0)

func lamp_color(l: Dictionary) -> Color:
	var set := (data.get("lamp_warm") if lamp_look == 1 else data.get("lamp_blue")) as Array
	return set[1] as Color if l["cold"] else set[0] as Color

func recolor_lamps() -> void:     # after the lamp colour choice changes
	for l in _lamps: l["color"] = lamp_color(l)
	if _halo_mm != null:
		for i in _lamps.size(): _halo_mm.set_instance_color(i, _lamps[i]["color"] as Color)
		if _pool_mm != null: for i in _lamps.size(): _pool_mm.set_instance_color(i, _lamps[i]["color"] as Color)

func _build_halos() -> void:
	for l in _lamps: l["color"] = lamp_color(l)
	if _lamps.is_empty(): return
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true; mm.use_custom_data = true
	var q := QuadMesh.new(); q.size = Vector2.ONE; mm.mesh = q
	mm.instance_count = _lamps.size()
	var sz := data.get("halo_size") as float
	for i in _lamps.size():
		var l := _lamps[i]
		mm.set_instance_transform(i, Transform3D(Basis(), l["pos"] as Vector3))
		mm.set_instance_color(i, l["color"] as Color)
		mm.set_instance_custom_data(i, Color(1.0 if l["works"] else 0.0, l["flicker"] as float, l["phase"] as float, sz))
	_halo_mat = ShaderMaterial.new(); _halo_mat.shader = HALO_SHADER
	_halo_mat.set_shader_parameter("max_dist", data.get("halo_max_dist") as float)
	_halo_mm = mm
	var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm; mmi.material_override = _halo_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-1000, -50, -1000), Vector3(2000, 200, 2000))   # the lamps span the whole map
	add_child(mmi)
	# light pools on the ground under each lamp (one more draw call): so the street looks lit by its lamps
	var pm := MultiMesh.new(); pm.transform_format = MultiMesh.TRANSFORM_3D; pm.use_colors = true; pm.use_custom_data = true
	var pq := PlaneMesh.new(); pq.size = Vector2.ONE; pm.mesh = pq; pm.instance_count = _lamps.size()
	for i in _lamps.size():
		var l2 := _lamps[i]; var lp := l2["pos"] as Vector3
		pm.set_instance_transform(i, Transform3D(Basis(), Vector3(lp.x, 0.07, lp.z)))
		pm.set_instance_color(i, l2["color"] as Color)
		pm.set_instance_custom_data(i, Color(1.0 if l2["works"] else 0.0, l2["flicker"] as float, l2["phase"] as float, 1.0))
	_pool_mat = ShaderMaterial.new(); _pool_mat.shader = POOL_SHADER
	_pool_mat.set_shader_parameter("pool_size", data.get("lamp_pool_size") as float); _pool_mat.set_shader_parameter("strength", data.get("lamp_pool_strength") as float)
	_pool_mm = pm
	var pmi := MultiMeshInstance3D.new(); pmi.multimesh = pm; pmi.material_override = _pool_mat; pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pmi.custom_aabb = mmi.custom_aabb; add_child(pmi)

func _build_lights() -> void:
	for l in _lights: l.queue_free()
	_lights.clear()
	var q := clampi(_quality, 0, 2)
	var n := (data.get("lights_by_quality") as PackedInt32Array)[q] if _lamps.size() > 0 else 0
	for i in n:
		var o := SpotLight3D.new(); o.spot_range = data.get("lamp_range") as float        # a downward cone from under the hood: nothing above the lamp is lit
		o.spot_angle = data.get("lamp_cone") as float; o.spot_angle_attenuation = 1.6; o.rotation_degrees = Vector3(-90, 0, 0)
		o.shadow_enabled = false; o.spot_attenuation = 1.2; o.light_energy = 0.0; o.visible = false
		add_child(o); _lights.append(o)

func _flicker(l: Dictionary) -> float:
	var f := l["flicker"] as float
	if f <= 0.0: return 1.0
	var ph := l["phase"] as float; var t := Time.get_ticks_msec() * 0.001
	var burst := 1.0 if fposmod(t * 0.45 + ph, 1.0) >= 0.62 else 0.0
	return 1.0 - f * burst * (0.5 + 0.5 * sin(t * (25.0 + ph * 30.0) + ph * 50.0))

func _pick_lights() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _lights.is_empty(): return
	var cp := cam.global_position
	var r2m := (data.get("light_pick_radius") as float) ** 2
	var cand: Array[Dictionary] = []
	for l in _lamps:
		if not (l["works"] as bool): continue
		var d := cp.distance_squared_to(l["pos"] as Vector3)
		if d < r2m: cand.append({"d": d, "l": l})
	cand.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["d"] as float) < (b["d"] as float))
	for i in _lights.size():
		var o := _lights[i]
		if i < cand.size():
			var l := cand[i]["l"] as Dictionary
			o.set_meta("lamp", l); o.global_position = (l["pos"] as Vector3) + Vector3(0, -0.5, 0); o.light_color = l["color"] as Color; o.visible = true
		else:
			o.set_meta("lamp", null); o.visible = false

func _process(dt: float) -> void:
	_far_in -= dt
	if not _reload_hooked:                      # main.data_reload is created after this node: connect once it exists (F4 / Pause > Debug "Reload data")
		var dr: Variant = get_parent().get("data_reload")
		if dr != null:
			_reload_hooked = true; (dr as Object).connect("reloaded", _on_data_reload)
	var vcam := get_viewport().get_camera_3d()
	if vcam != null:
		sky_radius = vcam.far * 0.9
		if _dome_node != null:          # the painted dome acts as a sky box: kept inside the camera far clip, following the camera
			_dome_node.global_position = vcam.global_position
			_dome_node.scale = Vector3.ONE * (sky_radius / 1712.0)
	if not _gfx_menu_done:
		var pmn: Variant = get_parent().get("pause_menu")
		if pmn != null and (pmn as Object).has_method("add_section"):
			_gfx_menu_done = true; (pmn as Object).call("add_section", "Graphics", _build_graphics_menu)
	var pm: Variant = get_parent().get("pause_menu")
	if pm != null and (pm.get("quality") as int) != _quality:
		_quality = pm.get("quality") as int; _vignette.visible = _quality > 0; _build_lights(); _pick_timer = 0.0; _apply_quality_env()
	if auto_cycle and not get_tree().paused:
		hour = fposmod(hour + dt * 24.0 / (cycle_minutes * 60.0), 24.0); touched = true; _sync_menu()
	if weather != null: weather.call("set_quality", _quality)
	if godrays != null: godrays.call("set_quality", _quality)
	if fx != null: fx.call("set_quality", _quality)
	_apply()
	_update_player_fill()
	_pick_timer -= dt
	if _pick_timer <= 0.0: _pick_timer = 0.25; _pick_lights()
	var e := data.get("lamp_energy") as float
	for o in _lights:
		var l: Variant = o.get_meta("lamp") if o.has_meta("lamp") else null
		o.light_energy = 0.0 if l == null else e * lamp_level * _flicker(l as Dictionary)
	if _label_t > 0.0:
		_label_t -= dt; _label.visible = _label_t > 0.0

# A faint cool fill on the player so they never go to a flat black silhouette at night or in a storm (one light, no shadows).
var _pfill: OmniLight3D
func _update_player_fill() -> void:
	var e := (data.get("player_fill_energy") as float) * clampf(lamp_level + 0.35 * (1.0 - lamp_level) * (1.0 if lamp_level > 0.0 else 0.0), 0.0, 1.0)
	if _pfill == null:
		if e <= 0.0: return
		_pfill = OmniLight3D.new(); _pfill.omni_range = data.get("player_fill_range") as float; _pfill.shadow_enabled = false
		_pfill.light_color = Color(0.55, 0.7, 1.0); _pfill.omni_attenuation = 1.0; add_child(_pfill)
	if absf(_pfill.light_energy - e) > 0.01: _pfill.light_energy = e
	var pl := get_parent().get("player") as Node3D
	if pl != null:
		var tp := pl.global_position + Vector3(0, 2.2, 0.8)
		if _pfill.global_position.distance_squared_to(tp) > 0.0025: _pfill.global_position = tp

func set_hour(h: float) -> void:
	hour = fposmod(h, 24.0); touched = true; _apply(); _sync_menu()
	_label.text = "Time %02d:%02d" % [int(hour), int((hour - floorf(hour)) * 60.0)]; _label.visible = true; _label_t = 2.0

func _unhandled_input(e: InputEvent) -> void:
	var k := e as InputEventKey
	if k == null or not k.pressed: return
	var step := 1.0 if k.shift_pressed else 0.25
	match k.keycode:
		KEY_BRACKETLEFT: set_hour(hour - step)
		KEY_BRACKETRIGHT: set_hour(hour + step)
		KEY_BACKSLASH: set_hour(data.get("default_time") as float)
		KEY_APOSTROPHE: _cycle_weather()
		KEY_SEMICOLON: blast(_player_pos() + _player_fwd() * 18.0, "napalm")      # debug: napalm 18 m ahead
		KEY_F5: set_fog_level((fog_level + 2) % 3)         # debug: full -> light -> off -> full

func apply_mood(mood: String) -> bool:      # one click: time + weather together (menu buttons, tests)
	for m: Dictionary in data.get("moods") as Array:
		if m["name"] == mood:
			auto_cycle = false; weather.call("set_weather", m["weather"]); set_hour(m["hour"] as float)
			if m.has("lamp_look") and lamp_look != int(m["lamp_look"]): lamp_look = int(m["lamp_look"]); recolor_lamps()
			_save_settings()
			_label.text = mood; return true
	return false

func _cycle_weather() -> void:
	var n := weather.call("next_weather") as String
	_label.text = "Weather: " + n; _label.visible = true; _label_t = 2.0; _sync_menu()

# --- settings menu (hook: ui/pause.gd calls build_menu(box) when it builds the pause panel) ----------
const CFG := "user://settings.cfg"
func _hhmm(h: float) -> String: return "%02d:%02d" % [int(h) % 24, int((h - floorf(h)) * 60.0)]

func build_menu(box: VBoxContainer) -> void:
	if ufo != null: ufo.call("build_menu", box)
	_hour_label = Label.new(); box.add_child(_hour_label)
	_slider = HSlider.new(); _slider.min_value = 0.0; _slider.max_value = 24.0; _slider.step = 0.05
	_slider.custom_minimum_size = Vector2(400, 28); box.add_child(_slider)
	_slider.value_changed.connect(func(v: float) -> void:
		if _syncing: return
		set_hour(v); _save_settings())
	_auto_box = CheckButton.new(); _auto_box.text = "Auto (day/night cycle)"; box.add_child(_auto_box)
	_auto_box.toggled.connect(func(on: bool) -> void:
		if _syncing: return
		auto_cycle = on; _save_settings())
	_speed_label = Label.new(); box.add_child(_speed_label)
	var sp := HSlider.new(); sp.min_value = 0.5; sp.max_value = 30.0; sp.step = 0.5; sp.value = cycle_minutes
	sp.custom_minimum_size = Vector2(400, 28); box.add_child(sp)
	sp.value_changed.connect(func(v: float) -> void: cycle_minutes = v; _sync_menu(); _save_settings())
	var mrow := HFlowContainer.new(); box.add_child(mrow)
	for m: Dictionary in data.get("moods") as Array:
		var mb := Button.new(); mb.text = m["name"] as String; mrow.add_child(mb)
		mb.pressed.connect(func() -> void: apply_mood(m["name"] as String))
	_wx_button = Button.new(); _wx_button.custom_minimum_size = Vector2(0, 40); box.add_child(_wx_button)
	_wx_button.pressed.connect(_cycle_weather)
	var ab := CheckButton.new(); ab.text = "Auto weather (random changes)"; ab.button_pressed = weather.get("auto") as bool; box.add_child(ab)
	ab.toggled.connect(func(on: bool) -> void: weather.set("auto", on); _save_settings())
	var b := Button.new(); b.text = "Reset to golden hour"; b.custom_minimum_size = Vector2(0, 40); box.add_child(b)
	b.pressed.connect(func() -> void: auto_cycle = false; set_hour(data.get("default_time") as float); _save_settings())
	_sync_menu()

func _sync_menu() -> void:
	if _hour_label == null: return
	if _wx_button != null and weather != null: _wx_button.text = "Weather: %s   (click to change, ' key)" % (weather.get("target") as String)
	_syncing = true
	_hour_label.text = "Time of day: %s" % _hhmm(hour)
	_slider.value = hour; _auto_box.button_pressed = auto_cycle
	_speed_label.text = "Cycle speed: %.1f min per day" % cycle_minutes
	_syncing = false

func _load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(CFG) != OK or not cf.has_section("atmosphere"): return
	hour = cf.get_value("atmosphere", "hour", hour) as float
	auto_cycle = cf.get_value("atmosphere", "auto", auto_cycle) as bool
	cycle_minutes = cf.get_value("atmosphere", "minutes", cycle_minutes) as float
	_auto_wx = cf.get_value("atmosphere", "auto_weather", true) as bool
	motion = cf.get_value("atmosphere", "motion", motion) as float
	reduce_motion = cf.get_value("atmosphere", "reduce_motion", false) as bool
	fog_mode = cf.get_value("atmosphere", "fog_mode", 0) as int
	fog_look = cf.get_value("atmosphere", "fog_look", 0) as int
	fog_dist = cf.get_value("atmosphere", "fog_dist", 1.0) as float
	fog_level = clampi(cf.get_value("atmosphere", "fog_level", 2) as int, 0, 2)
	_weird = cf.get_value("atmosphere", "weird", true) as bool
	lamp_look = cf.get_value("atmosphere", "lamp_look", 0) as int
	touched = absf(hour - (data.get("default_time") as float)) > 0.01 or auto_cycle

func _save_settings() -> void:
	var cf := ConfigFile.new(); cf.load(CFG)
	cf.set_value("atmosphere", "hour", hour); cf.set_value("atmosphere", "auto", auto_cycle); cf.set_value("atmosphere", "minutes", cycle_minutes); cf.set_value("atmosphere", "motion", motion); cf.set_value("atmosphere", "reduce_motion", reduce_motion); cf.set_value("atmosphere", "fog_mode", fog_mode); cf.set_value("atmosphere", "fog_look", fog_look); cf.set_value("atmosphere", "fog_dist", fog_dist); cf.set_value("atmosphere", "weird", ufo.get("enabled") if ufo != null else true); cf.set_value("atmosphere", "lamp_look", lamp_look); cf.set_value("atmosphere", "auto_weather", weather.get("auto") if weather != null else false)
	cf.set_value("atmosphere", "fog_level", fog_level)
	cf.save(CFG)

# Per-preset post effects (data: atmosphere.tres quality_env). Low drops volumetric fog, SSAO and SSIL, the costly ones;
# a plain fog density bump keeps the hazy look. Medium and High keep the look the user likes.
# Fog look (data: atmo_data fog_*, mist_*): fog glows toward the sun, far things take the sky colour, and a low mist lies in the streets.
func _apply_fog_look(wx: Dictionary) -> void:
	if _env == null: return
	var s := _sample(hour)
	var m := (s.get("mist", 1.0) as float) * (wx.get("mist", 1.0) as float if not wx.is_empty() else 1.0)
	_env.fog_sun_scatter = data.get("fog_sun_scatter") as float
	_env.fog_aerial_perspective = data.get("fog_aerial") as float
	_env.fog_height = data.get("mist_height") as float
	# cheap depth fog: opaque from fog end on, so what is farther can be culled; the camera far clip follows
	var q := clampi(_quality, 0, 2)
	var sf := data.get("street_fog") as float
	var lvm: float = [3.0, 1.8, 1.0][fog_level]          # off pushes the far plane out (the layer itself is switched off below)
	var vis := (data.get("fog_visibility_m") as PackedFloat32Array)[q] * fog_dist * lvm
	var end := (data.get("fog_end_by_quality") as PackedFloat32Array)[q] * fog_dist
	if sf > 0.0: end = vis * (data.get("fog_backstop_mult") as float)
	var cam := get_viewport().get_camera_3d()
	var camy := cam.global_position.y if cam != null else 1.7
	if cam != null: end += maxf(camy - 4.0, 0.0) * (data.get("fog_height_scale") as float)
	var wmul := 1.0
	if not wx.is_empty(): wmul = sqrt(wx["fog"] as float) * (1.0 + 0.3 * (weather.get("bank") as float))
	if sf > 0.0: wmul = lerpf(1.0, wmul, 0.5)       # the street layer is already heavy: weather tightens it by half as much
	end /= wmul
	var snap := 1.0 if _far_in <= 0.0 or get_tree().paused else 0.08         # first frame or a fog level change: jump to the target, otherwise glide
	fog_end_eff = lerpf(fog_end_eff, end, snap)
	fog_vis_eff = lerpf(fog_vis_eff, vis / wmul, snap)
	var rts_k := 1.0 - clampf((camy - 4.0) / maxf((data.get("street_fog_rts_height") as float) - 4.0, 1.0), 0.0, 1.0)   # 1 at street level, 0 high up (RTS)
	var tt := Time.get_ticks_msec() * 0.001
	var drift := (sin(tt * 0.07) + sin(tt * 0.031 + 1.3)) * 0.5 * eff_motion() * (data.get("fog_drift") as float)   # slow breathing of the low layer
	var fsig := hash([snappedf(drift, 0.04), snappedf(fog_end_eff, 1.0), snappedf(fog_vis_eff, 1.0), snappedf(rts_k, 0.05), snappedf(m, 0.02), fog_mode, fog_level, _quality, touched])
	if fsig == _fog_sig and _far_in > 0.0: return          # nothing changed: no environment writes this frame
	_fog_sig = fsig
	if _halo_mat != null and sf > 0.0: _halo_mat.set_shader_parameter("max_dist", maxf(fog_end_eff * 1.5, 60.0)); _halo_mat.set_shader_parameter("fog_end", fog_end_eff)
	if _pool_mat != null: _pool_mat.set_shader_parameter("fog_end", fog_end_eff)
	_env.fog_mode = Environment.FOG_MODE_DEPTH
	if not touched: _env.fog_sky_affect = 1.0
	_env.fog_density = 1.0
	_env.fog_depth_begin = minf((data.get("fog_clear_m") as float) * lvm, fog_end_eff * 0.5) if sf > 0.0 else fog_end_eff * (data.get("fog_start_share") as float)      # street fog: fully clear out to fog_clear_m, then it builds up
	_env.fog_depth_end = fog_end_eff
	_env.fog_depth_curve = data.get("fog_curve") as float
	if true:
		_far_in = 0.5
		var main := get_parent()
		main.set_meta("fog_end", fog_end_eff); main.set_meta("fog_visibility", fog_vis_eff)
		var far := maxf(fog_end_eff * (data.get("far_margin") as float), 60.0)
		for cn: String in ["rts_cam"]:
			var c := main.get(cn) as Camera3D
			if c != null: c.far = far
		var pl := main.get("player") as Node
		if pl != null and pl.get("cam") != null: (pl.get("cam") as Camera3D).far = far
	if sf > 0.0 and fog_mode != 1 and fog_level > 0:
		# street layer: Godot's height fog, full from the ground to fog_dense_m, ramping to nothing at fog_top_m; the density
		# is set so that at eye level the layer hides things at fog_vis_eff.
		var top := data.get("fog_top_m") as float
		var dense := data.get("fog_dense_m") as float
		_env.fog_height = top + drift * 0.6
		_env.fog_density = 1.0
		_env.fog_height_density = (1.0 / maxf(top - dense, 0.2)) * (data.get("street_fog_density") as float) * rts_k * (1.0 + drift * 0.5)
	else:
		_env.fog_height_density = (data.get("mist_density") as float) * m * (0.0 if fog_mode == 1 else 1.0)

func set_fog_level(l: int) -> void:
	fog_level = clampi(l, 0, 2); _far_in = 0.0; _fog_sig = 0; _apply_quality_env(); _save_settings()
	_label.text = "Fog: " + ["off", "light", "full"][fog_level]; _label.visible = true; _label_t = 2.0

func apply_fog_mode() -> void:
	_apply_quality_env()

func _apply_quality_env() -> void:
	if _env == null: return
	var qe := (data.get("quality_env") as Array)[clampi(_quality, 0, 2)] as Dictionary
	var vol := qe.get("volumetric_fog", true) as bool
	if fog_mode == 1 or fog_mode == 2: vol = false
	elif fog_mode == 3: vol = true
	_env.volumetric_fog_enabled = vol
	_env.fog_enabled = fog_mode != 1 and fog_level > 0
	var vs := (data.get("vfog_volume_by_quality") as Array)[clampi(_quality, 0, 2)] as Vector2i
	if vol: RenderingServer.environment_set_volumetric_fog_volume_size(maxi(vs.x, 24), maxi(vs.y, 24))
	_env.ssao_enabled = qe.get("ssao", true) as bool
	_env.ssil_enabled = qe.get("ssil", true) as bool
	_fog_mult = qe.get("fog_mult", 1.0) as float
	if touched: _apply()

# Graphics tab (hook: pause_menu.add_section): calm motion, reduce motion, fog type.
func _build_graphics_menu(box: VBoxContainer) -> void:
	if ufo != null: pass
	var l := Label.new(); box.add_child(l)
	var sl := HSlider.new(); sl.min_value = 0.0; sl.max_value = 1.0; sl.step = 0.01; sl.value = motion; sl.custom_minimum_size = Vector2(300, 24); box.add_child(sl)
	var upd := func() -> void: l.text = "Calm atmosphere: fog, cloud and particle motion %d%%%s" % [int(round(motion * 100.0)), "  (Reduce motion is on)" if reduce_motion else ""]
	upd.call()
	sl.value_changed.connect(func(v: float) -> void: motion = v; upd.call(); _save_settings())
	var rm := CheckButton.new(); rm.text = "Reduce motion (nearly still fog, dust, ash)"; rm.button_pressed = reduce_motion; box.add_child(rm)
	rm.toggled.connect(func(on: bool) -> void: reduce_motion = on; upd.call(); _save_settings())
	var dl := Label.new(); box.add_child(dl)
	var ds := HSlider.new(); ds.min_value = 0.5; ds.max_value = 1.5; ds.step = 0.05; ds.value = fog_dist; ds.custom_minimum_size = Vector2(300, 24); box.add_child(ds)
	var dupd := func() -> void: dl.text = "Fog distance: %d%% of the preset (%d m fully hidden)" % [int(round(fog_dist * 100.0)), int(fog_end_eff)]
	dupd.call(); ds.value_changed.connect(func(v: float) -> void: fog_dist = v; dupd.call(); _save_settings())
	var fgl := Label.new(); fgl.text = "Street fog"; box.add_child(fgl)
	var fgb := OptionButton.new(); for n: String in ["Off", "Light", "Full"]: fgb.add_item(n)
	fgb.selected = fog_level; box.add_child(fgb); fgb.item_selected.connect(func(i: int) -> void: set_fog_level(i))
	var ll := Label.new(); ll.text = "Street lamp colour"; box.add_child(ll)
	var lb := OptionButton.new(); for n: String in ["Blue-white", "Warm"]: lb.add_item(n)
	lb.selected = lamp_look; box.add_child(lb); lb.item_selected.connect(func(i: int) -> void: lamp_look = i; recolor_lamps(); _save_settings())
	var fl := Label.new(); fl.text = "Fog"; box.add_child(fl)
	var ob := OptionButton.new(); for n: String in ["Auto (distance fog)", "Off", "Distance fog", "Volumetric (costly)"]: ob.add_item(n)
	ob.selected = fog_mode; box.add_child(ob)
	ob.item_selected.connect(func(i: int) -> void: fog_mode = i; apply_fog_mode(); _save_settings())
