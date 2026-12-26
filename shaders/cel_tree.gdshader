shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

#include "res://shaders/scenery.gdshaderinc"

uniform sampler2D cards : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bark : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_cards = false;
uniform bool has_bark = false;
uniform bool leaf_cards = true;
uniform bool see_through = false;
uniform float wind_strength = 0.065;
varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (leaf_cards && UV.x >= 0.0) {
		float phase = p.x * 0.21 + p.z * 0.31 + p.y * 0.28;
		VERTEX.xz += vec2(sin(TIME * 1.4 + phase), cos(TIME * 1.1 + phase * 1.3))
			* wind_strength * smoothstep(0.0, 3.0, p.y);
	}
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 p = world_position;
	vec3 base = COLOR.rgb;
	bool is_card = leaf_cards && UV.x >= 0.0;
	if (is_card && has_cards) {
		vec4 card = texture(cards, UV);
		vec2 fp = fwidth(UV) * vec2(1024.0, 1536.0);
		float lod = max(0.0, log2(max(max(fp.x, fp.y), 0.001)));
		if (card.a * (1.0 + lod * 0.22) < 0.45) { discard; }
		base *= card.rgb;
	} else if (leaf_cards && has_bark && !is_card) {
		vec2 q = vec2((p.x + p.z) * 0.9, p.y * 0.38);
		vec3 mean = max(textureLod(bark, vec2(0.5), 12.0).rgb, vec3(0.01));
		base *= mix(vec3(1.0), texture(bark, q).rgb / mean, 0.55);
	}
	if (see_through) {
		vec3 r = p - CAMERA_POSITION_WORLD;
		vec3 forward = -INV_VIEW_MATRIX[2].xyz;
		float z = dot(r, forward);
		float fade = max((1.0 - smoothstep(5.5, 8.5, z)) *
			(1.0 - smoothstep(1.8, 3.2, length(r - forward * z))),
			1.0 - smoothstep(2.4, 3.6, length(r)));
		float dither = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
		if (dither < fade) { discard; }
	}
	vec3 n = normalize(world_normal);
	if (!FRONT_FACING) { n *= -1.0; }
	vec3 col = scenery_light(base, n, float(is_card), 1.0, 0.0);
	ALBEDO = scenery_grade(scenery_fog(col, p, CAMERA_POSITION_WORLD));
}
