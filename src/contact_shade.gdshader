shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
void fragment(){
	vec2 a=abs(2.0*UV-1.0);
	vec2 edge=max(a-vec2(0.39,0.57),vec2(0.0))/vec2(0.61,0.43);
	ALBEDO=vec3(0.016,0.014,0.021);
	ALPHA=0.56*(1.0-smoothstep(0.05,1.0,length(edge)));
}
