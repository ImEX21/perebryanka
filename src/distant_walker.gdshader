shader_type spatial;
render_mode cull_disabled;
uniform float simulation_time;
void vertex() {
	float swing = sin(simulation_time * 7.7 + INSTANCE_CUSTOM.x) * INSTANCE_CUSTOM.y;
	VERTEX.z += swing * UV.x;
	VERTEX.y += abs(swing) * UV.y;
}
void fragment(){
	ALBEDO=COLOR.rgb;
	ROUGHNESS=0.94;
	SPECULAR=0.12;
}