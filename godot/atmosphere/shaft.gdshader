shader_type spatial;
// A stylised sun shaft: a tall soft-edged streak of warm light. Additive, depth-tested (buildings hide parts of it, so shafts "pass through gaps"),
// never writes depth. A few of these replace the fullscreen god-ray pass on Medium.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform vec3 tint : source_color = vec3(1.0, 0.7, 0.4);
uniform float strength = 0.3;
uniform float seed = 0.0;
varying float vlen;
void vertex() { vlen = UV.y; }
void fragment() {
	float edge = smoothstep(0.0, 0.35, UV.x) * smoothstep(1.0, 0.65, UV.x);                 // soft sides
	float along = smoothstep(0.0, 0.25, UV.y) * smoothstep(1.0, 0.45, UV.y);               // fades in at the sun end and out toward the ground
	float stripes = 0.55 + 0.45 * sin(UV.x * 22.0 + seed * 7.0) * sin(UV.x * 9.0 + seed * 3.0);   // a few streaks inside the beam
	float flick = 0.85 + 0.15 * sin(TIME * 0.3 + seed * 5.0);                              // very slow breathing
	ALBEDO = tint * edge * along * stripes * flick * strength;
	ALPHA = 1.0;
}
