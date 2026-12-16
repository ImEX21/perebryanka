shader_type spatial;

uniform vec4 base_color : source_color;
uniform bool water = false;
uniform sampler2D blades : repeat_enable, filter_linear_mipmap_anisotropic;
uniform int pattern = 0;
uniform float depth_layer = 0.0;
varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	// Reversed depth, with just enough separation to avoid flicker at a distance.
	POSITION.z += POSITION.w * depth_layer * 0.00000018;
}

uniform sampler2D atlas : repeat_enable, filter_linear_mipmap;
void fragment() {
	vec2 p = world_position.xz;
	vec4 dirt = texture(atlas,p*0.047);
	vec4 chips = texture(atlas,p*0.237);
	vec4 soil = texture(atlas,p*0.0105);
	float coarse = soil.r;
	float detail = 1.0-smoothstep(0.04,0.20,max(length(dFdx(p)),length(dFdy(p))));
	float flecks = chips.a-0.5;
	vec3 tint = base_color.rgb;
	float relief = 0.015;
	if (pattern == 1) {
		float repaired = smoothstep(0.68,0.74,soil.g*0.7+dirt.r*0.3);
		tint *= 0.78+soil.r*0.16+dirt.r*0.14+dirt.g*0.14+0.31*flecks+0.24*(chips.b-0.5)-repaired*0.17;
		if (UV.y > 0.0) {
			float tread = abs(fract(UV.x*max(1.0,round(UV.y/3.2)))-0.5);
			tint *= 1.0-0.105*(1.0-smoothstep(0.04,0.15,abs(tread-0.236)));
			tint *= 0.82+0.18*smoothstep(0.0,0.44,min(UV.x,1.0-UV.x)*UV.y);
		}
		relief=0.075;
	} else if (pattern>=2) {
		vec2 grid=p/(pattern==3 ? vec2(0.26,0.4) : vec2(0.53,0.53));
		grid.x+=mod(floor(grid.y),2.0)*0.5;
		vec2 edge=0.5-abs(fract(grid)-0.5);
		float join=min(edge.x,edge.y);
		float seam=1.0-smoothstep(0.004,0.025,join);
		float slab=0.5+(textureLod(atlas,(floor(grid)+0.5)/512.0,0.0).a-0.5)*(1.0-smoothstep(0.1,0.5,max(length(dFdx(p)),length(dFdy(p)))));
		tint *= 0.82+0.17*dirt.r+0.14*soil.g+0.14*flecks+(slab-0.5)*0.12+detail*((slab-0.5)*0.07-seam*0.40);
		relief=0.04;
	} else if (pattern==-1) {
		float dry=smoothstep(0.40,0.73,soil.g*0.46+dirt.r*0.3+soil.r*0.24);
		tint=mix(vec3(0.255,0.333,0.19),vec3(0.49,0.48,0.277),dry);
		tint*=0.68+dirt.g*0.29+chips.r*0.33+0.37*flecks+0.42*(chips.b-0.5);
		float blade=texture(blades,p*0.28).r-0.51;
		tint*=1.0+blade*0.99;
		tint+=vec3(0.18,0.12,0.047)*max(0.0,blade)*dry;
		relief=0.22;
	} else {
		tint*=0.87+0.20*dirt.r+0.07*chips.g+0.18*flecks;
	}
	ALBEDO=tint;
	NORMAL=normalize(NORMAL + mat3(VIEW_MATRIX)*vec3(chips.b-0.5,0.0,flecks)*relief*detail);
	ROUGHNESS=0.91;
	SPECULAR=0.14;
	if (water) {
		float wave = sin(dot(p, vec2(0.32, 0.71)) + TIME * 0.65) * sin(dot(p, vec2(0.76, -0.22)) - TIME * 0.42);
		float ripples = sin(dot(p, vec2(2.2, 1.5)) + TIME * 1.1) * sin(dot(p, vec2(-1.3, 2.7)) - TIME * 0.75);
		ALBEDO = mix(vec3(0.075,0.22,0.27),vec3(0.25,0.43,0.45),clamp(0.48+0.20*wave+0.10*coarse,0.0,1.0));
		float fresnel=pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),3.0);
		ALBEDO=mix(ALBEDO*vec3(0.55,0.76,0.82),vec3(0.52,0.68,0.75),fresnel*0.88);
		ALBEDO += vec3(0.07,0.09,0.08)*pow(max(0.0,ripples),8.0)*detail;
		ROUGHNESS = 0.24;
		METALLIC = 0.08;
		SPECULAR = 0.55;
		NORMAL = normalize(NORMAL + vec3(0.06*cos(dot(p,vec2(0.32,0.71))+TIME*0.65),0.06*sin(dot(p,vec2(0.76,-0.22))-TIME*0.42),0.0));
	}
}
