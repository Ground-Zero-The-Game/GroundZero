extends Node3D
# The home-menu planet (3D part of ui/globe.gd): stylised low poly with real relief.
#   - one subdivided icosphere (20k faces on Medium/High, 5k on Low) with flat shading, vertex colours (height / latitude / biome / depth,
#     baked per face) and per-face ambient occlusion; land and seafloor are displaced by an elevation + bathymetry grid;
#   - a smooth sea sphere (specular sun glint, moonlit sheen), a procedural cloud shell and low-poly cloud shards (two speeds),
#     an atmosphere shell, lit route arcs between the region pins. Night side: city lights from the data grid, warm terminator.
# Data: ui/globe_data.json (tools/make_globe_data.py, Natural Earth public domain): RGBA 1024x512 R height, G ocean depth, B biome, A cities.
# Draw calls: planet, sea, cloud shell, cloud shards, atmosphere, arcs (6). No per-frame CPU work except the sun uniform.
const DATA_PATH := "res://ui/globe_data.json"
const TERRITORY_PATH := "res://ui/globe_territory.json"
const RELIEF := 0.042                  # tallest peak above sea level (unit radius)
const SEA_LEVEL := 1.0
var sun_dir := Vector3(-0.45, 0.35, 0.82)
var faces: int = 0
var _bytes := PackedByteArray()
var _w: int = 0
var _h: int = 0
var _tex: ImageTexture
var _ttex: ImageTexture
var _tbytes := PackedByteArray()
var _tw: int = 8
var _th: int = 4
var _planet_mat: ShaderMaterial
var _sea_mat: ShaderMaterial
var _cloud_mat: ShaderMaterial
var _shard_mat: ShaderMaterial
var _atmo_mat: ShaderMaterial
var _arc_mat: ShaderMaterial
var _arcs: MeshInstance3D

