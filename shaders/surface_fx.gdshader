shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

#include "res://shaders/scenery.gdshaderinc"

uniform int surface_type : hint_range(0, 2) = 0;
uniform sampler2D rock : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D clouds : filter_linear, repeat_enable;
uniform bool has_rock_texture = false;
uniform bool has_cloud_texture = false;
uniform float swell = 0.0;
varying vec3 world_position;

float grain_at(vec2 p) {
	if (!has_rock_texture) { return 1.0; }
	vec3 m = max(textureLod(rock, vec2(0.5), 12.0).rgb, vec3(0.01));
	float a = dot(texture(rock, p * 0.07).rgb / m, vec3(0.33));
	float b = dot(texture(rock, p * 0.017 + 0.37).rgb / m, vec3(0.33));
	return mix(1.0, a * b, 0.34);
}

float billow_at(vec2 p) {
	if (!has_cloud_texture) { return 1.0; }
	vec2 q = vec2(p.x * 0.0021, 0.7 - abs(fract(p.y * 0.0016) * 2.0 - 1.0) * 0.6);
	vec3 c = texture(clouds, q).rgb;
	return 0.86 + 0.30 * c.r * c.g;
}

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_position = p;
	if (surface_type != 2) {
		float wave = sin(p.x * 0.22 + TIME) + cos(p.z * 0.27 - TIME * 0.8);
		float amplitude = surface_type == 0 ? 0.16 + swell * 0.5 : 0.035;
		if (surface_type == 0) {
			wave += swell * smoothstep(arena_radius, arena_radius + 8.0, length(p.xz));
		}
		world_position.y += wave * amplitude;
		VERTEX.y += wave * amplitude;
	}
}

void fragment() {
	vec3 p = world_position;
	vec2 drift = vec2(TIME * 0.05, -TIME * 0.014);
	float a = art_noise(p.xz * 0.10 + drift);
	float b = art_noise(p.xz * vec2(0.21, 0.35) - drift * 1.4 + a * 1.6);
	vec3 base = COLOR.rgb, col;
	if (surface_type == 1) {
		float cracks = 1.0 - smoothstep(0.012, 0.065, abs(b - 0.51));
		col = mix(base * 0.18 + vec3(0.10, 0.008, 0.014), vec3(0.40, 0.028, 0.030),
			smoothstep(0.40, 0.42, b));
		col += cracks * vec3(0.95, 0.20, 0.018) + smoothstep(0.56, 0.575, b) * vec3(0.4, 0.045, 0.02);
		col *= grain_at(p.xz);
	} else if (surface_type == 2) {
		float n = art_noise(p.xz * 0.011 + drift * 0.24);
		float m = art_noise(p.xz * 0.031 - drift * 0.4 + n * 2.0);
		float k = n * 0.6 + m * 0.4;
		col = mix(base * 0.48, fog_color, 0.64) * (k > 0.55 ? 1.36 : (k > 0.46 ? 1.16 : 0.98));
		col *= billow_at(p.xz + drift * 20.0);
	} else {
		vec3 v = normalize(CAMERA_POSITION_WORLD - p);
		vec3 n = normalize(vec3(-0.05 * cos(p.x * 0.22 + TIME), 1.0, 0.05 * sin(p.z * 0.27 - TIME * 0.8)));
		float fresnel = pow(1.0 - max(dot(n, v), 0.0), 3.0);
		float shine = pow(max(dot(n, normalize(v + normalize(sun_direction))), 0.0), 72.0);
		col = mix(base * (0.42 + 0.38 * a), fog_color, fresnel * 0.64);
		col += sun_color * (shine * 0.38 + smoothstep(0.66, 0.71, b) * 0.08);
		col *= grain_at(p.xz);
	}
	ALBEDO = scenery_grade(scenery_fog(col, p, CAMERA_POSITION_WORLD));
}
