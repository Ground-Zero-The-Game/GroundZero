shader_type spatial;
// Wind sway for the pack's foliage (trees, bushes, grass). Looks like the StandardMaterial3D it replaces (atlas albedo, alpha scissor,
// normal map, emission, rough 0.8, two sided); only the vertices move. atmo_wind is set by weather.gd (1 calm .. 3 storm).
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
global uniform float atmo_wind;
uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float scissor = 0.5;
uniform bool use_scissor = false;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float normal_depth = 1.0;
uniform bool use_normal = false;
uniform vec3 emission : source_color = vec3(0.0);
uniform sampler2D emission_tex : source_color, hint_default_black, filter_linear_mipmap, repeat_enable;
uniform bool emission_multiply = false;
uniform bool use_emission = false;
uniform float roughness = 0.8;
uniform float specular = 0.5;
uniform vec3 uv1_scale = vec3(1.0);
uniform vec3 uv1_offset = vec3(0.0);
uniform float base_height = 1.5;    // metres of the plant (model space) that stay still (the trunk / roots)
uniform float span = 6.0;           // height over which the sway grows to full
uniform float amplitude = 0.07;     // metres at the top at wind 1
uniform float motion = 1.0;         // Calm slider / Reduce motion

void vertex() {
	float w = clamp((VERTEX.y - base_height) / span, 0.0, 1.0);
	w *= w;
	vec3 o = MODEL_MATRIX[3].xyz;
	float ph = o.x * 0.37 + o.z * 0.53;
	float t = TIME * (1.1 + 0.25 * atmo_wind);
	float s = sin(t + ph) + 0.4 * sin(t * 2.3 + ph * 1.7 + VERTEX.x * 0.8);
	vec2 push = vec2(0.8, 0.6) * s * amplitude * atmo_wind * w * motion;
	// the push is in world space: bring it into the model's (rotated, scaled) space
	mat3 inv = inverse(mat3(MODEL_MATRIX[0].xyz, MODEL_MATRIX[1].xyz, MODEL_MATRIX[2].xyz));
	VERTEX += inv * vec3(push.x, 0.0, push.y);
	UV = UV * uv1_scale.xy + uv1_offset.xy;
}

void fragment() {
	vec4 c = texture(albedo_tex, UV) * albedo;
	ALBEDO = c.rgb;
	if (use_scissor) { ALPHA = c.a; ALPHA_SCISSOR_THRESHOLD = scissor; }
	if (use_normal) { NORMAL_MAP = texture(normal_tex, UV).rgb; NORMAL_MAP_DEPTH = normal_depth; }
	if (use_emission) EMISSION = emission_multiply ? emission * texture(emission_tex, UV).rgb : emission + texture(emission_tex, UV).rgb;
	ROUGHNESS = roughness;
	SPECULAR = specular;
}
