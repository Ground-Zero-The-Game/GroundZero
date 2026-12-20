shader_type spatial;
// Lamp glow: one camera-facing quad per lamp, all drawn by one MultiMesh (one draw call). Additive, never writes depth.
// Per-instance data: colour = lamp colour; custom.x = works (0 dead, 1 lit), .y = flicker amount, .z = random phase, .w = size scale.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform float lamps_on = 1.0;
uniform float max_dist = 260.0;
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
	fade = 1.0 - smoothstep(max_dist * 0.7, max_dist, dist);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float halo = pow(max(1.0 - d, 0.0), 2.6) * 0.7;
	float core = smoothstep(0.16, 0.0, d) * 2.5;
	float f = 1.0;
	if (inst.y > 0.0) {   // bursts of stutter, then steady
		float burst = step(0.62, fract(TIME * 0.45 + inst.z));
		f = 1.0 - inst.y * burst * (0.5 + 0.5 * sin(TIME * (25.0 + inst.z * 30.0) + inst.z * 50.0));
	}
	ALBEDO = tint * (halo + core) * lamps_on * inst.x * f * fade * glow_mult;
	ALPHA = 1.0;
}
