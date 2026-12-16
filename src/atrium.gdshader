shader_type spatial;

uniform vec4 limestone : source_color;
uniform sampler2D finish_map : repeat_enable, filter_linear_mipmap;
uniform vec3 center;
varying vec3 hall;

void vertex() {
	hall=center+VERTEX*vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
}

void fragment() {
	vec2 p=hall.xz;
	vec2 q=abs(p);
	vec2 grid=p/0.85;
	vec2 delta=abs(fract(grid+0.5)-0.5);
	vec2 aa=clamp(fwidth(grid),vec2(0.001),vec2(0.28));
	vec2 joint=1.0-smoothstep(vec2(0.003),aa+0.006,delta);
	float grout=max(joint.x,joint.y)*(1.0-smoothstep(0.018,0.12,max(aa.x,aa.y)));
	vec4 grain=texture(finish_map,p*0.19);
	float variation=textureLod(finish_map,(floor(grid)+0.5)/512.0,0.0).a;
	vec3 stone=limestone.rgb*(0.78+0.19*grain.g+0.10*grain.b+0.14*variation);
	float border=min(abs(q.x-5.1),abs(q.y-11.9));
	stone=mix(stone,vec3(0.25,0.32,0.32),1.0-smoothstep(0.095,0.117,border));
	stone=mix(stone,vec3(0.78,0.61,0.36),1.0-smoothstep(0.01,0.026,abs(border-0.18)));
	stone*=1.0-grout*0.29;
	vec2 radial=abs(fract(p/vec2(5.2,5.0)+0.5)-0.5);
	float pools=1.0-smoothstep(0.0,0.62,length(radial));
	float shade=1.0;
	if(hall.y<1.0) {
		vec2 bench=max(abs(q-vec2(2.6,p.y>0.0?14.8:15.0))-vec2(1.11,0.32),vec2(0.0));
		float planter=distance(q,vec2(7.1,p.y>0.0?14.8:15.0));
		shade-=0.5*(1.0-smoothstep(0.0,0.68,min(length(bench),max(0.0,planter-0.28))));
	}
	ALBEDO=stone*shade;
	EMISSION=stone*shade*vec3(1.0,0.89,0.72)*(0.12+0.27*pools);
	ROUGHNESS=0.36+0.08*grain.r+0.3*grout;
	SPECULAR=0.26;
}