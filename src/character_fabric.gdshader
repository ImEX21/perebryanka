shader_type spatial;
render_mode cull_disabled;

uniform vec4 color : source_color;
uniform int weave = 1;
uniform bool gym_outfit = false;
uniform int gym_piece = 0;
uniform vec4 gym_skin : source_color = vec4(0.84, 0.66, 0.56, 1.0);
varying vec3 bind_position;

void vertex() { bind_position = VERTEX; }

float hash(vec2 point) {
	return fract(sin(dot(point, vec2(127.1, 311.7))) * 43758.54);
}

void fragment() {
	vec2 uv = UV;
	float fade = 1.0 - smoothstep(0.003, 0.016, max(fwidth(uv.x), fwidth(uv.y)));
	float fiber = sin((uv.x + uv.y * 0.47) * 1130.0);
	float cross_thread = sin((uv.x * 0.37 - uv.y) * 1520.0);
	float fleck = hash(floor(uv * vec2(280, 415))) - 0.5;
	float wear = sin(uv.y * 55.0 + sin(uv.x * 19.0) * 1.4) * 0.028;
	float grain = (fiber * cross_thread * 0.045 + fleck * 0.07) * fade;
	if (weave == 3) {
		wear = sin(uv.x * 63.0 + uv.y * 84.0) * 0.057;
		grain *= 0.66;
	}
	vec3 tint = color.rgb;
	if (gym_outfit) {
		if (gym_piece == 1) {
			tint = (abs(bind_position.x) > 0.19 && UV.y < 1.37) ? gym_skin.rgb : vec3(0.93, 0.92, 0.86);
		} else if (gym_piece == 2) {
			tint = UV.y < 0.52 ? gym_skin.rgb : vec3(0.16, 0.19, 0.21);
		} else if (gym_piece == 3) {
			tint = vec3(0.91, 0.90, 0.85);
		}
	}
	ALBEDO = tint * (0.99 + wear + grain);
	ROUGHNESS = weave == 2 ? 0.83 : 0.93;
	SPECULAR = weave == 2 ? 0.26 : 0.13;
}
