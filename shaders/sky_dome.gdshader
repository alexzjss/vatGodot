shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;

#include "res://shaders/scenery.gdshaderinc"

uniform sampler2D clouds : filter_linear, repeat_enable;
uniform sampler2D stars : source_color, filter_linear, repeat_enable;
uniform sampler2D moon : filter_linear, repeat_disable;
uniform bool has_cloud_texture = false;
uniform bool has_star_texture = false;
uniform bool has_moon_texture = false;
uniform bool has_stars = false;
uniform bool has_moon = false;
uniform bool has_sun = true;
uniform bool baked_interior = false;
uniform bool meadow_night = false;
uniform vec3 zenith = vec3(0.10, 0.27, 0.66);
uniform vec3 horizon = vec3(0.86, 0.66, 0.52);
uniform vec3 moon_direction = vec3(-0.42, 0.46, -0.78);
uniform float moon_radius = 0.077;
uniform float sun_radius = 0.014;
uniform float elapsed = 0.0;
uniform float ridge_height = 0.12;
uniform float ridge_seed = 0.0;
varying vec3 direction;

float moon_face(vec3 n, vec3 e, float radius) {
	if (!has_moon_texture) { return 1.0; }
	vec3 x = normalize(cross(e, vec3(0.0, 1.0, 0.0) + vec3(0.0001, 0.0, 0.0))), y = cross(x, e);
	vec2 uv = vec2(dot(n, x), -dot(n, y)) / radius * 0.43 + 0.5;
	return 0.30 + textureLod(moon, uv, 0.0).r * 1.02;
}

vec4 cloud_at(vec3 n, float turn) {
	vec2 uv = vec2(atan(n.x, -n.z) / TAU * 2.0 + 0.5 + turn,
		0.86 * exp(-asin(clamp(n.y, 0.0, 1.0)) * 1.25));
	vec3 pic = textureLod(clouds, uv, 0.0).rgb;
	return vec4(smoothstep(0.28, 1.0, pic.r), pic.gb, smoothstep(0.02, 0.14, n.y));
}

vec3 sky_detail(vec3 color, vec3 n, float t) {
	float luma = dot(color, vec3(0.30, 0.55, 0.15)), cover = 0.0;
	if (has_cloud_texture) {
		vec4 c = cloud_at(n, t * 0.0011);
		cover = c.r * c.a * (1.0 - smoothstep(0.36, 0.62, luma));
		color = mix(color, mix(color * 0.60, color * 1.62 + luma * 0.34 + 0.008, c.g * c.g), cover * 0.92);
		color += cloud_at(n, 0.37 - t * 0.0006).b * c.a * (luma * 0.32 + 0.004) * (1.0 - cover);
	}
	if (has_stars && has_star_texture) {
		vec2 uv = vec2(atan(n.x, -n.z) / TAU + 0.5 + t * 0.00012,
			1.0 - min(asin(clamp(n.y, 0.0, 1.0)) / (PI * 0.5), 0.9));
		color += textureLod(stars, uv, 0.0).rgb * smoothstep(0.02, 0.22, n.y)
			* (1.0 - smoothstep(0.02, 0.11, luma)) * (1.0 - cover) * 0.85;
	}
	return color;
}

float crest(vec2 p, float seed) {
	float a = 1.0 - abs(art_noise(p * 5.0 + seed) * 2.0 - 1.0);
	float b = 1.0 - abs(art_noise(p * 13.0 + seed) * 2.0 - 1.0);
	float c = 1.0 - abs(art_noise(p * 37.0 + seed) * 2.0 - 1.0);
	return a * a * 0.62 + b * 0.26 + c * 0.12;
}

void vertex() {
	direction = MODEL_NORMAL_MATRIX * VERTEX;
}

float meadow_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float meadow_fbm(vec2 p) {
	float weight = 0.5;
	float noise_sum = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 q = floor(p), f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
		noise_sum += weight * mix(mix(meadow_hash(q), meadow_hash(q + vec2(1.0, 0.0)), f.x),
			mix(meadow_hash(q + vec2(0.0, 1.0)), meadow_hash(q + 1.0), f.x), f.y);
		p = p * 2.03 + 17.1;
		weight *= 0.5;
	}
	return noise_sum;
}

vec3 meadow_sky(vec3 n) {
	float y = max(n.y, 0.0);
	float r = distance(n, normalize(vec3(0.17, 0.135, -1.0)));
	vec3 col = mix(vec3(0.10, 0.17, 0.20), vec3(0.015, 0.026, 0.055), smoothstep(0.0, 0.5, y));
	col += vec3(0.22, 0.34, 0.40) * exp(-r * 4.2) + vec3(0.30, 0.42, 0.46) * exp(-r * 13.0);
	col = mix(col, vec3(0.90, 0.97, 0.95) * (0.86 + 0.14 * step(0.5, meadow_fbm(n.xy * 26.0))),
		1.0 - smoothstep(0.111, 0.115, r));
	vec2 q = vec2(atan(n.x, -n.z) * 1.6, y * 6.5);
	float m = meadow_fbm(q + vec2(elapsed * 0.012, 0.0)) * 0.65
		+ meadow_fbm(q * 2.7 - vec2(elapsed * 0.018, 0.0)) * 0.35;
	float c = smoothstep(0.50, 0.72, m) * smoothstep(0.02, 0.16, y) * (0.15 + 0.85 * smoothstep(0.12, 0.34, r));
	return mix(col, mix(vec3(0.035, 0.055, 0.085), vec3(0.34, 0.46, 0.52), exp(-r * 4.5)), c * 0.86);
}

void fragment() {
	vec3 n = normalize(direction);
	vec3 col = mix(horizon, zenith, smoothstep(0.0, 0.72, n.y));
	if (has_sun) {
		float r = acos(clamp(dot(n, normalize(sun_direction)), -1.0, 1.0));
		col += sun_color * exp(-max(r - sun_radius, 0.0) * 9.0) * 0.20;
		col = mix(col, sun_color * 2.6, 1.0 - smoothstep(sun_radius * 0.89, sun_radius, r));
	}
	if (has_moon) {
		vec3 e = normalize(moon_direction), tint = vec3(0.98, 1.04, 1.08);
		float r = acos(clamp(dot(n, e), -1.0, 1.0));
		col += tint * 0.24 * exp(-max(r - moon_radius, 0.0) * 8.0);
		col = mix(col, tint * moon_face(n, e, moon_radius), 1.0 - smoothstep(moon_radius * 0.95, moon_radius, r));
	}
	col = sky_detail(col, n, elapsed);
	if (ridge_height > 0.0) {
		vec2 azimuth = normalize(n.xz + vec2(0.00001));
		for (int i = 0; i < 3; i++) {
			float layer = float(i);
			float h = ridge_height * mix(1.4, 0.67, layer * 0.5)
				* (0.18 + 0.82 * crest(azimuth, ridge_seed + layer * 17.0)) - 0.018 * layer;
			float haze = 0.88 - layer * 0.20 + sin(elapsed * 0.065 + layer + azimuth.x * 3.0) * 0.025;
			vec3 ridge = mix(zenith * 0.42 + fog_color * 0.17, fog_color, haze);
			col = mix(col, ridge, 1.0 - smoothstep(h - 0.0015, h + 0.0015, n.y));
		}
	}
	ALBEDO = scenery_grade(baked_interior ? COLOR.rgb : (meadow_night ? meadow_sky(n) : col));
}
