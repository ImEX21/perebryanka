shader_type sky;
uniform sampler2D atlas : repeat_enable, filter_linear_mipmap;
void sky() {
	vec3 d = EYEDIR;
	float elevation = max(d.y,0.0);
	float sun = max(dot(d,LIGHT0_DIRECTION),0.0);
	vec3 horizon = vec3(0.74,0.81,0.84);
	vec3 blue = mix(horizon,vec3(0.13,0.37,0.63),pow(elevation,0.48));
	vec2 plane = d.xz / (0.055+elevation);
	vec3 m = texture(atlas,plane*0.093).rgb;
	float cloud = smoothstep(0.51,0.72,m.r*0.8+m.g*0.2+0.07*(m.b-0.5));
	vec3 light = mix(vec3(0.64,0.72,0.80),vec3(1.0,0.98,0.93),m.g+0.36*sun);
	blue = mix(blue,light,cloud*smoothstep(0.01,0.19,elevation));
	blue += vec3(1.0,0.82,0.6)*(pow(sun,18.0)*0.18+pow(sun,420.0)*0.66+smoothstep(0.9997,0.99993,sun));
	COLOR = mix(vec3(0.2,0.24,0.26),blue,smoothstep(-0.4,0.0,d.y));
}
