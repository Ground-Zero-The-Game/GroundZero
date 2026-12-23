extends Resource
# Atmosphere data (one .tres: atmosphere.tres). All numbers for time of day and lamps live there, not in code.
# keys: time-of-day keyframes. Each is a Dictionary {"t": hour 0..24, field: value, ...}. A field a key leaves out
# keeps the level's own value (captured at start), so the default golden hour is exactly the look the user likes.
# Fields: sun_color sun_energy (the warm shadow-casting light), fill_color fill_energy (the cool second light),
# elev (sun height, degrees), az (turn around the vertical, degrees, added to the level's), fog_color fog_density,
# vfog_albedo vfog_density, ambient_color ambient_energy, exposure, sky (background colour), lamp (0..1 lamps on).
@export var default_time: float = 18.0        # hour of day at start (18 = golden hour, the level's own look)
@export var day_seconds: float = 0.0          # real seconds for 24 game hours; 0 = the clock stands still (debug keys scrub it)
@export var keys: Array[Dictionary] = []
# Street lamps: mesh file name -> where the lamp head hangs, in the mesh's own space (metres).
@export var lamp_heads: Dictionary = {}
@export var lamp_range: float = 16.0          # reach of a real light
@export var lamp_energy: float = 6.0
@export var lights_by_quality: PackedInt32Array = PackedInt32Array([2, 3, 6])   # real OmniLights per graphics preset (Low, Medium, High)
@export var light_pick_radius: float = 70.0   # only lamps this close to the camera can get a real light
@export var halo_size: float = 1.5            # metres across the glow billboard
@export var halo_max_dist: float = 260.0      # glow billboards fade out beyond this
@export var sodium: Color = Color(1.0, 0.62, 0.25)
@export var cold: Color = Color(0.78, 0.9, 1.0)
@export var cold_share: float = 0.3           # share of lamps that are cold white
@export var dead_share: float = 0.14          # share of lamps that never light
@export var flicker_share: float = 0.16       # share of lamps that flicker
@export var quality_env: Array[Dictionary] = []   # per preset (Low, Medium, High): volumetric_fog, ssao, ssil, fog_mult
# Ambient sound (ambient.gd). Stable sound keys -> data.
# beds: looping, non-positional. {file, db, from, to, fade}: loudest between hours from..to, fading over `fade` hours (from > to wraps midnight; omit from/to = always).
# oneshots: random far-off sounds in 3D. {files, db, pitch (min,max), dist (min,max metres), every (min,max seconds), from, to}.
@export var beds: Dictionary = {}
@export var oneshots: Dictionary = {}
@export var max_oneshots: int = 3             # global cap on voices playing at once
@export var duck_db: float = -9.0             # beds drop this much while the player shoots
@export var duck_seconds: float = 2.5         # how long after a shot the beds stay ducked
# Weather (weather.gd). weathers: name -> {sun, fog, grey, dark, rain, wind, wet, lightning}:
# sun = sunlight multiplier, fog = fog density multiplier, grey = how far colours drain toward grey (0..1), dark = exposure multiplier,
# rain = rain intensity 0..1 (particles, rain sound, wet look), wind = wind strength (sound + the atmo_wind shader global), wet = wet-surface look 0..1, lightning = 0..1.
@export var weathers: Dictionary = {}
@export var weather_transition: float = 8.0   # seconds to blend between weathers
@export var rain_by_quality: PackedInt32Array = PackedInt32Array([450, 1500, 2600])   # raindrops alive at full rain (Low, Medium, High)
@export var thunder: Dictionary = {}          # {files, db}
@export var lightning_every: Vector2 = Vector2(5, 16)   # seconds between strikes in a full storm
@export var emission_night: float = 3.0       # window/neon glow multiplier when the lamps are fully on (golden hour = 1)
@export var wet_roughness: float = 0.45       # roughness multiplier on fully wet surfaces
@export var wet_darken: float = 0.82          # albedo multiplier on fully wet surfaces
# God rays and dust (godrays.gd): per preset {samples (0 = off), dust (motes)}.
@export var godray_by_quality: Array[Dictionary] = []
@export var godray_strength: float = 1.0
@export var dust_alpha: float = 0.9
@export var dome_turn: float = 1.0           # +1 / -1: which way the painted sky turns when the sun's azimuth changes
@export var dome_hold: float = 1.5           # hours either side of the default time the painted sky dome stays at full
@export var star_amount: float = 1.0
@export var lit_windows_share: float = 0.3    # share of buildings with warm windows at night
@export var window_color: Color = Color(1.0, 0.68, 0.32)
@export var window_flicker_share: float = 0.2
@export var window_strength: float = 0.8
@export var vignette: float = 0.35            # screen-edge darkening (0 = off); Low preset skips it
# Effects (fx.gd)
@export var fx_fire_props: Array = []          # mesh names that become fire sites (firepits always, others by fx_barrel_share)
@export var fx_barrel_share: float = 0.35
@export var fx_fire_max: int = 8
@export var fx_range: float = 90.0             # fires farther than this are hidden
@export var fx_light_energy: float = 2.6
@export var fx_columns: Array = []             # far smoke column positions (Vector3)
@export var fx_by_quality: Array[Dictionary] = []   # per preset: lights (real firelights), embers, flame (particles), ash
@export var moods: Array = []                # one-click presets {name, hour, weather} for the menu
@export var dome_fade: float = 1.0           # hours over which the painted dome (and its big baked sun disc) fades out after dome_hold
# A10 fog and calm
@export var motion_default: float = 0.25       # how much fog/cloud/particle drift moves (0 = still, 1 = lively); the Calm slider
@export var reduce_motion_factor: float = 0.04 # motion while "Reduce motion" is on
@export var fog_sun_scatter: float = 0.35      # fog glows toward the sun (cheap light shafts in haze, all presets)
@export var fog_aerial: float = 0.3            # far things fade toward the sky colour
@export var mist_height: float = 6.0           # ground mist: thicker below this height (m)
@export var mist_density: float = 0.03         # base density of that mist (scaled per time of day by the key `mist`, per weather by `mist`)
@export var vfog_volume_by_quality: Array = [Vector2i(0, 0), Vector2i(40, 48), Vector2i(64, 64)]   # volumetric fog froxel grid (size, depth)
# Colour looks (A10): lamps and fog
@export var lamp_blue: Array = [Color(0.62, 0.78, 1.0), Color(0.88, 0.94, 1.0)]    # blue-white lamp colours (main, cold share)
@export var lamp_warm: Array = [Color(1.0, 0.62, 0.25), Color(0.78, 0.9, 1.0)]     # the old sodium look
@export var window_blue: Color = Color(0.55, 0.75, 1.0)
@export var fog_blue_hue: float = 0.6          # hsv hue of the blue haze (0.6 = clear blue)
@export var fog_blue_sat: float = 0.62
@export var golden_window: float = 1.5         # hours around the default time where Auto keeps the warm gold haze
# Distance fog (A10 redo): cheap depth fog that fully hides what is beyond fog end; the camera far clip follows it.
@export var fog_end_by_quality: PackedFloat32Array = PackedFloat32Array([130.0, 230.0, 400.0])   # metres at the player camera (Low, Medium, High)
@export var fog_start_share: float = 0.3       # fog starts at this share of the end distance
@export var fog_curve: float = 1.6
@export var fog_height_scale: float = 8.0      # extra metres of fog end per metre of camera height above 4 m (RTS camera is high)
@export var far_margin: float = 1.15           # camera far = fog end * this
@export var ufo_every: Vector2 = Vector2(900.0, 2700.0)   # seconds between weird sky events (only fire at dusk/night in clear sky)
@export var weather_weights: Dictionary = {}   # how often each weather comes up (auto weather and the starting weather); mostly grey, clear is rare
@export var auto_every: Vector2 = Vector2(120.0, 300.0)   # seconds between auto weather changes
@export var shaft_strength: float = 0.35    # brightness of the sun shaft quads
# RTS ground mist (rtsmist.gd)
@export var rts_mist_by_quality: PackedFloat32Array = PackedFloat32Array([0.0, 0.28, 0.38])
@export var rts_mist_min_height: float = 14.0   # only while the camera is at least this high (RTS view)
@export var rts_mist_y: float = 2.5

