shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color;
uniform vec4 core : source_color = vec4(0.95, 0.99, 1.0, 1.0);
uniform int profile = 0;
uniform float progress = 0.0;
uniform bool billboard = false;
uniform float seed = 0.0;

float hash_cell(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise_at(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash_cell(i), hash_cell(i + vec2(1, 0)), f.x),
		mix(hash_cell(i + vec2(0, 1)), hash_cell(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	if (billboard) {
		vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(INV_VIEW_MATRIX[0].xyz * size.x, 0.0),
			vec4(INV_VIEW_MATRIX[1].xyz * size.y, 0.0), vec4(INV_VIEW_MATRIX[2].xyz * size.z, 0.0), MODEL_MATRIX[3]);
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float age = clamp(progress, 0.0, 1.0);
	float n = 0.66 * noise_at(p * 4.0 + vec2(seed, TIME * 2.0))
		+ 0.34 * noise_at(p * 10.0 + vec2(seed, TIME * 3.5));
	float rim = 1.0 - smoothstep(0.56, 1.0, length(p));
	float density = smoothstep(0.09, 0.74, 1.0 - length(p) + (n - 0.58) * 1.6);
	vec3 color = tint.rgb;
	float alpha = density * rim;
	if (profile == 0 || profile == 7) {
		float d = profile == 7 ? length(p) : abs(p.x);
		float white = exp(-d * d * 75.0);
		color = mix(tint.rgb, core.rgb * 3.4, white);
		alpha = max(white, exp(-d * d * 5.0) * 0.51);
		if (profile == 7) { alpha *= rim; }
	} else if (profile == 1) {
		float flame = max(0.0, 1.0 - abs(p.x) * (1.4 + p.y * 0.7) - abs(p.y + 0.35) * 0.54);
		alpha *= smoothstep(0.12, 0.49, flame * (0.46 + n)) * 0.84;
		color = mix(tint.rgb * 0.64, core.rgb * 2.15, smoothstep(0.33, 0.69, n * flame));
	} else if (profile == 2 || profile == 3) {
		float streak = sin(p.y * 13.0 + p.x * 4.0 + n * 3.0 - TIME * 8.0);
		alpha *= 0.23 + smoothstep(0.1, 0.95, streak) * 0.50;
		color = mix(tint.rgb * 0.52, core.rgb * 1.45, clamp(streak * n, 0.0, 1.0));
	} else {
		float lit = clamp(0.33 + n * 0.75 + p.y * 0.25 - p.x * 0.14, 0.12, 1.0);
		color = mix(tint.rgb * 0.36, mix(tint.rgb, core.rgb, 0.48), lit);
		alpha *= profile == 6 ? 0.28 : 0.70;
	}
	ALBEDO = color;
	ALPHA = alpha * tint.a * pow(1.0 - age, 0.85);
}
