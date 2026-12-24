shader_type spatial;
// hand-painted flagstones and masonry, generated on the fly: cells, mortar, chips, moss, puddles
uniform vec3 stone_a : source_color = vec3(0.22, 0.20, 0.26);
uniform vec3 stone_b : source_color = vec3(0.34, 0.29, 0.30);
uniform vec3 mortar : source_color = vec3(0.035, 0.03, 0.05);
uniform vec3 moss : source_color = vec3(0.07, 0.13, 0.09);
uniform float scale = 1.1;
uniform float wet = 0.0;
uniform float moss_amount = 0.35;
uniform bool bricks = false;

varying vec3 wp;
varying vec3 wn;

vec2 h2(vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f); return mix(mix(h2(i).x, h2(i+vec2(1,0)).x, f.x), mix(h2(i+vec2(0,1)).x, h2(i+vec2(1,1)).x, f.x), f.y); }
float fbm(vec2 p) { float a = 0.5, s = 0.0; for (int i = 0; i < 5; i++) { s += a * vn(p); p = p * 2.03 + 17.1; a *= 0.5; } return s; }

// x: distance to the joint, y: id of the stone
vec2 cells(vec2 p) {
	if (bricks) {
		vec2 q = p * vec2(1.0, 2.1); q.x += step(1.0, mod(q.y, 2.0)) * 0.5;
		vec2 f = fract(q), e = min(f, 1.0 - f) * vec2(1.0, 0.48);
		return vec2(min(e.x, e.y), h2(floor(q)).x);
	}
	vec2 i = floor(p), f = fract(p); float d1 = 8.0, d2 = 8.0, id = 0.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y)), o = h2(i + g) * 0.8 + 0.1; float d = length(g + o - f);
		if (d < d1) { d2 = d1; d1 = d; id = h2(i + g + 3.1).x; } else if (d < d2) d2 = d;
	}
	return vec2((d2 - d1) * 0.5, id);
}

float height(vec2 p) {
	vec2 q = p + (vec2(fbm(p * 3.0), fbm(p * 3.0 + 9.0)) - 0.5) * 0.22;
	vec2 c = cells(q);
	return smoothstep(0.015, 0.11, c.x) * (0.7 + 0.3 * c.y) + fbm(p * 7.0) * 0.28;
}

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(mat3(MODEL_MATRIX) * NORMAL); }

void fragment() {
	vec3 an = abs(wn);
	vec2 p; vec3 tx, ty;
	if (an.y > 0.6) { p = wp.xz; tx = vec3(1,0,0); ty = vec3(0,0,1); }
	else if (an.x > an.z) { p = wp.zy; tx = vec3(0,0,1); ty = vec3(0,1,0); }
	else { p = wp.xy; tx = vec3(1,0,0); ty = vec3(0,1,0); }
	p *= scale;
	vec2 q = p + (vec2(fbm(p * 3.0), fbm(p * 3.0 + 9.0)) - 0.5) * 0.22;
	vec2 c = cells(q);
	float joint = 1.0 - smoothstep(0.012, 0.045, c.x);
	// painterly strokes across every stone
	float stroke = fbm(vec2(p.x * 2.0 + p.y * 1.3, (p.y - p.x * 0.4) * 11.0));
	vec3 col = mix(stone_a, stone_b, smoothstep(0.2, 0.8, c.y)) * (0.65 + 0.75 * fbm(p * 1.7)) * (0.82 + 0.36 * step(0.5, stroke));
	col += vec3(0.10, 0.09, 0.11) * smoothstep(0.09, 0.045, c.x) * (1.0 - joint);
	float crack = 1.0 - smoothstep(0.0, 0.012, abs(fbm(p * 1.6 + 31.0) - 0.5));
	col *= 1.0 - crack * 0.7 * step(0.55, fbm(p * 0.6 + 5.0));
	col = mix(col, mortar, joint);
	float m = smoothstep(1.0 - moss_amount, 1.0 - moss_amount + 0.12, fbm(p * 0.9 + 2.0) + joint * 0.25);
	col = mix(col, moss * (0.6 + fbm(p * 14.0)), m);
	float puddle = wet * smoothstep(0.52, 0.60, fbm(wp.xz * 0.28 + 4.0)) * step(0.6, an.y);
	float e = 0.015;
	float h = height(p), hx = height(p + vec2(e, 0.0)), hy = height(p + vec2(0.0, e));
	vec3 n = normalize(wn - (tx * (hx - h) + ty * (hy - h)) / e * 0.11 * (1.0 - puddle));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = mix(col, col * 0.35, puddle);
	ROUGHNESS = mix(mix(0.85, 0.6, m < 0.5 ? wet : 0.0), 0.03, puddle);
	METALLIC = puddle * 0.45;
	SPECULAR = 0.5;
	AO = mix(1.0, 0.35, joint);
}
