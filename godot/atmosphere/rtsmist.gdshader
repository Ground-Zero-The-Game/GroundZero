shader_type spatial;
// Ground mist seen from the high RTS camera: a big flat sheet low over the streets with slow drifting noise, so the top-down city is not flat.
// One quad, unshaded alpha, depth-tested (rooftops stand out of it). Hidden unless the camera is high.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform vec3 tint : source_color = vec3(0.7, 0.75, 0.85);
uniform float amount = 0.3;
uniform float drift = 0.0;
varying vec3 wpos;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wpos.xz * 0.012 + vec2(drift, drift * 0.6);
	float n = vnoise(p) * 0.6 + vnoise(p * 2.3 + 7.0) * 0.3 + vnoise(p * 5.1 + 3.0) * 0.1;
	float cloud = smoothstep(0.35, 0.8, n);                    // patchy banks, clear gaps
	float edge = 1.0 - smoothstep(0.55, 1.0, length(UV * 2.0 - 1.0));   // fades out toward the sheet's rim
	ALBEDO = tint;
	ALPHA = cloud * edge * amount;
}
