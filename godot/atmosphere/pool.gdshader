shader_type spatial;
// Light pool on the ground under a street lamp: one flat additive quad per lamp, all in one MultiMesh (one draw call). Soft gaussian, no rim.
// Per-instance: colour = lamp colour; custom.x = works, .y = flicker amount, .z = random phase.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform float lamps_on = 1.0;
uniform float pool_size = 11.0;     // metres across
uniform float strength = 0.55;
uniform float fog_end = 80.0;
varying vec4 inst;
varying vec3 tint;
varying float fade;
void vertex() {
	inst = INSTANCE_CUSTOM;
	tint = COLOR.rgb;
	VERTEX.xz *= pool_size;
	float dist = length((MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz);
	fade = 1.0 - smoothstep(fog_end * 0.45, fog_end * 1.05, dist);
}
void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float g = exp(-d * d * 6.5) * (1.0 - smoothstep(0.75, 1.0, d));
	float f = 1.0;
	if (inst.y > 0.0) {
		float burst = step(0.62, fract(TIME * 0.45 + inst.z));
		f = 1.0 - inst.y * burst * (0.5 + 0.5 * sin(TIME * (25.0 + inst.z * 30.0) + inst.z * 50.0));
	}
	ALBEDO = tint * g * strength * lamps_on * inst.x * f * fade;
	ALPHA = 1.0;
}
