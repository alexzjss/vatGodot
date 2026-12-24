shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
// the arenas of the web game: one colour and one surface kind per vertex, painted here
global uniform vec3 focus_point;
uniform vec3 ambient : source_color = vec3(0.3, 0.27, 0.55);
varying vec3 wp;
varying vec3 wn;
varying float kind;

float h(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float vn(vec3 p) { vec3 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f);
	return mix(mix(mix(h(i), h(i+vec3(1,0,0)), f.x), mix(h(i+vec3(0,1,0)), h(i+vec3(1,1,0)), f.x), f.y),
		mix(mix(h(i+vec3(0,0,1)), h(i+vec3(1,0,1)), f.x), mix(h(i+vec3(0,1,1)), h(i+vec3(1,1,1)), f.x), f.y), f.z); }
float fbm(vec3 p) { float a = 0.5, s = 0.0; for (int i = 0; i < 4; i++) { s += a * vn(p); p = p * 2.03 + 17.1; a *= 0.5; } return s; }

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(mat3(MODEL_MATRIX) * NORMAL); kind = floor(UV.x + 0.5); }

void fragment() {
	vec3 col = COLOR.rgb;
	// scenery standing between the camera and the hero is thinned out so the fight stays visible
	vec3 ray = focus_point - CAMERA_POSITION_WORLD;
	float along = dot(wp - CAMERA_POSITION_WORLD, ray) / max(dot(ray, ray), 0.01);
	if (wp.y > 0.35 && along > 0.0 && along < 0.9) {
		float off = length(wp - CAMERA_POSITION_WORLD - ray * along);
		if (off < 2.6 && fract(dot(FRAGCOORD.xy, vec2(0.75487766, 0.56984029))) < 1.0 - smoothstep(1.4, 2.6, off)) discard;
	}
	float big = fbm(wp * 0.55), fine = vn(wp * 9.0);
	col *= 0.62 + 0.75 * big + 0.18 * (fine - 0.5);
	// brushed strokes
	col *= 0.86 + 0.28 * step(0.5, fbm(vec3(wp.x * 1.6 + wp.z, (wp.y - wp.x * 0.3) * 7.0, wp.z * 1.6)));
	bool masonry = kind < 1.5 || kind == 8.0;
	float joint = 0.0;
	if (masonry) {
		vec3 an = abs(wn);
		vec2 q = an.y > 0.6 ? wp.xz * 0.8 : (an.x > an.z ? wp.zy : wp.xy) * vec2(0.9, 1.9);
		q.x += step(1.0, mod(q.y, 2.0)) * 0.5;
		q += (vec2(vn(wp * 2.3), vn(wp * 2.3 + 9.0)) - 0.5) * 0.14;
		vec2 f = fract(q), e = min(f, 1.0 - f);
		joint = 1.0 - smoothstep(0.015, 0.05, min(e.x, e.y));
		col = mix(col * (0.85 + 0.3 * h(vec3(floor(q), 1.0))), col * 0.18, joint);
	}
	float wet = smoothstep(0.52, 0.60, fbm(vec3(wp.x, 0.0, wp.z) * 0.28 + 4.0)) * step(0.7, wn.y) * step(abs(wp.y), 0.15);
	ALBEDO = col * (1.0 - 0.55 * wet);
	ROUGHNESS = mix(0.85, 0.06, wet);
	METALLIC = 0.4 * wet;
	SPECULAR = 0.4;
	AO = 1.0 - 0.6 * joint;
	EMISSION = col * ambient * 0.35;
	if (kind == 7.0) EMISSION = COLOR.rgb * 2.2;
}
