shader_type spatial;
// Lamp glow: one camera-facing quad per lamp, all drawn by one MultiMesh (one draw call). Additive, never writes depth.
// Per-instance data: colour = lamp colour; custom.x = works (0 dead, 1 lit), .y = flicker amount, .z = random phase, .w = size scale.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform float lamps_on = 1.0;
uniform float max_dist = 260.0;
uniform float fog_end = 80.0;     // glows thin out toward the fog end (light in thick fog is mostly scattered away)
uniform float glow_mult = 1.0;     // brighter in street fog
uniform float size_mult = 1.0;     // lamps bloom wider in murk and rain
varying vec4 inst;
varying vec3 tint;
varying float fade;
void vertex() {
	inst = INSTANCE_CUSTOM;
	tint = COLOR.rgb;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	float s = inst.w * size_mult;
	// a little bigger far away so distant lamps still read as a glimmer, never smaller than a few pixels
	float dist = length((MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz);
	s *= 1.0 + dist * 0.012;
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(s, 0.0, 0.0, 0.0), vec4(0.0, s, 0.0, 0.0), vec4(0.0, 0.0, s, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	fade = (1.0 - smoothstep(max_dist * 0.7, max_dist, dist)) * mix(1.0, 0.4, smoothstep(12.0, fog_end, dist));
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y -= 0.10;                                                              // the glow sits under the hood, at the lens, not around the whole head
	float d = length(p);
	float below = mix(0.1, 1.0, smoothstep(-0.05, 0.25, p.y));                 // almost nothing above the lens: the lid is dark
	float edge = 1.0 - smoothstep(0.7, 1.0, d);                           // the quad never shows its rim
	float halo = exp(-d * d * 7.0) * 0.55 * edge;                         // soft gaussian bloom, no ring
	float core = exp(-d * 22.0) * 1.6 * edge;                             // small hot centre, soft edged (no flat white disc)
	float f = 1.0;
	if (inst.y > 0.0) {   // bursts of stutter, then steady
		float burst = step(0.62, fract(TIME * 0.45 + inst.z));
		f = 1.0 - inst.y * burst * (0.5 + 0.5 * sin(TIME * (25.0 + inst.z * 30.0) + inst.z * 50.0));
	}
	ALBEDO = tint * (halo + core) * below * lamps_on * inst.x * f * fade * glow_mult;
	ALPHA = 1.0;
}