# A12 street fog (docs/design-street-fog.md): heavy height fog, dense from the ground to fog_dense_m, clear above fog_top_m.
# fog_visibility_m is THE number: at eye level things are fully hidden at this distance. The camera far plane and the cull distance
# (main.get_meta("fog_end")) follow it, so what is beyond is never drawn. Hot reload with F4.
@export var street_fog: float = 1.0                 # 0 = off (old distance fog), 1 = full
@export var fog_visibility_m: PackedFloat32Array = PackedFloat32Array([40.0, 48.0, 56.0])   # eye-level visibility per preset (Low, Medium, High)
@export var fog_dense_m: float = 1.8                # fog is full density up to this height
@export var fog_top_m: float = 3.0                  # and gone above this height
@export var street_fog_density: float = 0.9         # strength of the low layer (0..1+)
@export var street_fog_rts_height: float = 12.0     # above this camera height the street layer is fully gone (RTS stays clear)
@export var fog_backstop_mult: float = 1.8       # the depth-fog backstop (cull/far plane) sits at visibility x this, so tall things above the layer still fade out
@export var street_fog_desat: float = 0.6        # how far the fog colour drains toward grey in the street layer
@export var lamp_fog_size: float = 1.2             # lamp halos grow by this much (x street fog) in dense fog: light scatters in it
@export var lamp_fog_glow: float = 1.0              # and get this much brighter (added to 1) in the street fog
@export var street_fog_night_min: float = 0.2       # minimum fog brightness (hsv value) so night fog glows blue instead of going black
@export var street_fog_night_blue: float = 0.8      # how far night street fog is pulled to lamp-blue (0..1)
@export var street_fog_ref_m: float = 56.0         # visibility at which the layer density is the baseline (1.0); density scales with ref / visibility
@export var fog_clear_m: float = 30.0              # street fog: nothing is fogged inside this distance; it builds up from here to fog_visibility_m (thick wall)
@export var fog_drift: float = 1.0                # how much the street fog layer slowly breathes (height and density), scaled by the Calm slider
@export var water_mist_by_quality: PackedFloat32Array = PackedFloat32Array([0.0, 0.35, 0.5])   # opacity of the mist sheets over water planes (Low off)
# Fire blast (blast.gd): kind -> {radius, light_range, light_energy (flash peak), light_color, light_height, fall_time (flash decay s), burn_energy (steady glow while burning),
# burn_time (s), fires (burning patches, max 6), fire_scale}. blast_slots = how many can run at once (pooled, reused).
@export var blast_slots: int = 2
@export var blasts: Dictionary = {}
@export var lamp_pool_size: float = 11.0            # metres across: the soft light pool on the ground under each lit lamp
@export var lamp_pool_strength: float = 0.55
@export var lamp_cone: float = 62.0               # degrees: half-angle of the downward cone of a real lamp light
@export var player_fill_energy: float = 0.6        # faint cool fill light that follows the player at night (0 = off); scaled by how dark it is
@export var player_fill_range: float = 7.0
@export var sun_shadow_bias: float = 0.1           # sun shadow biases (Godot defaults are 0.1 / 2.0); too low = stripes on roads, too high = shadows lift off their feet
@export var sun_shadow_normal_bias: float = 1.6
