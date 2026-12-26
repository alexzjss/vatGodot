uniform vec3 sun_direction = vec3(-0.621, 0.661, 0.421);
uniform vec3 sun_color = vec3(1.10, 0.98, 0.80);
uniform vec3 shade_color = vec3(0.36, 0.37, 0.56);
uniform vec3 deep_color = vec3(0.20, 0.20, 0.36);
uniform vec3 fog_color = vec3(0.50, 0.50, 0.62);
uniform vec3 fog_range = vec3(18.0, 95.0, 0.85);
uniform float arena_radius = 15.0;
uniform float mood_saturation = 0.88;
uniform float mood_exposure = 0.91;
uniform vec3 mood_tint = vec3(0.98, 0.99, 1.02);
uniform float special_darken : hint_range(0.0, 1.0) = 0.0;

float art_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float art_noise(vec2 p) {
	vec2 f = fract(p);
	vec2 i = floor(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(art_hash(i), art_hash(i + vec2(1.0, 0.0)), f.x),
		mix(art_hash(i + vec2(0.0, 1.0)), art_hash(i + 1.0), f.x), f.y);
}

vec3 scenery_grade(vec3 color) {
	float raw = max(color.r, max(color.g, color.b));
	float chroma = (raw - min(color.r, min(color.g, color.b))) / (raw + 0.001);
	float hot = max(smoothstep(0.9, 1.4, raw) * smoothstep(0.2, 0.55, chroma), smoothstep(3.0, 5.0, raw));
	float luma = dot(color, vec3(0.30, 0.59, 0.11));
	vec3 graded = mix(vec3(luma), color, mood_saturation) * mood_exposure * mood_tint;
	graded -= max(graded - vec3(0.66), vec3(0.0)) * 0.45 * step(mood_exposure, 0.8);
	vec3 dim = mix(vec3(0.30, 0.36, 0.54), vec3(1.0), smoothstep(1.3, 2.4, raw));
	return mix(graded, color, hot) * mix(vec3(1.0), dim, special_darken);
}

vec3 scenery_fog(vec3 color, vec3 p, vec3 eye) {
	float dist = distance(p, eye);
	float haze = max(smoothstep(fog_range.x, fog_range.y, dist),
		smoothstep(8.0, 40.0, dist) * 0.45 * exp(-max(p.y, 0.0) * 0.22));
	vec3 air = fog_color * (1.0 + 0.25 * exp(-max(p.y, 0.0) * 0.1));
	return mix(color, air, haze * fog_range.z * 0.5);
}

vec3 scenery_light(vec3 base, vec3 normal, float card, float ink, float joint) {
	float t = dot(normal, normalize(sun_direction));
	t = mix(t, t * 0.55 + 0.45, card);
	float w = fwidth(t) * 0.8 + mix(0.07, 0.008, ink);
	float lit = smoothstep(0.14 - w, 0.14 + w, t);
	float far_side = smoothstep(-0.45 - w, -0.45 + w, t);
	vec3 low = base * (mix(deep_color, shade_color, max(far_side, lit)) * mix(1.3, 1.05, ink)
		+ fog_color * 0.14 * max(normal.y, 0.0));
	vec3 high = base * sun_color * mix(1.08, 1.18, ink);
	vec3 color = mix(low, high, lit);
	color += high * 0.22 * smoothstep(0.80 - w, 0.80 + w, t) * lit * (1.0 - card) * step(normal.y, 0.8);
	return mix(color, base * deep_color * mix(0.75, 0.30, ink), clamp(joint, 0.0, 1.0));
}
