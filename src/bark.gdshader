shader_type spatial;
uniform sampler2D atlas : repeat_enable, filter_linear_mipmap;
varying float shade;
void vertex() {
	shade=0.64+0.36*fract(dot(MODEL_MATRIX[3].xz,vec2(0.15,0.29)));
}
void fragment() {
	vec4 grain=texture(atlas,UV*vec2(1.0,0.22));
	float base=0.60+grain.b*0.31+grain.g*0.45;
	ALBEDO=mix(vec3(0.39,0.315,0.24),vec3(0.21,0.195,0.12),smoothstep(0.68,1.0,UV.y))*shade*base;
	ROUGHNESS=0.94;
	SPECULAR=0.06;
}