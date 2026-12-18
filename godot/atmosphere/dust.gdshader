shader_type spatial;
// Dust motes: soft round camera-facing dots, additive. Colour and brightness come from the particle colour.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
varying vec4 pc;
void vertex() {
	pc = COLOR;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}
void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float a = pow(max(1.0 - d, 0.0), 2.0);
	ALBEDO = pc.rgb * a * pc.a;
	ALPHA = 1.0;
}
