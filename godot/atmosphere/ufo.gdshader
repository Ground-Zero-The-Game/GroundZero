shader_type spatial;
// A tiny far-off craft: a pale core with a red and a blue light circling it. Additive, billboard, never writes depth.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform float amount = 1.0;
varying vec2 uvv;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float core = smoothstep(0.22, 0.0, length(p));
	float a = TIME * 9.0;
	vec2 o1 = vec2(cos(a), sin(a)) * 0.5; vec2 o2 = -o1;
	float l1 = smoothstep(0.16, 0.0, length(p - o1)); float l2 = smoothstep(0.16, 0.0, length(p - o2));
	vec3 col = vec3(0.85, 0.95, 1.0) * core * 1.4 + vec3(1.0, 0.15, 0.1) * l1 * 1.6 + vec3(0.2, 0.4, 1.0) * l2 * 1.6;
	ALBEDO = col * amount;
	ALPHA = 1.0;
}
