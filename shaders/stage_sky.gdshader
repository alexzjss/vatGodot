shader_type sky;
// the sky of each place: gradient, moon or sun, stars, torn clouds, a horizon drawn in silhouette,
// and whatever is special there (aurora, comet, shooting stars, lightning)
uniform vec3 top : source_color = vec3(0.012, 0.010, 0.050);
uniform vec3 mid : source_color = vec3(0.10, 0.045, 0.19);
uniform vec3 low : source_color = vec3(0.42, 0.10, 0.20);
uniform vec3 moon_dir = vec3(0.12, 0.33, -0.94);
uniform vec3 moon_color : source_color = vec3(1.0, 0.84, 0.72);
uniform float moon_size = 1.0;
uniform float stars = 1.0;
uniform float clouds = 1.0;
uniform float wind = 1.0;
// 0 nothing 1 mountains 2 city 3 forest 4 ruins 5 sea of clouds below
uniform int horizon = 0;
uniform float aurora = 0.0;
uniform float comet = 0.0;
uniform float meteors = 0.0;
uniform float cavern = 0.0;
uniform float flash = 0.0;
uniform vec3 accent : source_color = vec3(0.4, 0.6, 1.0);

float h(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float h1(float x) { return fract(sin(x * 127.1) * 43758.5453); }
float vn(vec3 p) { vec3 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f);
	return mix(mix(mix(h(i), h(i+vec3(1,0,0)), f.x), mix(h(i+vec3(0,1,0)), h(i+vec3(1,1,0)), f.x), f.y),
		mix(mix(h(i+vec3(0,0,1)), h(i+vec3(1,0,1)), f.x), mix(h(i+vec3(0,1,1)), h(i+vec3(1,1,1)), f.x), f.y), f.z); }
float fbm(vec3 p) { float a = 0.5, s = 0.0; for (int i = 0; i < 5; i++) { s += a * vn(p); p = p * 2.07 + 11.3; a *= 0.5; } return s; }

// height of a silhouette along the horizon
float ridge(vec2 around, float layer) {
	if (horizon == 1) return 0.02 + pow(fbm(vec3(around * 3.0, layer)), 2.0) * (0.55 - layer * 0.04);
	if (horizon == 3) {
		float a = atan(around.x, around.y) * (38.0 + layer * 9.0);
		float grown = h1(floor(a) * 1.3 + layer * 7.0);
		float tooth = (1.0 - abs(fract(a + grown * 0.3) - 0.5) * 2.0) * grown * grown;
		return 0.025 + fbm(vec3(around * 7.0, layer)) * 0.14 + tooth * 0.045;
	}
	float a = atan(around.x, around.y) * (17.0 + layer * 7.0);
	float tall = h1(floor(a) * 1.7 + layer * 31.0);
	if (horizon == 2) return 0.035 + tall * tall * 0.17 + step(0.8, tall) * step(abs(fract(a) - 0.5), 0.12) * 0.05 - layer * 0.012;
	return 0.02 + tall * 0.10 * step(0.35, h1(floor(a) + 3.0)) + vn(vec3(around * 30.0, layer)) * 0.03;
}

