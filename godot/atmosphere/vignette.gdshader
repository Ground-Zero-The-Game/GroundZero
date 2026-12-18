shader_type canvas_item;
// Soft screen-edge darkening with a slight cool tint, like a lens. One fullscreen quad, almost free.
uniform float strength = 0.35;
uniform vec3 tint : source_color = vec3(0.05, 0.03, 0.1);
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.x *= 0.85;
	float v = smoothstep(0.55, 1.45, length(p));
	COLOR = vec4(tint, v * strength);
}
