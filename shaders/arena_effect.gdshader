shader_type spatial;
render_mode unshaded, cull_disabled, depth_prepass_alpha, shadows_disabled, fog_disabled;

#include "res://shaders/scenery.gdshaderinc"

uniform sampler2D effect_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_effect_texture = false;
uniform bool emissive = false;
uniform bool point_seeds = false;
uniform float opacity = 1.0;
varying vec3 world_position;
varying float point_glow;

void vertex() {
	POINT_SIZE = 2.0;
	point_glow = 1.0;
	if (point_seeds) {
		vec3 seed = VERTEX;
		float phase = TIME * (0.03 + seed.x * 0.05);
		float extent = arena_radius * 1.6;
		VERTEX = vec3((fract(seed.x + phase * 0.6) * 2.0 - 1.0) * extent,
			fract(seed.y + phase) * 13.0, (fract(seed.z - phase * 0.3) * 2.0 - 1.0) * extent);
		VERTEX.x += sin(TIME * 1.3 + seed.z * 40.0) * 0.3;
		point_glow = step(seed.z, 0.45) * (0.4 + 0.6 * sin(TIME * (3.0 + seed.x * 6.0) + seed.z * 30.0))
			* (1.0 - smoothstep(9.0, 13.0, VERTEX.y));
		POINT_SIZE = clamp(0.06 * VIEWPORT_SIZE.y / max(1.0, length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz)),
			1.0, 5.0);
	}
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 color = COLOR;
	if (has_effect_texture) {
		color *= texture(effect_texture, UV);
	}
	if (point_seeds) {
		vec2 p = abs(POINT_COORD - 0.5);
		if (p.x + p.y > 0.5 || point_glow < 0.02) { discard; }
		color = vec4(vec3(4.0, 1.6, 0.4) * point_glow, point_glow * 0.6);
	}
	vec3 base = scenery_fog(color.rgb, world_position, CAMERA_POSITION_WORLD);
	ALBEDO = emissive ? base * 1.5 : scenery_grade(base);
	ALPHA = color.a * opacity;
}
