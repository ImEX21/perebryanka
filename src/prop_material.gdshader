shader_type spatial;

uniform vec4 tint : source_color;
uniform int finish = 0;
varying vec3 part_point;

void vertex() {
	part_point = VERTEX;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.7, 17.3))) * 8065.1);
}

float noise(vec2 p) {
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	vec2 i = floor(p);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1)), f.x), f.y);
}

void fragment() {
	vec2 p = vec2(part_point.x, part_point.y + part_point.z);
	float fade = 1.0 - smoothstep(0.017, 0.14, max(length(dFdx(p)), length(dFdy(p))));
	float weather = noise(p * 8.0);
	vec3 color = tint.rgb;
	float rough = 0.81;
	float metal = 0.0;
	if (finish == 1) {
		vec2 grain_uv = p * vec2(7.0, 82.0);
		float grain = sin(grain_uv.y + noise(grain_uv * 0.65) * 3.5) * 0.065;
		color *= 0.88 + weather * 0.24 + grain * fade;
		rough = 0.87;
	} else if (finish == 2) {
		float seam = sin(part_point.z * 132.0);
		color *= 0.88 + weather * 0.21 + fade * seam * 0.06;
		rough = 0.64;
		metal = 0.28;
	} else {
		float threads = sin(p.x * 330.0) * sin(p.y * 290.0);
		color *= 0.87 + weather * 0.26 + threads * fade * 0.07;
		rough = 0.94;
	}
	ALBEDO = color;
	ROUGHNESS = rough;
	METALLIC = metal;
}
