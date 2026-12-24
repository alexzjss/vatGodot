shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
// earth, road, rock and snow chosen pixel by pixel. UV: metres to the edge of the road, snow. UV2: sun through the hills, open sky
uniform vec3 ambient : source_color = vec3(0.34, 0.28, 0.55);
varying vec3 wp;
varying vec3 wn;

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { float a = 0.5, s = 0.0; for (int i = 0; i < 4; i++) { s += a * vn(p); p = p * 2.03 + 17.1; a *= 0.5; } return s; }

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(mat3(MODEL_MATRIX) * NORMAL); }

void fragment() {
	vec3 base = COLOR.rgb;
	vec2 q = wp.xz;
	float n = fbm(q * 0.09), m = vn(q * 1.3), k = vn(q * 0.45 + 7.0);
	float up = wn.y + (m - 0.5) * 0.07;
	float rock = 1.0 - smoothstep(0.71, 0.75, up);
	float snow = step(0.5, UV.y + (n - 0.5) * 0.55 + (m - 0.5) * 0.10 - rock * 0.45);
	float road = 1.0 - smoothstep(-0.35, 0.35, UV.x + (k - 0.5) * 2.6 + (m - 0.5) * 0.7);
	base *= 0.86 + 0.30 * smoothstep(0.42, 0.46, n) - 0.14 * step(0.58, k);
	base = mix(base, vec3(0.135, 0.100, 0.066) * (0.86 + 0.28 * k), road * (1.0 - rock));
	vec3 stone = vec3(0.150, 0.148, 0.185) * (0.72 + 0.5 * vn(vec2(dot(q, vec2(0.11, 0.09)), wp.y * 0.62 + n * 3.0))) * (1.0 + 0.30 * step(0.62, vn(vec2(dot(q, vec2(0.5, 0.4)), wp.y * 1.9))));
	base = mix(base, stone, rock);
	if (snow > 0.5) base = mix(vec3(0.28, 0.35, 0.55), vec3(0.18, 0.21, 0.33), road * 0.55);
	// brush strokes, so that wide ground is never one flat tone
	base *= 1.0 + (step(0.52, fbm(vec2(q.x * 0.9 + q.y * 0.4, (q.y - q.x * 0.3) * 1.7))) - 0.5) * 0.14 * (1.0 - road * 0.8);
	base *= mix(0.62, 1.0, UV2.y);
	ALBEDO = base;
	ROUGHNESS = snow > 0.5 ? 0.55 : 0.95;
	SPECULAR = 0.15;
	EMISSION = base * ambient * (snow > 0.5 ? 0.35 : 0.55);
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = smoothstep(0.04, 0.16, ndl);
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * (lit * (1.0 + 0.25 * smoothstep(0.62, 0.68, ndl))) * ATTENUATION;
}
