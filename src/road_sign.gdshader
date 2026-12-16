shader_type spatial;
render_mode cull_disabled;
uniform sampler2D sign_art : source_color, filter_linear_mipmap;

void fragment() {
	vec4 ink = texture(sign_art, UV);
	ALBEDO = FRONT_FACING ? ink.rgb : vec3(0.34, 0.35, 0.33);
	ALPHA = ink.a;
	ALPHA_SCISSOR_THRESHOLD = 0.48;
	ROUGHNESS = 0.85;
}
