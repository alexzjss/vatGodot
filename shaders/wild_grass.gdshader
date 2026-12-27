shader_type spatial;
render_mode cull_disabled, diffuse_burley;

#include "res://shaders/scenery.gdshaderinc"

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float blade = smoothstep(0.0, 0.85, VERTEX.y);
	float gust = art_noise(origin.xz * 0.10 + vec2(TIME * 0.9, 0.0)) - 0.35;
	VERTEX.xz += vec2(0.55, 0.22) * gust * blade;
}

void fragment() {
	ALBEDO = vec3(0.15, 0.21, 0.075) * COLOR.rgb;
	ROUGHNESS = 1.0;
}
