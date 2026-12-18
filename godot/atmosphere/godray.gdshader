shader_type spatial;
// Screen-space god rays: a fullscreen pass that smears the bright sky toward the sun's screen position, so light streams through
// gaps in buildings and trees. Additive and warm, stylised (soft, slightly exaggerated). Costs `samples` x 2 texture reads per pixel.
render_mode unshaded, blend_add, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform vec2 sun_uv = vec2(0.5, 0.3);
uniform float strength = 1.0;
uniform vec3 tint : source_color = vec3(1.0, 0.7, 0.4);
uniform int samples = 12;
uniform float density = 0.92;
uniform float decay = 0.94;
uniform float lo = 0.3;     // luminance where a pixel starts to radiate
uniform float hi = 0.7;
void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); }
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 delta = (sun_uv - uv) * density / float(samples);
	vec2 p = uv + delta * fract(sin(dot(uv * 91.7, vec2(12.9898, 78.233))) * 43758.5453);   // jitter hides banding
	float w = 1.0; float acc = 0.0;
	for (int i = 0; i < samples; i++) {
		p += delta;
		vec3 c = texture(screen_tex, p).rgb;                                // bright pixels (sky, lit walls) radiate, dark ones block
		float lum = dot(c, vec3(0.299, 0.587, 0.114));
		acc += smoothstep(lo, hi, lum) * w;
		w *= decay;
	}
	acc /= float(samples);
	float toward = 1.0 - clamp(length(sun_uv - uv) * 0.9, 0.0, 1.0);          // brightest near the sun
	float here = smoothstep(lo, hi, dot(texture(screen_tex, uv).rgb, vec3(0.299, 0.587, 0.114)));
	ALBEDO = tint * acc * strength * (0.4 + 0.9 * toward) * mix(1.0, 0.1, here);   // shafts hang in front of the scene; bright areas (sky) barely change
	ALPHA = 1.0;
}
