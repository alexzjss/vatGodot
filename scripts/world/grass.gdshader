shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.x += sin(TIME * 1.7 + w.x * 0.35 + w.z * 0.22) * 0.12 * UV.y;
	VERTEX.z += cos(TIME * 1.3 + w.z * 0.41) * 0.07 * UV.y;
}
void fragment() {
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALBEDO = COLOR.rgb * (0.7 + 0.8 * UV.y);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = ALBEDO * vec3(0.19, 0.15, 0.30);
}
