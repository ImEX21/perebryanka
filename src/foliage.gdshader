shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
uniform sampler2D canopy : repeat_disable, filter_linear_mipmap;
uniform vec4 leaf_color : source_color;
varying float tone;
varying float level;
varying float facing;
void vertex(){
	vec3 origin=MODEL_MATRIX[3].xyz;
	vec3 eye=normalize(CAMERA_POSITION_WORLD-origin);
	facing=abs(dot(eye,normalize(MODEL_NORMAL_MATRIX*NORMAL)))+smoothstep(0.82,0.98,abs(eye.y))*0.2;
	tone=fract(dot(origin.xz,vec2(0.131,0.17)));
	level=clamp(0.50+VERTEX.y*0.16,0.12,1.0);
	float wind=sin(TIME*1.6+origin.x+VERTEX.z*1.7);
	VERTEX.x+=wind*level*(1.0-UV.y)*0.084;
	NORMAL=normalize(vec3(VERTEX.x,VERTEX.y*0.52+1.6,VERTEX.z));
}
void fragment(){
	if (!FRONT_FACING) NORMAL=-NORMAL;
	vec4 twig=texture(canopy,UV);
	if(twig.a<0.44 || facing<0.16) discard;
	vec3 leaf=mix(leaf_color.rgb*vec3(0.70,0.89,0.8),leaf_color.rgb*vec3(1.37,1.13,0.77),tone);
	ALBEDO=mix(vec3(0.185,0.14,0.08),leaf*(0.43+0.97*twig.r)*(0.60+0.52*level),smoothstep(0.13,0.65,twig.g));
	ROUGHNESS=0.94;
	SPECULAR=0.09;
}
