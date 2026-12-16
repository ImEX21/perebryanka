shader_type spatial;
render_mode cull_disabled;

uniform sampler2D atlas : repeat_enable, filter_linear_mipmap;
varying vec3 wall_color;
varying vec3 world_position;
varying vec2 building;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	building = COLOR.rg;
	wall_color = UV2.x<0.5 ? vec3(0.61,0.565,0.51) : (UV2.x<1.5 ? vec3(0.57,0.60,0.59) :
		(UV2.x<2.5 ? vec3(0.615,0.52,0.46) : (UV2.x<3.5 ? vec3(0.65,0.61,0.55) : vec3(0.54,0.58,0.59))));
}

float hash(vec2 p) {
	vec3 q = fract(p.xyx*vec3(0.1031,0.1030,0.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

float band(float lo, float hi, float x, float fade) {
	return smoothstep(lo - fade, lo + fade, x) * (1.0 - smoothstep(hi - fade, hi + fade, x));
}

void fragment() {
	int style = int(floor(building.x * 4.0 + 0.5));
	float seed = floor(building.y * 255.0 + 0.5);
	vec2 uv = UV;
	vec2 grid = uv / vec2(style == 3 ? 3.7 : 2.45, 3.0);
	vec2 cell = fract(grid);
	vec2 block = floor(grid);
	vec2 blur = clamp(fwidth(grid), vec2(0.006), vec2(0.19));
	float detail = 1.0 - smoothstep(0.12, 0.62, max(blur.x, blur.y));
	float fine = 1.0 - smoothstep(0.035, 0.20, max(fwidth(uv.x), fwidth(uv.y)));
	vec2 weather_uv = vec2(uv.x + dot(world_position.xz - vec2(uv.x), vec2(0.11, 0.18)), uv.y);
	vec4 patina=texture(atlas,weather_uv*vec2(0.08,0.022));
	float grain = texture(atlas,uv*0.14).b-0.5;
	float stains = patina.r*0.68+patina.g*0.32;
	float horizontal = 1.0 - smoothstep(0.009, 0.036 + blur.y * 0.3, min(cell.y, 1.0 - cell.y));
	float vertical = 1.0 - smoothstep(0.010, 0.026 + blur.x * 0.3, min(cell.x, 1.0 - cell.x));
	vec3 wall = wall_color.rgb * (0.84 + stains * 0.26 + grain * 0.21 * fine);
	wall *= 0.97 + 0.085 * hash(block + seed);
	if (style == 0) {
		wall *= 1.0 - detail * max(horizontal * 0.22, vertical * 0.14);
	}
	if (style == 1) {
		vec2 brick = uv / vec2(0.28, 0.091);
		brick.x += mod(floor(brick.y), 2.0) * 0.5;
		vec2 edge = min(fract(brick), 1.0 - fract(brick));
		float mortar = 1.0 - smoothstep(0.04, 0.12, min(edge.x, edge.y));
		vec3 clay = wall * vec3(1.17, 0.82, 0.65) * (0.91 + hash(floor(brick)) * fine * 0.25);
		wall = mix(clay, wall * 0.75, mortar * fine * 0.75);
	}
	if (style == 2) {
		vec2 tile = uv * 9.4;
		vec2 edge = min(fract(tile), 1.0 - fract(tile));
		float grout = 1.0 - smoothstep(0.035, 0.12, min(edge.x, edge.y));
		float stripe = step(0.58, hash(vec2(floor(grid.x * 0.48), seed)));
		wall = mix(wall, wall * vec3(0.79, 0.87, 0.91), stripe * 0.46);
		wall *= 1.0 - grout * fine * 0.26 - horizontal * detail * 0.12;
	}
	wall *= mix(0.59, 1.0, smoothstep(0.34, 2.25, uv.y));
	float left = style == 3 ? 0.093 : 0.19;
	float right = style == 3 ? 0.91 : 0.81;
	float floor_edge = style == 3 ? 0.19 : 0.36;
	float ceiling = style == 3 ? 0.83 : 0.82;
	float recess = band(left, right, cell.x, blur.x) * band(floor_edge, ceiling, cell.y, blur.y);
	float frame = band(left + 0.02, right - 0.02, cell.x, blur.x) * band(floor_edge + 0.021, ceiling - 0.018, cell.y, blur.y);
	float pane = band(left + 0.063, right - 0.063, cell.x, blur.x) * band(floor_edge + 0.060, ceiling - 0.066, cell.y, blur.y);
	float mullion = band(0.47, 0.505, cell.x, blur.x);
	if (style == 3) {
		mullion = max(mullion, max(band(0.30, 0.326, cell.x, blur.x), band(0.67, 0.698, cell.x, blur.x)));
		mullion = max(mullion, band(0.63, 0.655, cell.y, blur.y));
	}
	float window = pane * (1.0 - mullion);
	float curtains = hash(block + seed + 7.0);
	float interior = band(0.30, 0.63, cell.y, blur.y);
	float light = step(0.928,curtains);
	float drape = band(0.22,0.22+0.25*curtains,cell.x,blur.x);
	float reflection=clamp(0.42+0.52*(INV_VIEW_MATRIX*vec4(reflect(-VIEW,NORMAL),0.0)).y+0.095*patina.r,0.0,1.0);
	vec3 room = mix(vec3(0.055,0.084,0.10),vec3(0.28,0.40,0.50),reflection);
	vec3 glass = mix(room,vec3(0.47,0.42,0.34),drape*0.62);
	glass=mix(glass,vec3(0.92,0.655,0.33),light*interior*0.76);
	glass*=0.76+0.24*smoothstep(0.24,0.4,cell.x);
	wall*=1.0-0.14*patina.g*(1.0-smoothstep(0.0,0.3,floor_edge-cell.y))*step(cell.y,floor_edge);
	wall*=0.72+0.28*smoothstep(0.0,4.0,world_position.y);
	vec3 frame_color = mix(vec3(0.43, 0.40, 0.35), vec3(0.78, 0.75, 0.66), step(0.33, curtains));
	vec3 out_color = mix(wall, wall * 0.28, recess * detail);
	out_color = mix(out_color, frame_color, frame * detail);
	out_color = mix(out_color, glass, window * detail);
	float sill = band(left - 0.02, right + 0.02, cell.x, blur.x) * band(floor_edge - 0.045, floor_edge - 0.019, cell.y, blur.y);
	out_color = mix(out_color, wall * 1.27, sill * detail);
	if (style == 4) {
		float shutter = band(0.087, 0.915, cell.x, blur.x) * band(0.033, 0.76, cell.y, blur.y);
		float rib = 1.0 - smoothstep(0.08, 0.3, fract(uv.y * 16.0));
		vec3 metal = wall * vec3(0.63, 0.71, 0.72) * (0.93 - rib * fine * 0.21);
		out_color = mix(wall, metal, shutter * detail);
		window = 0.0;
	}
	ALBEDO = out_color;
	EMISSION = glass*window*detail*(0.1+light*0.27);
	ROUGHNESS = mix(0.91 - fine * grain * 0.04, 0.53, window * detail);
	SPECULAR = mix(0.08, 0.21, window * detail);
}