void sky() {
	vec3 d = EYEDIR;
	float y = clamp(d.y, 0.0, 1.0);
	vec3 col = mix(low, mid, smoothstep(0.0, 0.22, y));
	col = mix(col, top, smoothstep(0.18, 0.7, y));
	vec3 s = d * 240.0; float star = step(0.9962, h(floor(s))) * smoothstep(0.45, 0.1, length(fract(s) - 0.5));
	col += star * smoothstep(0.08, 0.3, y) * 2.0 * stars * (0.65 + 0.35 * sin(TIME * 2.0 + h(floor(s) + 1.0) * 40.0));
	vec3 md = normalize(moon_dir);
	float m = dot(d, md);
	float edge_ = 1.0 - 0.0044 * moon_size;
	float disc = smoothstep(edge_, edge_ + 0.00025, m) * step(0.001, moon_size);
	float crater = fbm(d * 55.0);
	col = mix(col, moon_color * (0.75 + 0.9 * smoothstep(0.35, 0.65, crater)), disc);
	col += moon_color * (pow(max(m, 0.0), 260.0 / max(moon_size, 0.2)) * 0.55 + pow(max(m, 0.0), 24.0) * 0.16);
	// rays fanning out of the moon or sun
	vec3 side = normalize(cross(md, vec3(0.0, 1.0, 0.0))), up = cross(side, md);
	float ang = atan(dot(d, up), dot(d, side));
	col += moon_color * pow(max(m, 0.0), 14.0) * smoothstep(0.45, 0.8, vn(vec3(ang * 9.0, TIME * 0.12, 2.0))) * 0.10;
	if (aurora > 0.0) {
		float x = atan(d.x, -d.z);
		float wave = fbm(vec3(x * 2.2 + TIME * 0.02, TIME * 0.05, 1.0));
		float band = smoothstep(0.0, 0.05, y - 0.12 - wave * 0.22) * smoothstep(0.34, 0.0, y - 0.12 - wave * 0.22);
		float rays = 0.45 + 0.55 * vn(vec3(x * 28.0, TIME * 0.35, 4.0));
		col += mix(vec3(0.05, 0.85, 0.45), accent, smoothstep(0.2, 0.55, y)) * band * rays * aurora * 0.65;
	}
	if (comet > 0.0) {
		vec3 cd = normalize(vec3(-0.45, 0.38, -0.8));
		vec3 t = normalize(vec3(-0.6, 0.7, 0.1));
		vec3 r = d - cd;
		float along = dot(r, t), across = length(r - t * along);
		float tail = smoothstep(0.0, 0.01, along) * smoothstep(0.55, 0.0, along) * smoothstep(0.012 + along * 0.10, 0.0, across);
		col += accent * tail * (0.6 + 0.8 * vn(vec3(along * 40.0 - TIME * 3.0, across * 90.0, 0.0))) * comet * 1.6;
		col += vec3(1.0, 0.95, 0.85) * smoothstep(0.022, 0.004, length(r)) * comet * 3.0;
	}
	if (meteors > 0.0) {
		for (int i = 0; i < 3; i++) {
			float fi = float(i), slot = floor(TIME * 0.45 + fi * 0.37), t = fract(TIME * 0.45 + fi * 0.37);
			vec3 a = normalize(vec3(h1(slot + fi * 9.0) * 2.0 - 1.0, 0.25 + h1(slot * 3.0 + fi) * 0.5, -0.4 - h1(slot * 7.0 + fi)));
			vec3 dir = normalize(vec3(h1(slot * 5.0) - 0.5, -0.6, 0.0));
			vec3 r = d - (a + dir * t * 0.6);
			float along = dot(r, dir), across = length(r - dir * along);
			col += mix(accent, vec3(1.0), 0.5) * smoothstep(0.0035, 0.0, across) * smoothstep(-0.16, 0.0, along) * step(along, 0.0) * sin(t * 3.14159) * meteors * 1.8;
		}
	}
	// torn clouds, lit from behind by the moon
	vec3 cp = vec3(d.x, d.y * 3.2, d.z) * 2.6;
	float c = fbm(cp + fbm(cp * 1.7) * 1.4 + vec3(TIME * 0.008 * wind, 0.0, 0.0));
	float cloud = smoothstep(0.50, 0.66, c) * smoothstep(0.02, 0.12, y) * smoothstep(0.75, 0.3, y) * clouds;
	float edge = smoothstep(0.50, 0.55, c) - smoothstep(0.56, 0.64, c);
	vec3 cc = mix(top * 0.7 + mid * 0.2, mid * 0.6 + low * 0.25, smoothstep(0.3, 0.0, y));
	cc += moon_color * edge * pow(max(m, 0.0), 6.0) * 1.3 + low * edge * 0.25;
	col = mix(col, cc, cloud * 0.93);
	if (cavern > 0.0) {
		// no sky at all: rock overhead, with veins and dripping points of light
		float r = fbm(d * 7.0), r2 = fbm(d * 19.0 + 4.0);
		vec3 rock = mix(top, mid, smoothstep(0.35, 0.65, r)) * (0.6 + 0.9 * r2);
		rock += accent * (1.0 - smoothstep(0.0, 0.015, abs(r - 0.5))) * step(0.55, r2) * 0.22 * step(0.0, d.y);
		rock += accent * step(0.995, h(floor(d * 90.0))) * smoothstep(0.45, 0.1, length(fract(d * 90.0) - 0.5)) * 1.6;
		col = mix(col, mix(rock, low, smoothstep(0.18, 0.0, abs(d.y)) * 0.7), cavern);
	}
	if (horizon == 5) {
		if (d.y < 0.05) {
			vec2 p = d.xz / max(-d.y + 0.12, 0.05);
			float sea = fbm(vec3(p * 0.9 + TIME * 0.02 * wind, TIME * 0.01));
			vec3 cl = mix(mid * 0.5, low * 1.2 + moon_color * 0.08, smoothstep(0.42, 0.68, sea));
			col = mix(col, cl, smoothstep(0.05, -0.05, d.y));
		}
	} else if (horizon > 0 && d.y < 0.6) {
		vec2 around = normalize(d.xz + vec2(1e-5));
		for (int i = 2; i >= 0; i--) {
			float layer = float(i);
			float top_ = ridge(around, layer) * (1.0 - layer * 0.10) + layer * 0.022;
			if (d.y < top_) {
				vec3 sil = mix(top * 0.35, low * 0.75, 0.12 + layer * 0.27);
				sil += moon_color * smoothstep(0.006, 0.0, top_ - d.y) * (0.10 + pow(max(m, 0.0), 4.0) * 0.5);
				if (horizon == 2 && i < 2) {
					vec2 w = vec2(atan(around.x, around.y) * 190.0, d.y * 210.0);
					sil += vec3(1.0, 0.62, 0.25) * step(0.90, h(vec3(floor(w), layer))) * step(abs(fract(w.x) - 0.5), 0.25) * step(abs(fract(w.y) - 0.5), 0.3) * 0.8;
				}
				col = sil;
			}
		}
		// mist at the foot of it all
		col = mix(col, low * 0.8, smoothstep(0.07, -0.02, d.y) * 0.8);
	}
	col += (moon_color * 0.5 + vec3(0.45, 0.5, 0.7)) * flash * (0.25 + 0.75 * smoothstep(0.3, 0.7, fbm(d * 3.0))) * step(cavern, 0.5);
	COLOR = col;
}
