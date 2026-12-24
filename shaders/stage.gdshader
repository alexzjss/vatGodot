shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
// the arenas of the web game: one colour and one surface kind per vertex, painted here.
// The floor is painted by the arena's ground style, walls get relief and ink, everything can react.
global uniform vec3 focus_point;
uniform vec3 ambient : source_color = vec3(0.3, 0.27, 0.55);
uniform vec3 accent : source_color = vec3(0.4, 0.6, 1.0);
// 0 slabs 1 snow 2 earth 3 planks 4 metal 5 flooded 6 burning rock 7 marble 8 ice 9 flesh 10 runes 11 sand 12 cobbles
uniform int ground = 0;
uniform float wetness = 0.3;
uniform float moss = 0.0;
uniform float sway = 0.0;
uniform int detail = 2;
uniform float radius = 13.0;
// darkens the floor where its own colour would swallow the red of a warning
uniform float tone = 1.0;
// the last heavy blow on the floor: x, z, seconds since, strength
uniform vec4 shock = vec4(0.0, 0.0, 9.0, 0.0);
varying vec3 wp;
varying vec3 wn;
varying float kind;

float h(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float h1(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec2 h2(vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453); }
float vn(vec3 p) { vec3 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f);
	return mix(mix(mix(h(i), h(i+vec3(1,0,0)), f.x), mix(h(i+vec3(0,1,0)), h(i+vec3(1,1,0)), f.x), f.y),
		mix(mix(h(i+vec3(0,0,1)), h(i+vec3(1,0,1)), f.x), mix(h(i+vec3(0,1,1)), h(i+vec3(1,1,1)), f.x), f.y), f.z); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f); return mix(mix(h1(i), h1(i+vec2(1,0)), f.x), mix(h1(i+vec2(0,1)), h1(i+vec2(1,1)), f.x), f.y); }
float fbm(vec3 p) { float a = 0.5, s = 0.0; for (int i = 0; i < 4; i++) { s += a * vn(p); p = p * 2.03 + 17.1; a *= 0.5; } return s; }
float f2(vec2 p) { float a = 0.5, s = 0.0; for (int i = 0; i < 4; i++) { s += a * n2(p); p = p * 2.03 + 17.1; a *= 0.5; } return s; }

// x: distance to the border of the cell, y: id of the cell
vec2 cells(vec2 p) {
	vec2 i = floor(p), f = fract(p); float d1 = 8.0, d2 = 8.0, id = 0.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y)), o = h2(i + g) * 0.8 + 0.1; float d = length(g + o - f);
		if (d < d1) { d2 = d1; d1 = d; id = h1(i + g + 3.1); } else if (d < d2) d2 = d;
	}
	return vec2((d2 - d1) * 0.5, id);
}

// offset rows of stones; x: distance to the joint, y: id
vec2 bricks(vec2 q) {
	q.x += step(1.0, mod(q.y, 2.0)) * 0.5 + h1(vec2(floor(q.y), 7.0)) * 0.3;
	vec2 f = fract(q), e = min(f, 1.0 - f);
	return vec2(min(e.x, e.y), h1(floor(q)));
}

