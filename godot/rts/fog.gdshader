shader_type spatial;
// RTS fog of war: one fullscreen pass that finds each pixel's ground position from the view ray
// and looks it up in the reveal mask (R = visible now, G = explored before). Unexplored ground sits under
// chunky, drifting cartoon cloud bands; explored ground is dimmed and cooled; visible ground is untouched.
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, blend_mix;

uniform sampler2D mask : filter_linear, repeat_disable;
uniform float plane_y = 0.0;
uniform vec2 map_origin = vec2(-330.0, -330.0);
uniform float map_size = 660.0;
uniform vec4 haze_warm : source_color = vec4(0.62, 0.44, 0.42, 1.0);
uniform vec4 haze_cold : source_color = vec4(0.24, 0.22, 0.36, 1.0);
uniform vec4 dim_tint : source_color = vec4(0.30, 0.32, 0.45, 1.0);
uniform float t = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return vnoise(p) * 0.55 + vnoise(p * 2.1 + 7.3) * 0.3 + vnoise(p * 4.3 + 3.1) * 0.15; }

void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); }

void fragment() {
	// World position from the view ray meeting the ground plane (y = 0): no depth buffer, so no precision, reversed-Z or MSAA differences
	// between renderers (the depth version striped in Forward+). Rooftops line up with the ground behind them, which reads fine from above.
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, 0.5, 1.0);
	vec3 dir = normalize((INV_VIEW_MATRIX * vec4(normalize(v.xyz / v.w), 0.0)).xyz);
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	bool sky = dir.y > -0.02;
	float tt = sky ? 0.0 : (plane_y - cam.y) / dir.y;
	vec3 w = cam + dir * tt;
	vec2 uv = (w.xz - map_origin) / map_size;
	// wobble the lookup so edges are organic, not a grid
	float n = fbm(w.xz * 0.045 + vec2(t * 0.6, t * 0.25));
	vec2 m = texture(mask, uv + (vec2(n, fbm(w.xz * 0.05 + 9.0)) - 0.5) * 0.012).rg;
	float vis = smoothstep(0.35, 0.75, m.r);
	float exp_ = smoothstep(0.2, 0.7, m.g);
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0 || sky) { vis = 0.0; exp_ = 0.0; }
	// chunky cloud bands: posterised noise lit from one side (a cartoon puff look)
	float c = fbm(w.xz * 0.03 + vec2(t * 0.8, -t * 0.3));
	float bands = floor(c * 4.0) / 4.0;
	float lit = fbm(w.xz * 0.03 + vec2(t * 0.8, -t * 0.3) + vec2(0.04, 0.04));
	float rim = clamp((c - lit) * 12.0 + 0.5, 0.0, 1.0);
	vec3 cloud = mix(haze_cold.rgb, haze_warm.rgb, bands * 0.8 + rim * 0.35);
	float a_unexp = 0.96;
	vec3 col = cloud;
	float alpha = a_unexp;
	// explored: dim, cool, see-through
	vec3 dim = dim_tint.rgb;
	col = mix(col, dim, exp_);
	alpha = mix(alpha, 0.5, exp_);
	// visible: gone, with a soft warm rim where it clears
	float rimw = (1.0 - abs(vis * 2.0 - 1.0)) * 0.35;
	col = mix(col, haze_warm.rgb, rimw);
	alpha = mix(alpha, 0.0, vis) + rimw * 0.25;
	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