const NOISE := """
float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float vnoise(vec3 x) {
	vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}
float fbm(vec3 p) { float a = 0.5, s = 0.0; for (int i = 0; i < 4; i++) { s += a * vnoise(p); p *= 2.03; a *= 0.5; } return s; }
uniform float storm_gain = 1.0;
uniform float storm_size = 1.0;
uniform vec3 storm_a = vec3(0.75, 0.28, 0.60);
uniform vec3 storm_b = vec3(0.20, -0.38, 0.90);
vec3 warp3(vec3 p, float t) { return p + 0.55 * vec3(vnoise(p * 0.9 + vec3(t * 0.004, 0.0, 0.0)), vnoise(p * 0.9 + vec3(7.1, t * 0.004, 0.0)), vnoise(p * 0.9 + vec3(3.3, 0.0, t * 0.004))) - 0.27; }
// a spiral storm cell (hurricane): two arms winding in toward a clear eye, fading out with distance; spin follows the hemisphere
float storm(vec3 n, vec3 c, float t) {
	float d = acos(clamp(dot(n, c), -1.0, 1.0)) / storm_size;
	if (d > 0.30) return 0.0;
	vec3 A = normalize(cross(c, vec3(0.0, 1.0, 0.0))); vec3 B = cross(c, A);
	vec3 tt = n - c * dot(n, c);
	float th = atan(dot(tt, B), dot(tt, A));
	float arms = 0.5 + 0.5 * sin(sign(c.y) * (th * 2.0 - log(d + 0.015) * 5.0) + t * 0.05);
	arms = smoothstep(0.45, 0.85, arms) * (0.35 + 1.1 * fbm(n * 16.0 + vec3(t * 0.01)));
	arms *= 0.55 + 0.9 * fbm(n * 48.0);                                                                 // fine cloud grain so a storm does not read as a soft blur                  // broken, ragged arms
	float fall = smoothstep(0.30, 0.04, d);
	float eye = smoothstep(0.010, 0.04, d);
	return clamp(arms * 0.8 + 0.12, 0.0, 1.0) * fall * eye * 0.8;
}
// 0..1 cloud cover: banded, domain-warped fbm (swirls) with a few drifting storm cells on top
float cloud_cover(vec3 n, float t) {
	vec3 p = warp3(n * 2.6, t);
	float bands = 0.5 + 0.5 * sin(asin(clamp(n.y, -1.0, 1.0)) * 7.0 + vnoise(n * 3.0) * 3.0);
	float base = fbm(p * 1.3 + vec3(t * 0.011, t * 0.004, 0.0)) * (0.62 + 0.55 * bands);
	base += 0.30 * (fbm(p * 5.5 + vec3(t * 0.014, 0.0, 3.0)) - 0.5) + 0.12 * (vnoise(p * 17.0) - 0.5);       // fine breakup so the edges are crisp and structured
	float c = clamp((base - 0.51) * 3.6, 0.0, 1.0);                                                        // graded density: dense cores, wispy edges
	float a = t * 0.004; float ca = cos(a); float sa = sin(a);
	vec3 s1 = normalize(vec3(-0.62, 0.33, 0.71)); vec3 s2 = normalize(storm_a); vec3 s3 = normalize(storm_b); vec3 s4 = normalize(vec3(-0.90, -0.30, 0.31));
	s1 = vec3(s1.x * ca + s1.z * sa, s1.y, -s1.x * sa + s1.z * ca); s2 = vec3(s2.x * ca + s2.z * sa, s2.y, -s2.x * sa + s2.z * ca);
	s3 = vec3(s3.x * ca + s3.z * sa, s3.y, -s3.x * sa + s3.z * ca); s4 = vec3(s4.x * ca + s4.z * sa, s4.y, -s4.x * sa + s4.z * ca);
	float st = max(storm(n, s2, t), storm(n, s3, t)) * storm_gain;
	return clamp(max(c, st), 0.0, 1.0);
}
"""
const SHADER_PLANET := """
shader_type spatial;
render_mode unshaded, cull_back;
uniform sampler2D data : filter_linear_mipmap, repeat_enable;
uniform sampler2D territory : filter_nearest, repeat_enable;
uniform sampler2D territory_s : filter_linear_mipmap, repeat_enable;                                       // the same map, smoothed (fill and outline; mip levels = a wide soft mask)
uniform vec4 reg_col[8];                                                                                 // territory colour (rgb) and fill strength (a) per region
uniform int sel_id = 0;
uniform int hov_id = 0;
uniform vec3 sun_dir = vec3(-0.45, 0.35, 0.82);
uniform float smooth_amt = 0.25;                                                                         // 0 = flat facets, 1 = smooth sphere shading (raised when zoomed in)
varying vec3 obj;
varying vec3 sn;
void vertex() { obj = VERTEX; sn = normalize(MODELVIEW_NORMAL_MATRIX * CUSTOM0.xyz); }
""" + NOISE + """
void fragment() {
	vec3 n = normalize(obj);
	vec3 N = normalize(mix(NORMAL, normalize(sn), smooth_amt));
	vec2 uv = vec2(atan(n.x, n.z) / 6.2831853 + 0.5, 0.5 - asin(clamp(n.y, -1.0, 1.0)) / 3.1415927);
	vec3 sun = normalize(sun_dir);
	float nd = dot(N, sun);
	float day = smoothstep(-0.10, 0.38, nd);
	float thin = 1.0 - 0.88 * smoothstep(0.02, 0.30, textureLod(territory_s, uv, 3.0).g);
	float lm = mix(1.0, 0.45, step(0.02, texture(data, uv).r));
	float cc = cloud_cover(n, TIME) * thin * lm;
	float shadow = cloud_cover(normalize(n + (sun * vec3(1.0, 1.0, 0.0)) * 0.05), TIME) * thin * lm;               // second tap toward the sun: soft cloud shadow on the ground
	vec4 dt = texture(data, uv);
	float land = step(0.02, dt.r);
	float spread = smoothstep(0.004, 0.07, textureLod(data, uv, 4.0).a) * land;                        // blurred city density = how far the outbreak has spread
	vec3 base = COLOR.rgb * COLOR.a;
	{                                                                                                       // the sea is painted per pixel from the depth grid: smooth shelves, a clean coast line
		float dg = dt.g;
		vec3 sea = mix(vec3(0.10, 0.45, 0.50), vec3(0.04, 0.24, 0.45), smoothstep(0.0, 0.22, dg));
		sea = mix(sea, vec3(0.012, 0.055, 0.19), smoothstep(0.22, 0.75, dg));
		sea = mix(sea, vec3(0.45, 0.55, 0.62), smoothstep(0.965, 0.985, abs(n.y)));                      // sea ice at the poles
		base = mix(sea, base, smoothstep(0.012, 0.045, dt.r));
	}
	base *= 0.86 + 0.28 * fbm(n * 70.0) + 0.08 * (vnoise(n * 220.0) - 0.5);                              // fine ground detail so the facets do not read as flat triangles up close
	base = mix(base, base * vec3(0.50, 0.44, 0.38), spread * 0.65);                                       // scorched, ashen ground
	vec3 sunlight = mix(vec3(1.0, 0.62, 0.38), vec3(1.0, 0.95, 0.84), smoothstep(0.0, 0.5, nd));         // warm light low on the horizon
	vec3 lit = base * (vec3(0.07, 0.10, 0.19) + sunlight * max(nd, 0.0) * 1.25 * (1.0 - 0.38 * shadow * day));
	vec3 moon = base * vec3(0.06, 0.10, 0.20) * (1.0 - day);
	// the world on fire: bombed cities burn (flicker, now and then a flash), seen by day and night
	vec2 cell = floor(uv * vec2(420.0, 210.0));
	float ch = hash(vec3(cell, 1.0));
	float flick = 0.62 + 0.38 * sin(TIME * 6.0 + fbm(n * 38.0) * 24.0);                                  // flicker that varies smoothly across the ground
	float flash = smoothstep(0.975, 1.0, fract(TIME * 0.11 + ch)) * step(0.35, dt.a) * (1.0 - smoothstep(0.12, 0.34, length(fract(uv * vec2(420.0, 210.0)) - 0.5)));
	float glow = textureLod(data, uv, 1.5).a;
	vec3 fire = (vec3(1.0, 0.52, 0.18) * (dt.a * 0.9 + glow * 0.9) * flick + vec3(1.0, 0.8, 0.5) * flash * 1.4) * (0.45 + 0.55 * (1.0 - day)) * (1.0 - cc * 0.6);       // embers, the in-game napalm colour
	// green infection veins creeping out from the burning cities
	float r1 = 1.0 - abs(2.0 * fbm(n * 6.5 + vec3(1.7)) - 1.0);
	float r2 = 1.0 - abs(2.0 * fbm(n * 14.0 + vec3(4.1)) - 1.0);
	float veins = smoothstep(0.945, 0.99, r1) * smoothstep(0.25, 0.7, spread);
	float vp = 0.65 + 0.35 * sin(TIME * 1.3 + fbm(n * 3.0) * 14.0);
	vec3 toxic = vec3(0.34, 0.50, 0.14) * veins * vp * 0.75 * (1.0 - cc * 0.7);               // thin dark-olive spread, not neon
	// territories: shaded areas with an outline; the picked / hovered one glows
	vec4 tt = texture(territory, uv);
	int tid = int(tt.r * 255.0 + 0.5);
	vec3 tcol = vec3(0.0);
	vec3 tline = vec3(0.0);
	float tamt = 0.0;
	if (tid > 0) {
		vec4 rc = reg_col[tid - 1];
		float pulse = 0.5 + 0.5 * sin(TIME * 2.4);
		float on = (tid == sel_id ? 1.0 : 0.0) * (0.9 + 0.6 * pulse) + (tid == hov_id ? 0.7 : 0.0);
		float g = texture(territory_s, uv).g;
		float inside = smoothstep(0.42, 0.58, g);
		float line = 1.0 - smoothstep(0.0, 0.085, abs(g - 0.5));
		float halo = (1.0 - smoothstep(0.0, 0.30, abs(g - 0.5))) * 0.35;                              // soft glow outside and inside the outline                                     // a soft outline where the blurred mask crosses one half
		tcol = rc.rgb * (0.40 + 0.55 * day); tamt = clamp(rc.a * 1.3 * (1.0 + on * 0.5) * inside, 0.0, 0.38); tline = rc.rgb * (line * (0.75 + 0.3 * sin(TIME * 1.8) + 0.45 * on) + halo * (0.5 + 0.5 * sin(TIME * 1.8 + 1.0)) * 0.5);      // fill is mixed in (keeps its colour on bright ground), the outline is added
	}
	float rim = pow(1.0 - clamp(dot(N, VIEW), 0.0, 1.0), 3.0);
	vec3 rimc = vec3(0.20, 0.48, 1.0) * rim * (0.30 + 0.7 * smoothstep(-0.5, 0.4, nd));
	vec3 gnd = lit + moon; gnd = gnd / (1.0 + 0.5 * gnd) * 1.35;                                            // soft shoulder: sunlit peaks do not clip to white
	ALBEDO = mix(gnd, tcol, tamt) + (fire + toxic) * (1.0 - tamt * 1.4) + tline + rimc;
}
"""
const SHADER_SEA := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never;
uniform vec3 sun_dir = vec3(-0.45, 0.35, 0.82);
void fragment() {
	vec3 N = normalize(NORMAL); vec3 sun = normalize(sun_dir);
	float nd = dot(N, sun);
	float day = smoothstep(-0.10, 0.38, nd);
	float fres = pow(1.0 - clamp(dot(N, VIEW), 0.0, 1.0), 3.0);
	float glint = pow(max(dot(reflect(-sun, N), VIEW), 0.0), 200.0) * day;                               // sun glint
	float moon = pow(max(dot(reflect(-normalize(vec3(0.5, 0.4, 0.75)), N), VIEW), 0.0), 40.0) * (1.0 - day) * 0.25;     // faint moonlit sheen on the night side
	vec3 tint = mix(vec3(0.015, 0.08, 0.19), mix(vec3(0.03, 0.17, 0.38), vec3(0.10, 0.38, 0.55), fres * 1.6), day);      // deeper blue facing us, lighter toward the limb
	ALBEDO = tint + vec3(1.0, 0.95, 0.85) * glint * 0.4 + vec3(0.45, 0.6, 0.9) * (moon + fres * 0.40);
	ALPHA = clamp(0.30 + fres * 0.40 + glint * 0.5 + moon, 0.0, 0.95);
}
"""
const SHADER_CLOUDS := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never;
uniform sampler2D territory_s : filter_linear_mipmap, repeat_enable;
uniform sampler2D data : filter_linear_mipmap, repeat_enable;
uniform vec3 sun_dir = vec3(-0.45, 0.35, 0.82);
uniform float amount = 1.0;
varying vec3 obj;
void vertex() { obj = VERTEX; }
""" + NOISE + """
void fragment() {
	vec3 n = normalize(obj);
	vec2 uv = vec2(atan(n.x, n.z) / 6.2831853 + 0.5, 0.5 - asin(clamp(n.y, -1.0, 1.0)) / 3.1415927);
	float thin = 1.0 - 0.88 * smoothstep(0.02, 0.30, textureLod(territory_s, uv, 3.0).g);                 // the playable zones stay clear
	float over_land = step(0.02, textureLod(data, uv, 1.0).r);
	float c = cloud_cover(n, TIME) * amount * thin * mix(1.0, 0.45, over_land);                          // lighter over land so the terrain keeps its colour
	c *= smoothstep(0.08, 0.45, clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0));                          // no cloud silhouette beyond the limb
	float nd = dot(normalize(NORMAL), normalize(sun_dir));
	vec3 col = mix(vec3(0.07, 0.10, 0.11), vec3(0.70, 0.76, 0.74), smoothstep(-0.25, 0.45, nd));        // the in-game overcast: grey-green, not white
	col = mix(col, vec3(0.80, 0.62, 0.50), exp(-pow(nd / 0.15, 2.0)) * 0.25);
	col *= 0.82 + 0.30 * fbm(n * 22.0 + vec3(TIME * 0.01));                                              // cloud-top variation
	ALBEDO = col; ALPHA = pow(c, 1.15) * 0.78;
}
"""
const SHADER_ATMO := """
shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never;
uniform float fade = 1.0;
uniform vec3 sun_dir = vec3(-0.45, 0.35, 0.82);
void fragment() {
	float v = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float broad = pow(v, 2.6);
	float thin = pow(v, 8.0);                                                                            // thin bright layer hugging the limb
	float sd = dot(normalize(NORMAL), normalize(sun_dir));
	vec3 tint = mix(vec3(0.14, 0.38, 0.95), vec3(0.50, 0.76, 1.0), smoothstep(0.0, 0.8, sd));
	tint = mix(tint, vec3(1.0, 0.55, 0.3), exp(-pow(sd / 0.3, 2.0)) * 0.3);
	float k = 0.4 + 0.6 * smoothstep(-0.7, 0.3, sd);
	float mid = pow(v, 4.5);
	vec3 c = (tint * (broad * 0.9 + thin * 1.3) + vec3(0.10, 0.30, 0.95) * mid * 0.35) * k * fade;      // richer: a saturated mid layer under the bright limb line
	ALBEDO = c; ALPHA = clamp(broad * 0.9 + thin, 0.0, 1.0) * k * fade;
}
"""
const SHADER_ARC := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
void fragment() {
	float t = COLOR.r; float id = COLOR.g;
	float d = fract(t * 5.0 - TIME * 0.18 + id);
	float pulse = smoothstep(0.0, 0.05, d) * (1.0 - smoothstep(0.05, 0.30, d));
	float a = (0.10 + pulse * 0.9) * sin(t * 3.14159);
	ALBEDO = mix(vec3(0.35, 0.8, 1.0), vec3(1.0, 0.75, 0.35), step(0.5, COLOR.b)) * a * COLOR.a; ALPHA = a * COLOR.a;
}
"""

# subdiv 5 = 20480 faces (Medium/High), 4 = 5120 (Low).
func build(subdiv: int) -> void:
	_load_data()
	_planet_mat = _mat(SHADER_PLANET); _planet_mat.set_shader_parameter("data", _tex); _planet_mat.set_shader_parameter("territory", _ttex); _planet_mat.set_shader_parameter("territory_s", _ttex)
	var planet := MeshInstance3D.new(); planet.mesh = _build_planet(subdiv); planet.material_override = _planet_mat; _off(planet); add_child(planet)
	var sea := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = SEA_LEVEL; sm.height = 2.0 * SEA_LEVEL; sm.radial_segments = 96; sm.rings = 48
	_sea_mat = _mat(SHADER_SEA); sea.mesh = sm; sea.material_override = _sea_mat; _off(sea); add_child(sea)
	var shell := MeshInstance3D.new(); var cm := SphereMesh.new(); cm.radius = 1.055; cm.height = 2.11; cm.radial_segments = 96; cm.rings = 48
	_cloud_mat = _mat(SHADER_CLOUDS); _cloud_mat.set_shader_parameter("territory_s", _ttex); _cloud_mat.set_shader_parameter("data", _tex); shell.mesh = cm; shell.material_override = _cloud_mat; _off(shell); add_child(shell)
	var atmo := MeshInstance3D.new(); var am := SphereMesh.new(); am.radius = 1.17; am.height = 2.34; am.radial_segments = 64; am.rings = 32
	_atmo_mat = _mat(SHADER_ATMO); atmo.mesh = am; atmo.material_override = _atmo_mat; _off(atmo); add_child(atmo)
	_arcs = MeshInstance3D.new(); _arc_mat = _mat(SHADER_ARC); _arcs.material_override = _arc_mat; _off(_arcs); add_child(_arcs)
	set_sun(sun_dir)

func _mat(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new(); var s := Shader.new(); s.code = code; m.shader = s; return m

func _off(m: MeshInstance3D) -> void: m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func set_sun(d: Vector3) -> void:
	sun_dir = d
	for m in [_planet_mat, _sea_mat, _cloud_mat, _atmo_mat]: if m != null: (m as ShaderMaterial).set_shader_parameter("sun_dir", d)

# Territory API. ids are 1-based region indexes (0 = none). colors: one Color per region, rgb = tint, a = fill strength.
func set_territory_colors(colors: Array) -> void:
	var v := PackedVector4Array(); v.resize(8)
	for i in mini(8, colors.size()): var c := colors[i] as Color; v[i] = Vector4(c.r, c.g, c.b, c.a)
	_planet_mat.set_shader_parameter("reg_col", v)
func set_selected(id: int) -> void: _planet_mat.set_shader_parameter("sel_id", id)
func set_hover(id: int) -> void: _planet_mat.set_shader_parameter("hov_id", id)
func territory_at(d: Vector3) -> int:
	var n := d.normalized(); var lat := asin(n.y); var lon := atan2(n.x, n.z)
	var x := clampi(int(fposmod(lon / TAU + 0.5, 1.0) * _tw), 0, _tw - 1); var y := clampi(int((0.5 - lat / PI) * _th), 0, _th - 1)
	return _tbytes[(y * _tw + x) * 4]

# z = globe zoom 0..1: the atmosphere thins out and the cloud shards go away when zoomed on a region.
func set_zoom(z: float) -> void:
	_planet_mat.set_shader_parameter("smooth_amt", 0.25 + 0.7 * z)
	_atmo_mat.set_shader_parameter("fade", 1.0 - z * 0.85); _cloud_mat.set_shader_parameter("amount", 1.0 - 0.85 * z)

# ---- data ----
static func load_data() -> Image:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if not (d is Dictionary): return null
	var img := Image.new()
	if img.load_png_from_buffer(Marshalls.base64_to_raw(String((d as Dictionary).get("png", "")))) != OK: return null
	if img.get_format() != Image.FORMAT_RGBA8: img.convert(Image.FORMAT_RGBA8)
	return img

static func load_territory() -> Image:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(TERRITORY_PATH))
	if not (d is Dictionary): return null
	var img := Image.new()
	if img.load_png_from_buffer(Marshalls.base64_to_raw(String((d as Dictionary).get("png", "")))) != OK: return null
	if img.get_format() != Image.FORMAT_RGBA8: img.convert(Image.FORMAT_RGBA8)
	return img

# Share of the grid that is land (R above the sea-level mark): Earth is about 0.29-0.34.
static func land_fraction(img: Image) -> float:
	if img == null: return 0.0
	var b := img.get_data(); var n := 0; var total := img.get_width() * img.get_height()
	for i in total: if b[i * 4] > 4: n += 1
	return float(n) / float(total)

func _load_data() -> void:
	var img := load_data()
	if img == null: push_warning("globe: %s missing, the planet will be bare" % DATA_PATH); img = Image.create(8, 4, false, Image.FORMAT_RGBA8)
	_w = img.get_width(); _h = img.get_height(); _bytes = img.get_data()
	var mip := img.duplicate() as Image; mip.generate_mipmaps(); _tex = ImageTexture.create_from_image(mip)      # mip levels give the blurred outbreak map
	var ti := load_territory()
	if ti == null: ti = Image.create(8, 4, false, Image.FORMAT_RGBA8)
	_tw = ti.get_width(); _th = ti.get_height(); _tbytes = ti.get_data()
	var tm := ti.duplicate() as Image; tm.generate_mipmaps(); _ttex = ImageTexture.create_from_image(tm)

# Nearest sample (the grid is pre-blurred). ch: 0 R height, 1 G depth, 2 B biome, 3 A city. Returns 0..1.
func _s(lat: float, lon: float, ch: int) -> float:
	var x := clampi(int(fposmod(lon / TAU + 0.5, 1.0) * _w), 0, _w - 1)
	var y := clampi(int((0.5 - lat / PI) * _h), 0, _h - 1)
	return _bytes[(y * _w + x) * 4 + ch] / 255.0

# Bilinear sample (same channels as _s): the mesh heights and colours must not step between grid cells.
func _sb(lat: float, lon: float, ch: int) -> float:
	var fx := fposmod(lon / TAU + 0.5, 1.0) * _w - 0.5; var fy := clampf((0.5 - lat / PI) * _h - 0.5, 0.0, _h - 1.0)
	var x0 := int(floor(fx)); var y0 := int(fy); var tx := fx - x0; var ty := fy - y0
	var x1 := posmod(x0 + 1, _w); x0 = posmod(x0, _w); var y1 := mini(y0 + 1, _h - 1)
	var a := lerpf(float(_bytes[(y0 * _w + x0) * 4 + ch]), float(_bytes[(y0 * _w + x1) * 4 + ch]), tx)
	var b := lerpf(float(_bytes[(y1 * _w + x0) * 4 + ch]), float(_bytes[(y1 * _w + x1) * 4 + ch]), tx)
	return lerpf(a, b, ty) / 255.0

func _radius(lat: float, lon: float) -> float:
	var r := _sb(lat, lon, 0); var g := _sb(lat, lon, 1)
	var lw := smoothstep(0.0, 0.22, r)                    # coasts ramp up: no sawtooth cliffs where mountains meet the sea
	return lerpf(SEA_LEVEL - 0.002 - g * 0.008, SEA_LEVEL + 0.001 + r * RELIEF, lw)      # a shallow seafloor and a gentle shore: no spikes at coasts or the limb

# Height of the surface in the direction `d` (for pins and arcs), never below the waterline.
func surface_r(d: Vector3) -> float:
	var n := d.normalized(); return maxf(_radius(asin(n.y), atan2(n.x, n.z)), SEA_LEVEL)

# ---- planet mesh ----
func _build_planet(subdiv: int) -> ArrayMesh:
	var tris := _icosphere(subdiv)
	var vinfo := {}                                         # unique vertex -> [radius, colour] (shared, so the surface stays closed and colours blend)
	var verts := PackedVector3Array(); var cols := PackedColorArray(); var norms := PackedVector3Array(); var keys: Array[Vector3i] = []
	var acc := {}                                           # vertex -> sum of the face normals around it (smooth shading)
	var i := 0
	while i < tris.size():
		var p: Array[Vector3] = [tris[i], tris[i + 1], tris[i + 2]]; i += 3
		var vk: Array[Vector3i] = []; var vc: Array[Color] = []
		for k in 3:
			var key := Vector3i((p[k] * 4096.0).round()); vk.append(key)
			if not vinfo.has(key): vinfo[key] = _vertex(p[k])
			var info := vinfo[key] as Array
			p[k] = p[k] * float(info[0]); vc.append(info[1] as Color)
		var nrm := (p[1] - p[0]).cross(p[2] - p[0]).normalized()      # outward (the mesh is emitted clockwise below: Godot front faces are clockwise)
		for k in [0, 2, 1]:
			verts.append(p[k]); norms.append(nrm); cols.append(vc[k]); keys.append(vk[k])
			acc[vk[k]] = (acc[vk[k]] as Vector3 if acc.has(vk[k]) else Vector3.ZERO) + nrm
	faces = verts.size() / 3
	var smooth := PackedFloat32Array(); smooth.resize(keys.size() * 3)
	for k in keys.size():
		var sv := (acc[keys[k]] as Vector3).normalized(); smooth[k * 3] = sv.x; smooth[k * 3 + 1] = sv.y; smooth[k * 3 + 2] = sv.z
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts; arr[Mesh.ARRAY_NORMAL] = norms; arr[Mesh.ARRAY_COLOR] = cols; arr[Mesh.ARRAY_CUSTOM0] = smooth
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT); return m

# Radius and colour of one mesh vertex. The colour is always a land colour: the shader paints sea pixels itself, so coasts stay sharp.
func _vertex(d: Vector3) -> Array:
	var lat := asin(d.y); var lon := atan2(d.x, d.z)
	var jit := fposmod(sin(d.x * 91.7 + d.y * 47.3 + d.z * 13.1) * 43758.5453, 1.0) * 0.6 + 0.2
	var r := _sb(lat, lon, 0); var b := _sb(lat, lon, 2)
	var avg := (_sb(lat + 0.03, lon, 0) + _sb(lat - 0.03, lon, 0) + _sb(lat, lon + 0.03, 0) + _sb(lat, lon - 0.03, 0)) * 0.25
	var col := _face_color(lat, maxf(r, 0.1), b, jit)
	col.a = clampf(1.0 - 1.6 * maxf(0.0, avg - r) + 0.5 * maxf(0.0, r - avg), 0.72, 1.06)          # valleys sit a little darker
	return [_radius(lat, lon), col]

func _face_color(lat: float, r: float, b: float, jit: float) -> Color:
	var al := absf(lat)
	if b > 0.9: return Color(0.50, 0.54, 0.57).lerp(Color(0.45, 0.50, 0.54), jit)
	if b > 0.3: return Color(0.62, 0.55, 0.40).lerp(Color(0.54, 0.47, 0.34), jit)
	var low := Color(0.20, 0.34, 0.17).lerp(Color(0.27, 0.40, 0.20), jit)
	low = low.lerp(Color(0.36, 0.46, 0.38), clampf((al - deg_to_rad(50.0)) / deg_to_rad(22.0), 0.0, 1.0))      # taiga / tundra toward the poles
	var mid := Color(0.36, 0.35, 0.24).lerp(Color(0.31, 0.36, 0.22), jit)
	var high := Color(0.42, 0.40, 0.36).lerp(Color(0.50, 0.50, 0.52), jit)
	var c := low.lerp(mid, smoothstep(0.10, 0.30, r)).lerp(high, smoothstep(0.30, 0.52, r))
	return c.lerp(Color(0.56, 0.60, 0.64), smoothstep(0.72, 0.90, r) * (0.3 + 0.3 * jit))                                               # snow caps, grey-white

# Triangles (3 Vector3 per face, on the unit sphere) of an icosphere with `subdiv` subdivisions.
func _icosphere(subdiv: int) -> PackedVector3Array:
	var t := (1.0 + sqrt(5.0)) * 0.5
	var v: Array[Vector3] = []
	for p in [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0), Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]: v.append((p as Vector3).normalized())
	var f := [[0,11,5],[0,5,1],[0,1,7],[0,7,10],[0,10,11],[1,5,9],[5,11,4],[11,10,2],[10,7,6],[7,1,8],[3,9,4],[3,4,2],[3,2,6],[3,6,8],[3,8,9],[4,9,5],[2,4,11],[6,2,10],[8,6,7],[9,8,1]]
	var out := PackedVector3Array()
	for q in f: out.append(v[q[0]]); out.append(v[q[1]]); out.append(v[q[2]])
	for s in subdiv:
		var nx := PackedVector3Array(); var j := 0
		while j < out.size():
			var a := out[j]; var b := out[j + 1]; var c := out[j + 2]; j += 3
			var ab := ((a + b) * 0.5).normalized(); var bc := ((b + c) * 0.5).normalized(); var ca := ((c + a) * 0.5).normalized()
			nx.append_array(PackedVector3Array([a, ab, ca, ab, b, bc, ca, bc, c, ab, bc, ca]))
		out = nx
	return out

# Low-poly cloud shards, two layers (vertex colour R = layer) that drift at different speeds.
func _build_shards() -> ArrayMesh:
	var rg := RandomNumberGenerator.new(); rg.seed = 11
	var verts := PackedVector3Array(); var norms := PackedVector3Array(); var cols := PackedColorArray()
	for n in 14:
		var layer := float(n % 2)
		var cen := Vector3(rg.randf_range(-1, 1), rg.randf_range(-0.85, 0.85), rg.randf_range(-1, 1)).normalized()
		var side := cen.cross(Vector3.UP if absf(cen.y) < 0.9 else Vector3.RIGHT).normalized(); var fwd := cen.cross(side)
		var sz := rg.randf_range(0.025, 0.055); var alt := 1.085 + layer * 0.03
		var base := [cen * alt + side * sz, cen * alt - side * sz * 0.6 + fwd * sz * 0.8, cen * alt - side * sz * 0.6 - fwd * sz * 0.8]
		var top: Vector3 = cen * (alt + sz * 0.45)
		for k in 3:
			var p0: Vector3 = base[k]; var p1: Vector3 = base[(k + 1) % 3]
			var nn: Vector3 = (p1 - p0).cross(top - p0).normalized()
			verts.append(p0); verts.append(p1); verts.append(top)
			for q in 3: norms.append(nn); cols.append(Color(layer, 0, 0, 1))
		var nb: Vector3 = ((base[1] as Vector3) - base[0]).cross((base[2] as Vector3) - base[0]).normalized() * -1.0
		verts.append(base[0]); verts.append(base[2]); verts.append(base[1])
		for q in 3: norms.append(nb); cols.append(Color(layer, 0, 0, 1))
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = verts; arr[Mesh.ARRAY_NORMAL] = norms; arr[Mesh.ARRAY_COLOR] = cols
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); return m

# Lit routes (great-circle arcs) between pins: `dirs` are unit vectors, `pairs` are index pairs; shipping = cyan, flights = amber.
func set_routes(dirs: Array, pairs: Array) -> void:
	var verts := PackedVector3Array(); var cols := PackedColorArray(); var segs := 28
	for pi in pairs.size():
		var a: Vector3 = (dirs[pairs[pi][0]] as Vector3).normalized(); var b: Vector3 = (dirs[pairs[pi][1]] as Vector3).normalized()
		var ang := a.angle_to(b)
		if ang < 0.05: continue
		var fl := float(pi % 2); var idn := fmod(pi * 0.37, 1.0)
		var h0 := maxf(surface_r(a), surface_r(b)) + 0.012
		for s in segs:
			for e in 2:
				var t := float(s + e) / float(segs)
				var d := a.slerp(b, t)
				verts.append(d * (h0 + sin(t * PI) * 0.05 * (1.0 + fl * 0.5))); cols.append(Color(t, idn, fl, 1.0))
	if verts.is_empty(): _arcs.mesh = null; return
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = verts; arr[Mesh.ARRAY_COLOR] = cols
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arr); _arcs.mesh = m