// relief of the floor, used to bend its normal
float relief(vec2 q, int g) {
	if (g == 1) return f2(q * 0.9) * 0.9 + n2(q * 7.0) * 0.10;
	if (g == 2) return f2(q * 1.3) * 0.5 + smoothstep(0.0, 0.25, cells(q * 3.1).x) * 0.18;
	if (g == 3) { vec2 b = bricks(vec2(q.x * 0.34, q.y * 2.6)); return smoothstep(0.0, 0.07, b.x) * 0.3 + n2(vec2(q.x * 2.0, q.y * 30.0)) * 0.06; }
	if (g == 4) { vec2 f = fract(q * 0.6), e = min(f, 1.0 - f); return smoothstep(0.0, 0.03, min(e.x, e.y)) * 0.25 + smoothstep(0.05, 0.02, length(e - vec2(0.09))) * 0.2; }
	if (g == 5) return smoothstep(0.02, 0.10, cells(q * 0.9).x) * 0.35 + f2(q * 4.0) * 0.1;
	if (g == 6) return smoothstep(0.0, 0.22, cells(q * 0.7).x) * 0.8 + f2(q * 5.0) * 0.3;
	if (g == 8) return f2(q * 0.7) * 0.3;
	if (g == 9) return smoothstep(0.0, 0.3, cells(q * 0.8 + f2(q) * 0.8).x) * 0.7 + f2(q * 3.0) * 0.25;
	if (g == 11) return f2(q * 0.6) * 0.4 + sin((q.x + q.y * 0.35 + f2(q * 0.5) * 3.0) * 7.0) * 0.05 + n2(q * 25.0) * 0.04;
	if (g == 12) return smoothstep(0.0, 0.3, cells(q * 2.2).x) * 0.45 + f2(q * 9.0) * 0.08;
	if (g == 7) return 0.0;
	vec2 b = bricks(q * vec2(0.8, 1.05) + (f2(q * 2.0) - 0.5) * 0.18);
	return smoothstep(0.0, 0.08, b.x) * (0.5 + 0.2 * b.y) + f2(q * 6.0) * 0.16;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(mat3(MODEL_MATRIX) * NORMAL); kind = floor(UV.x + 0.5);
	// leaves, grass and tendrils breathe
	if (sway > 0.0 && abs(kind - 5.0) < 0.5 && wp.y > 0.8) {
		float k = sway * min(wp.y - 0.8, 4.0) * 0.25;
		VERTEX.x += sin(TIME * 1.4 + wp.x * 0.9 + wp.y * 0.7) * k;
		VERTEX.z += sin(TIME * 1.1 + wp.z * 0.8 + wp.y * 0.5) * k;
	}
}

