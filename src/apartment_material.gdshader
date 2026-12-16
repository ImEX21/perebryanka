shader_type spatial;

uniform vec4 base_color : source_color = vec4(1.0);
uniform int pattern = 0;
uniform float tile_scale = 1.0;
varying vec3 model_pos;
varying vec3 local_normal;

void vertex() {
	model_pos = VERTEX;
	local_normal = NORMAL;
}

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.545);
}

void fragment() {
	vec2 p;
	vec3 n = abs(local_normal);
	if (n.y > n.x && n.y > n.z) {
		p = model_pos.xz;
	} else if (n.x > n.z) {
		p = model_pos.zy;
	} else {
		p = model_pos.xy;
	}
	p *= tile_scale;
	float variation = hash21(floor(p * 31.0));
	vec3 color = base_color.rgb;
	if (pattern == 1) {
		float row = floor(p.y * 7.0);
		vec2 grid = vec2(p.x * 5.0 + mod(row, 2.0) * 0.5, p.y * 7.0);
		vec2 edge = min(fract(grid), 1.0-fract(grid));
		float seam = 1.0-smoothstep(0.01, 0.028, min(edge.x,edge.y));
		float plank = hash21(floor(grid));
		float grain = sin(p.x*96.0+sin(p.y*38.0)*2.0)*0.018;
		color *= 0.90+0.19*plank+grain-0.30*seam;
	} else if (pattern == 2) {
		vec2 grid = p*9.0;
		vec2 edge = min(fract(grid), 1.0-fract(grid));
		float seam = 1.0-smoothstep(0.025,0.052,min(edge.x,edge.y));
		color *= 0.94+0.08*hash21(floor(grid))-0.22*seam;
	} else if (pattern == 3) {
		float stripe = smoothstep(0.47,0.49,abs(fract(p.x*7.0)-0.5));
		float weave = sin(p.y*190.0)*sin(p.x*165.0)*0.022;
		color *= 0.96+weave-0.10*stripe;
	} else if (pattern == 4) {
		float weave = sin(p.x*350.0)*sin(p.y*290.0)*0.035;
		color *= 0.93+weave+variation*0.07;
	} else {
		color *= 0.975+variation*0.05;
	}
	ALBEDO = color;
	ROUGHNESS = 0.88;
}
