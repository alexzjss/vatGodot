shader_type sky;
uniform vec3 top : source_color = vec3(0.012, 0.010, 0.050);
uniform vec3 mid : source_color = vec3(0.10, 0.045, 0.19);
uniform vec3 low : source_color = vec3(0.42, 0.10, 0.20);
uniform vec3 moon_dir = vec3(0.12, 0.33, -0.94);
uniform vec3 moon_color : source_color = vec3(1.0, 0.84, 0.72);

float h(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float vn(vec3 p) { vec3 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f);
	return mix(mix(mix(h(i), h(i+vec3(1,0,0)), f.x), mix(h(i+vec3(0,1,0)), h(i+vec3(1,1,0)), f.x), f.y),
		mix(mix(h(i+vec3(0,0,1)), h(i+vec3(1,0,1)), f.x), mix(h(i+vec3(0,1,1)), h(i+vec3(1,1,1)), f.x), f.y), f.z); }
float fbm(vec3 p) { float a = 0.5, s = 0.0; for (int i = 0; i < 6; i++) { s += a * vn(p); p = p * 2.07 + 11.3; a *= 0.5; } return s; }

void sky() {
	vec3 d = EYEDIR;
	float y = clamp(d.y, 0.0, 1.0);
	vec3 col = mix(low, mid, smoothstep(0.0, 0.22, y));
	col = mix(col, top, smoothstep(0.18, 0.7, y));
	vec3 s = d * 260.0; float star = step(0.9965, h(floor(s))) * smoothstep(0.45, 0.1, length(fract(s) - 0.5));
	col += star * smoothstep(0.1, 0.35, y) * 2.0;
	vec3 md = normalize(moon_dir);
	float m = dot(d, md);
	float disc = smoothstep(0.99560, 0.99585, m);
	float crater = fbm(d * 55.0);
	col = mix(col, moon_color * (0.75 + 0.9 * smoothstep(0.35, 0.65, crater)), disc);
	col += moon_color * (pow(max(m, 0.0), 260.0) * 0.55 + pow(max(m, 0.0), 24.0) * 0.16);
	// torn clouds, lit from behind by the moon
	vec3 cp = vec3(d.x, d.y * 3.2, d.z) * 2.6;
	float c = fbm(cp + fbm(cp * 1.7) * 1.4 + vec3(TIME * 0.008, 0.0, 0.0));
	float cloud = smoothstep(0.50, 0.66, c) * smoothstep(0.02, 0.12, y) * smoothstep(0.75, 0.3, y);
	float edge = smoothstep(0.50, 0.55, c) - smoothstep(0.56, 0.64, c);
	vec3 cc = mix(vec3(0.020, 0.012, 0.045), vec3(0.12, 0.04, 0.12), smoothstep(0.3, 0.0, y));
	cc += moon_color * edge * pow(max(m, 0.0), 6.0) * 1.3;
	COLOR = mix(col, cc, cloud * 0.93);
}
