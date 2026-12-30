shader_type spatial;
// Sun disc, moon and stars on a big sphere that follows the camera. Additive, never writes depth. Stylised: a chunky sun disc
// with a soft glow, a crescent-ish moon, small twinkling stars. Amounts come from skyfx.gd (time of day, weather).
render_mode unshaded, blend_add, cull_front, depth_draw_never, fog_disabled, shadows_disabled;
uniform vec3 sun_dir = vec3(0.0, 0.5, 1.0);
uniform vec3 sun_color : source_color = vec3(1.0, 0.7, 0.35);
uniform float sun_amount = 0.0;
uniform vec3 moon_dir = vec3(0.0, 0.6, -1.0);
uniform float moon_amount = 0.0;
uniform float star_amount = 0.0;
uniform float twinkle = 1.0;
uniform vec3 horizon_color : source_color = vec3(0.8, 0.4, 0.3);
uniform float horizon_amount = 0.0;
varying vec3 dir;
float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
void vertex() { dir = normalize(VERTEX); }
void fragment() {
	vec3 d = normalize(dir);
	vec3 col = vec3(0.0);
	float ds = dot(d, normalize(sun_dir));
	float disc = smoothstep(0.9983, 0.9988, ds);
	float glow = pow(max(ds, 0.0), 60.0) * 0.55 + pow(max(ds, 0.0), 8.0) * 0.12;
	col += sun_color * (disc * 2.2 + glow) * sun_amount;
	vec3 m = normalize(moon_dir);
	float dm = dot(d, m);
	float mdisc = smoothstep(0.9990, 0.9993, dm);
	float bite = smoothstep(0.9990, 0.9993, dot(d, normalize(m + vec3(0.012, 0.004, 0.0))));   // a shaded side: a second disc taken partly off (a deep bite read as an eclipse)
	col += vec3(0.85, 0.92, 1.0) * max(mdisc - bite * 0.3, 0.0) * 1.2 * moon_amount + vec3(0.5, 0.65, 1.0) * pow(max(dm, 0.0), 420.0) * 0.18 * moon_amount;
	vec3 p = d * 90.0; vec3 cell = floor(p); vec3 f = fract(p) - 0.5;
	float h = hash(cell);
	vec3 jit = vec3(hash(cell + 1.7), hash(cell + 5.3), hash(cell + 9.1)) - 0.5;
	float star = step(0.975, h) * smoothstep(0.16, 0.0, length(f - jit * 0.5));
	star *= 0.6 + 0.4 * sin(TIME * twinkle * (1.5 + h * 6.0) + h * 40.0);
	col += vec3(0.9, 0.95, 1.0) * star * star_amount * smoothstep(0.02, 0.25, d.y);
	// a warm glow band along the horizon and a faint lift overhead: the painted dome gave the sky its gradient, away from golden hour this does
	col += horizon_color * (pow(1.0 - clamp(abs(d.y), 0.0, 1.0), 5.0) * 0.9 + 0.12) * horizon_amount;
	ALBEDO = col;
	ALPHA = 1.0;
}