void fragment() {
	vec3 col = COLOR.rgb;
	// scenery standing between the camera and the hero is thinned out so the fight stays visible
	vec3 ray = focus_point - CAMERA_POSITION_WORLD;
	float along = dot(wp - CAMERA_POSITION_WORLD, ray) / max(dot(ray, ray), 0.01);
	if (wp.y > 0.35 && along > 0.0 && along < 0.9) {
		float off = length(wp - CAMERA_POSITION_WORLD - ray * along);
		if (off < 2.6 && fract(dot(FRAGCOORD.xy, vec2(0.75487766, 0.56984029))) < 1.0 - smoothstep(1.4, 2.6, off)) discard;
	}
	bool emissive = abs(kind - 7.0) < 0.5;
	bool is_floor = !emissive && abs(wn.y) > 0.75 && wp.y < 0.22 && wp.y > -1.2;
	float big = fbm(wp * 0.55), fine = vn(wp * 9.0);
	col *= 0.66 + 0.66 * big + 0.16 * (fine - 0.5);
	// brushed strokes
	col *= 0.88 + 0.24 * step(0.5, fbm(vec3(wp.x * 1.6 + wp.z, (wp.y - wp.x * 0.3) * 7.0, wp.z * 1.6)));

	float rough = 0.85, metal = 0.0, spec = 0.4, ao = 1.0;
	vec3 glow = vec3(0.0);
	vec3 bend = vec3(0.0);
	float dist = length(wp - CAMERA_POSITION_WORLD);
	float near = 1.0 - smoothstep(22.0, 45.0, dist);
	float rr = length(wp.xz);
	// glowing patterns stay faint inside the ring, so the warnings on the floor keep reading
	float calm = mix(0.35, 1.0, smoothstep(radius - 2.5, radius + 1.0, rr));
	int g = ground;
	if (abs(kind - 21.0) < 0.5) g = 1;
	if (abs(kind - 9.0) < 0.5 && ground != 1) g = 2;

	if (is_floor) {
		vec2 q = wp.xz;
		float soft = f2(q * 0.35 + 3.0);
		if (g == 1) { // snow: drifts, blue hollows, glitter, paving under the trodden patches
			float bare = smoothstep(0.60, 0.66, soft + (f2(q * 2.1) - 0.5) * 0.3) * step(abs(wp.y), 0.1);
			vec2 b = bricks(q * vec2(1.1, 0.8));
			vec3 snow = mix(col, vec3(0.42, 0.50, 0.68), 0.45) * (0.75 + 0.5 * f2(q * 1.4));
			vec3 stone = col * 0.28 * (0.7 + 0.6 * b.y) * (0.35 + 0.65 * smoothstep(0.0, 0.05, b.x));
			col = mix(snow, stone, bare);
			vec2 gl = floor(q * 24.0); float s = h1(gl);
			glow += vec3(0.75, 0.85, 1.0) * step(0.975, s) * step(0.6, fract(s * 91.0 + dot(VIEW, vec3(37.0, 13.0, 29.0)))) * (1.0 - bare) * near * 0.9;
			rough = mix(0.65, 0.15, bare * 0.7);
		} else if (g == 2) { // earth: patches, pebbles, leaves and tufts
			float patch_ = f2(q * 0.7);
			col *= 0.7 + 0.35 * smoothstep(0.42, 0.50, patch_) + 0.2 * smoothstep(0.55, 0.60, f2(q * 2.4));
			vec2 pc = q * 4.0, pi_ = floor(pc), pf = fract(pc) - 0.5 - (h2(pi_) - 0.5) * 0.6;
			float on = step(0.72, h1(pi_ + 8.0)) * near, ps = 0.07 + 0.14 * h1(pi_ + 2.0);
			col = mix(col, col * (pf.y > 0.0 ? 1.9 : 0.65), step(length(pf), ps) * on);
			vec2 lc = q * 2.3, li = floor(lc), ld = fract(lc) - 0.5 - (h2(li + 4.0) - 0.5) * 0.5;
			float a = h1(li) * 6.28;
			ld = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * ld;
			col = mix(col, mix(col * 2.2, accent * 0.10, 0.5), step(length(ld * vec2(1.0, 2.6)), 0.17) * step(0.6, h1(li + 9.0)) * near);
			float blade = step(0.8, n2(vec2(q.x * 24.0, q.y * 5.0)));
			col = mix(col, vec3(0.04, 0.13, 0.05), blade * smoothstep(0.50, 0.62, f2(q * 0.9 + 11.0)) * step(0.01, moss) * near);
			rough = 0.92;
		} else if (g == 3) { // planks: long boards, grain, nails
			vec2 b = bricks(vec2(q.x * 0.34, q.y * 2.6));
			float grain = n2(vec2(q.x * 1.6 + b.y * 30.0, q.y * 34.0 + n2(q * 1.3) * 7.0));
			col *= (0.65 + 0.7 * b.y) * (0.7 + 0.6 * grain);
			col = mix(col * 0.12, col, smoothstep(0.008, 0.035, b.x));
			vec2 nf = fract(vec2(q.x * 0.34, q.y * 2.6));
			col *= 1.0 - 0.7 * smoothstep(0.035, 0.02, length((nf - vec2(0.04, 0.5)) * vec2(1.0, 0.13)));
			rough = 0.42 + 0.3 * grain;
		} else if (g == 4) { // plates: seams, rivets, scratches, rust
			vec2 f = fract(q * 0.6), e = min(f, 1.0 - f);
			float rivet = smoothstep(0.035, 0.02, length(e - vec2(0.09)));
			float rust = smoothstep(0.55, 0.68, f2(q * 0.9 + 21.0));
			col *= 0.75 + 0.35 * h1(floor(q * 0.6)) + 0.35 * step(0.84, n2(vec2((q.x + q.y) * 2.0, (q.x - q.y) * 40.0)));
			col = mix(col, vec3(0.16, 0.065, 0.025) * (0.6 + n2(q * 9.0)), rust * 0.75);
			col *= 0.25 + 0.75 * smoothstep(0.006, 0.02, min(e.x, e.y));
			col += rivet * 0.10;
			metal = 0.7 * (1.0 - rust); rough = mix(0.32, 0.8, rust);
		} else if (g == 6) { // burning rock: black plates, hot veins between them
			vec2 c = cells(q * 0.7 + (vec2(n2(q * 1.4), n2(q * 1.4 + 7.0)) - 0.5) * 0.5);
			col *= 0.45 + 0.5 * c.y + 0.3 * f2(q * 6.0);
			float live = smoothstep(0.48, 0.66, f2(q * 0.3 + 40.0));
			float vein = smoothstep(0.035, 0.0, c.x) * live;
			float pulse = 0.65 + 0.35 * sin(TIME * 1.7 + c.y * 20.0 + q.x * 0.6);
			glow += accent * vein * pulse * 2.8 * calm;
			glow += accent * smoothstep(0.16, 0.0, c.x) * live * 0.10 * calm;
			col *= 1.0 - vein * 0.8;
			rough = 0.7;
		} else if (g == 7) { // polished marble checker with veins
			vec2 t = q * 0.55; float chk = mod(floor(t.x) + floor(t.y), 2.0);
			float vein = 1.0 - smoothstep(0.0, 0.035, abs(f2(q * 0.9 + f2(q * 2.0) * 2.0) - 0.5));
			col *= mix(0.5, 1.4, chk) * (0.8 + 0.4 * f2(q * 1.7));
			col = mix(col, col * 2.0 + 0.025, vein * 0.55);
			vec2 f = fract(t), e = min(f, 1.0 - f);
			col = mix(accent * 0.20, col, smoothstep(0.004, 0.018, min(e.x, e.y)));
			rough = 0.1; metal = 0.25; spec = 0.6;
		} else if (g == 8) { // ice: deep cracks seen through a glossy skin
			vec3 v_ = normalize(CAMERA_POSITION_WORLD - wp);
			vec2 deep = q - v_.xz / max(v_.y, 0.25) * 0.35;
			float c1 = cells(q * 0.45 + f2(q) * 0.6).x, c2 = cells(deep * 1.1 + 9.0).x;
			col = mix(col, vec3(0.03, 0.12, 0.24), 0.65) * (0.6 + 0.8 * f2(deep * 0.8));
			col += vec3(0.30, 0.55, 0.75) * smoothstep(0.02, 0.0, c1) * 0.6 + vec3(0.08, 0.20, 0.34) * smoothstep(0.03, 0.0, c2);
			col = mix(col, vec3(0.45, 0.55, 0.72), smoothstep(0.55, 0.70, f2(q * 0.6 + 30.0)) * 0.6);
			rough = 0.06; metal = 0.2; spec = 0.7;
		} else if (g == 9) { // flesh: swollen folds and veins that pulse
			vec2 w = q * 0.8 + vec2(f2(q), f2(q + 5.0)) * 0.8;
			float c = cells(w).x;
			float beat = pow(0.5 + 0.5 * sin(TIME * 2.6 - rr * 0.6), 4.0);
			col *= 0.6 + 0.8 * smoothstep(0.0, 0.35, c);
			float vein = 1.0 - smoothstep(0.0, 0.03, abs(f2(q * 1.3 + 8.0) - 0.5));
			col = mix(col, vec3(0.16, 0.01, 0.10), vein * 0.8);
			glow += accent * (vein * 0.35 + smoothstep(0.04, 0.0, c) * 0.25) * beat * calm;
			rough = 0.25; spec = 0.7;
		} else if (g == 11) { // trampled sand
			float dune = sin((q.x + q.y * 0.35 + f2(q * 0.5) * 3.0) * 7.0);
			col *= 0.82 + 0.3 * f2(q * 1.1) + 0.08 * dune + 0.4 * (n2(q * 38.0) - 0.5) * near;
			col *= 1.0 - 0.35 * smoothstep(0.58, 0.70, f2(q * 0.55 + 14.0));
			// drag marks and old cuts
			col *= 1.0 - 0.45 * smoothstep(0.012, 0.0, abs(f2(q * 0.8 + 50.0) - 0.5)) * step(0.5, f2(q * 0.3));
			rough = 0.95;
		} else if (g == 12) { // cobbles
			vec2 c = cells(q * 2.2);
			col *= (0.55 + 0.9 * c.y) * (0.8 + 0.4 * f2(q * 7.0));
			col = mix(col * 0.18, col, smoothstep(0.01, 0.09, c.x));
			rough = 0.55;
		} else if (g == 5) { // flooded flagstones
			vec2 c = cells(q * 0.9);
			col *= (0.7 + 0.5 * c.y) * (0.45 + 0.55 * smoothstep(0.01, 0.07, c.x));
			rough = 0.55;
		} else { // carved slabs (0) and slabs with a great seal (10)
			vec2 b = bricks(q * vec2(0.8, 1.05) + (vec2(n2(q * 2.3), n2(q * 2.3 + 9.0)) - 0.5) * 0.14);
			col *= 0.68 + 0.64 * b.y;
			col += vec3(0.05, 0.045, 0.06) * smoothstep(0.09, 0.045, b.x);
			float crack = (1.0 - smoothstep(0.0, 0.012, abs(f2(q * 1.3 + 31.0) - 0.5))) * step(0.52, f2(q * 0.5 + 5.0));
			col *= 1.0 - 0.7 * crack;
			col = mix(col * 0.2, col, smoothstep(0.012, 0.05, b.x));
			col = mix(col, vec3(0.04, 0.10, 0.05) * (0.6 + n2(q * 13.0)), smoothstep(1.0 - moss, 1.12 - moss, f2(q * 0.9 + 2.0) + smoothstep(0.08, 0.0, b.x) * 0.2) * step(0.001, moss));
			rough = 0.75;
			if (g == 10) {
				float a = atan(q.x, q.y), r = rr;
				float ring = smoothstep(0.06, 0.02, abs(r - 3.4)) + smoothstep(0.04, 0.01, abs(r - 3.8)) + smoothstep(0.07, 0.02, abs(r - 7.6)) + smoothstep(0.04, 0.01, abs(r - 8.3));
				float t = a * 24.0 / 6.28318 + TIME * 0.12;
				vec2 cell = vec2(fract(t) - 0.5, (r - 7.95) / 0.55);
				float id = floor(mod(t, 24.0));
				float rune = step(abs(cell.x), 0.3) * step(abs(cell.y), 0.45) * step(0.55, n2(cell * vec2(7.0, 4.0) + id * 17.0));
				float spokes = smoothstep(0.03, 0.01, abs(fract(a * 6.0 / 6.28318 - TIME * 0.02 + 0.5) - 0.5) * r) * step(3.8, r) * step(r, 7.6);
				float seal = clamp(ring + rune + spokes * 0.6, 0.0, 1.0);
				glow += accent * seal * (0.34 + 0.12 * sin(TIME * 1.3 - r));
				col *= 1.0 - 0.5 * seal;
			}
		}
		// standing water: mirrors, with rings where drops fall
		float wet = g == 1 || g == 8 ? 0.0 : smoothstep(0.62 - wetness * 0.2, 0.70 - wetness * 0.2, f2(q * 0.28 + 4.0)) * step(0.01, wetness);
		if (g == 5) wet = smoothstep(0.34, 0.46, f2(q * 0.3 + 4.0));
		if (wet > 0.0) {
			col *= 1.0 - 0.6 * wet;
			rough = mix(rough, 0.03, wet);
			metal = max(metal, 0.45 * wet);
			vec2 cell = floor(q * 1.3); vec2 off = h2(cell) * 0.6 + 0.2;
			float t = fract(TIME * 0.7 + h1(cell + 5.0));
			float d = length(fract(q * 1.3) - off);
			float ripple = smoothstep(0.035, 0.0, abs(d - t * 0.42)) * (1.0 - t) * step(0.4, h1(cell + 2.0));
			glow += accent * ripple * wet * 0.22 * near;
			vec2 wave = vec2(n2(q * 2.0 + TIME * 0.6) - 0.5, n2(q * 2.0 - TIME * 0.5 + 9.0) - 0.5);
			bend += vec3(wave.x, 0.0, wave.y) * wet * (g == 5 ? 0.35 : 0.12);
		}
		if (detail > 0 && near > 0.0) {
			float e = 0.02, h0 = relief(q, g);
			vec2 slope = vec2(relief(q + vec2(e, 0.0), g) - h0, relief(q + vec2(0.0, e), g) - h0) / e;
			bend -= vec3(slope.x, 0.0, slope.y) * 0.16 * near * (1.0 - wet);
		}
		col *= tone;
		// pale floors are held back: the red of a warning is added light and would be lost on them
		float lum = dot(col, vec3(0.3, 0.55, 0.15));
		if (lum > 0.12) col *= (0.12 + (lum - 0.12) * 0.3) / lum;
		// the floor lights up where a heavy blow just landed
		if (shock.w > 0.0 && shock.z < 0.7) {
			float d = length(q - shock.xy);
			float wave = smoothstep(0.55, 0.0, abs(d - shock.z * 11.0)) * (1.0 - shock.z / 0.7) * min(shock.w, 1.2);
			col += col * wave * 1.6;
			glow += vec3(0.55, 0.5, 0.45) * wave * 0.14;
		}
	} else if (!emissive) {
		bool masonry = kind < 1.5 || abs(kind - 8.0) < 0.5;
		vec3 an = abs(wn);
		vec2 uv = an.y > 0.6 ? wp.xz : (an.x > an.z ? wp.zy : wp.xy);
		if (masonry) {
			vec2 q = uv * (an.y > 0.6 ? vec2(0.8) : vec2(0.9, 1.9));
			q += (vec2(vn(wp * 2.3), vn(wp * 2.3 + 9.0)) - 0.5) * 0.14;
			vec2 b = bricks(q);
			col *= 0.8 + 0.42 * b.y;
			// worn edges catch the light above and fall into shadow below
			vec2 f = fract(q);
			col *= 1.0 + 0.35 * smoothstep(0.14, 0.05, 1.0 - f.y) - 0.28 * smoothstep(0.16, 0.05, f.y);
			float crack = (1.0 - smoothstep(0.0, 0.012, abs(f2(uv * 1.9 + 31.0) - 0.5))) * step(0.55, f2(uv * 0.6 + 5.0));
			col *= 1.0 - 0.65 * crack;
			float joint = 1.0 - smoothstep(0.015, 0.06, b.x);
			col = mix(col, col * 0.15, joint);
			ao = 1.0 - 0.6 * joint;
			if (detail > 1 && near > 0.0 && an.y < 0.6) {
				float e = 0.03;
				float h0 = smoothstep(0.0, 0.10, b.x) + n2(q * 5.0) * 0.3;
				float hx = smoothstep(0.0, 0.10, bricks(q + vec2(e, 0.0)).x) + n2((q + vec2(e, 0.0)) * 5.0) * 0.3;
				float hy = smoothstep(0.0, 0.10, bricks(q + vec2(0.0, e)).x) + n2((q + vec2(0.0, e)) * 5.0) * 0.3;
				vec3 tx = an.x > an.z ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
				bend -= (tx * (hx - h0) + vec3(0.0, 1.0, 0.0) * (hy - h0)) / e * 0.09 * near;
			}
			// damp and moss creeping up from the ground, streaks running down
			col = mix(col, vec3(0.04, 0.10, 0.05) * (0.6 + vn(wp * 13.0)), smoothstep(1.0 - moss, 1.1 - moss, fbm(wp * 0.9 + 2.0) + smoothstep(2.0, 0.0, wp.y) * 0.18) * step(0.001, moss));
			col *= 1.0 - 0.3 * smoothstep(0.55, 0.75, f2(vec2(uv.x * 3.0, uv.y * 0.25))) * smoothstep(0.2, 2.0, wp.y);
		} else if (abs(kind - 4.0) < 0.5) {
			col *= 0.8 + 0.4 * step(0.5, n2(vec2(uv.x * 2.0 + uv.y * 30.0, uv.y * 2.0)));
			metal = 0.55; rough = 0.35;
		} else {
			// painted things: grain and a few hatching strokes on their sides
			col *= 0.88 + 0.24 * n2(vec2(uv.x * 14.0, uv.y * 2.2));
			float hatch = step(0.72, fract((uv.x + uv.y) * 7.0)) * step(0.62, f2(uv * 1.3)) * step(wn.y, 0.2) * near;
			col *= 1.0 - 0.3 * hatch;
		}
		// snow lies on whatever faces the sky
		if (ground == 1 && wn.y > 0.7) col = mix(col, vec3(0.45, 0.54, 0.72), smoothstep(0.42, 0.55, fbm(wp * 1.3)) * 0.85);
		// grime gathers at the foot of everything
		if (wp.y > -0.5) col *= 1.0 - 0.3 * smoothstep(1.4, 0.0, wp.y);
	}
	// ink in the creases
	float crease = clamp(length(fwidth(wn)) * 1.6 - 0.25, 0.0, 1.0) * (1.0 - smoothstep(20.0, 40.0, dist));
	col *= 1.0 - 0.6 * crease;

	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(bend, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
	AO = ao;
	// a hard cut of coloured light on whatever turns away, as in a drawing
	float rim = smoothstep(0.72, 0.78, 1.0 - abs(dot(NORMAL, VIEW))) * step(0.4, wp.y) * step(wn.y, 0.7);
	EMISSION = col * ambient * 0.35 + glow + accent * rim * 0.05 * (0.3 + col);
	if (emissive) EMISSION = COLOR.rgb * (2.2 + 0.35 * sin(TIME * 5.0 + wp.x * 3.0 + wp.z * 2.0) * step(COLOR.b, COLOR.r));
}
