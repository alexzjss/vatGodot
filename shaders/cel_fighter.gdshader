shader_type spatial;
render_mode unshaded, fog_disabled;

#include "res://shaders/scenery.gdshaderinc"

uniform int anime = 3;
uniform bool anime_head = true;
uniform bool body_folds = true;
uniform int material_override_id = -1;
uniform float shoulder = 0.19;
uniform float elbow_z = 0.0;
uniform float gloss = 1.0;
uniform float rim = 1.7;
uniform float ink_strength = 1.7;
uniform vec3 rim_color = vec3(1.5, 1.05, 0.62);
uniform sampler2DArray hero_photos : source_color, repeat_enable, filter_linear_mipmap;
uniform bool has_hero_photos = false;
uniform sampler2D face_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform bool has_face_texture = false;
uniform float photo_strength : hint_range(0.0, 1.0) = 1.0;
varying vec3 rest_position;
varying vec3 world_position;
varying vec3 world_normal;
varying float mat_code;

const vec4 GARB[17] = {
	vec4(.170,1.345,.058,1.265), vec4(.158,1.292,.085,1.225), vec4(.152,1.135,.030,1.172),
	vec4(.148,1.078,.052,1.062), vec4(.190,1.262,.118,1.215), vec4(.150,1.215,.092,1.150),
	vec4(.012,.105,.135,.150), vec4(.232,.055,.208,.170), vec4(.272,.170,.322,.080),
	vec4(.405,.075,.350,.150), vec4(-.085,.905,.030,.775), vec4(.095,.880,.010,.815),
	vec4(-.095,.545,.050,.470), vec4(.090,.470,-.015,.425), vec4(-.060,.405,.045,.360),
	vec4(-.090,.205,.055,.160), vec4(.085,.150,-.020,.118)
};
const float GARW[17] = {.040,.026,.034,.022,.022,.020,.040,.036,.030,.024,.050,.030,.046,.032,.022,.034,.024};

vec2 wedge(vec2 p, vec2 a, vec2 b, float w, float aa) {
	vec2 d = normalize(b - a), q = p - a;
	float t = dot(q, d) / length(b - a);
	if (t < 0.0 || t > 1.0) { return vec2(0.0); }
	float n = (d.x * q.y - d.y * q.x) * (d.x >= 0.0 ? 1.0 : -1.0);
	float up = w * 0.10 * (1.0 - t), dn = w * 0.90 * (1.0 - t);
	float sh = (1.0 - smoothstep(up - aa, up + aa, n)) * smoothstep(-dn - aa, -dn + aa, n);
	float th = 0.0034 * smoothstep(0.0, 0.15, t) * (1.0 - 0.8 * t);
	return vec2(sh * smoothstep(0.0, 0.08, t),
		(1.0 - smoothstep(th * 0.5, th * 0.5 + aa, abs(n - up))) * smoothstep(0.0, 0.10, t));
}

vec2 garb(vec3 r) {
	vec2 p, folds = vec2(0.0);
	float x = abs(r.x), y = r.y;
	int start, end;
	if (x > shoulder + 0.01 && y > 1.2) {
		p = vec2(x - shoulder, abs(atan(r.z - elbow_z, -(y - 1.405))) * 0.065);
		start = 6; end = 10;
	} else if (y > 0.95) {
		if (y > 1.5) { return folds; }
		p = vec2(x + (r.x < 0.0 ? 0.012 : 0.0), y + (r.x < 0.0 ? 0.028 : -0.004));
		start = r.z < 0.0 ? 2 : 0; end = 6;
	} else {
		float t = clamp((0.92 - y) / 0.805, 0.0, 1.0);
		float a = atan(x - mix(0.094, 0.055, t), r.z - mix(0.006, -0.032, t));
		p = vec2(a * 0.062 + (r.x < 0.0 ? 0.012 : -0.008), y + (r.x < 0.0 ? 0.014 : 0.0));
		start = 10; end = 17;
	}
	float aa = max(fwidth(r.x) + fwidth(r.z), fwidth(y)) * 0.6 + 0.0002;
	for (int i = start; i < end; i++) {
		folds = max(folds, wedge(p, GARB[i].xy, GARB[i].zw, GARW[i], aa));
	}
	return folds;
}

void vertex() {
	rest_position = VERTEX;
	mat_code = UV2.x;
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	int mt = material_override_id >= 0 ? material_override_id : int(floor(mat_code + 0.5));
	vec3 r = rest_position, base = COLOR.rgb, n = normalize(world_normal);
	if (has_face_texture) {
		vec4 face = texture(face_texture, UV);
		if (face.a < 0.45) { discard; }
		base = face.rgb;
	}
	vec3 v = normalize(CAMERA_POSITION_WORLD - world_position), key = normalize(sun_direction);
	vec3 key_hue = sun_color / max(max(sun_color.r, sun_color.g), max(sun_color.b, 0.001));
	vec3 amb_hue = shade_color / max(max(shade_color.r, shade_color.g), max(shade_color.b, 0.001));
	bool skin = mt == 1 || mt == 2 || (has_face_texture && mt == 8), hair = mt == 3, metal = mt == 4;
	bool leather = mt >= 17 && mt <= 20;
	bool cloth = mt == 0 || mt == 5 || mt == 6 || (mt >= 10 && mt <= 13) || (mt >= 16 && mt <= 20);
	if (has_hero_photos && (metal || (cloth && anime != 3) || ((skin || hair) && !anime_head))) {
		float layer = skin ? 3.0 : (hair ? 4.0 : (metal ? 2.0 : (leather ? 1.0 : 0.0)));
		vec2 q = vec2(r.x + r.z * 0.73, r.y) * (metal ? 1.8 : 2.8);
		vec3 pic = texture(hero_photos, vec3(q, layer)).rgb;
		vec3 mean = max(textureLod(hero_photos, vec3(0.5, 0.5, layer), 12.0).rgb, vec3(0.01));
		base *= mix(vec3(1.0), pic / mean, photo_strength * 0.52);
	}
	float t = dot(n, key), w = fwidth(t) * 0.8 + 0.008;
	float l = smoothstep(0.22 - w, 0.22 + w, t);
	float back = smoothstep(-0.38 - w, -0.38 + w, t);
	float dark = 1.0 - smoothstep(0.015, 0.10, dot(base, vec3(0.30, 0.55, 0.15)));
	vec3 col = base * mix(shade_color, sun_color, smoothstep(-0.23, 0.9, t));
	if (cloth && anime > 0) {
		vec2 fold = body_folds ? garb(r) : vec2(0.0);
		vec3 paint = base + vec3(0.011, 0.012, 0.018) * dark;
		float heavy = float(anime == 3);
		l *= 1.0 - fold.x;
		vec3 low = paint * mix(mix(vec3(0.50, 0.47, 0.66), vec3(0.36, 0.33, 0.52), heavy),
			vec3(mix(0.42, 0.30, heavy)), dark) * mix(vec3(1.0), amb_hue, 0.4);
		vec3 top = paint * mix(vec3(1.0), key_hue, 0.55) * mix(1.06, 1.14, heavy);
		col = mix(low, top, l) * mix(mix(0.78, 0.45, heavy), 1.0, max(back, l));
		float highlight = smoothstep(0.86 - w, 0.86 + w, t) * l;
		col += (paint * 0.30 + vec3(0.016, 0.020, 0.032) * dark)
			* highlight * (leather ? 1.0 : 0.4) * mix(1.0, 1.6, heavy) * gloss;
		col = mix(col, paint * mix(0.14, 0.06, heavy), clamp(fold.y * ink_strength, 0.0, 1.0));
	} else if (skin && anime_head) {
		l = smoothstep(0.17 - w, 0.17 + w, t);
		col = mix(base * vec3(0.66, 0.40, 0.40), base * mix(vec3(1.0), key_hue, 0.5) * 1.04, l);
		col *= mix(vec3(0.70, 0.60, 0.66), vec3(1.0), max(l, smoothstep(-0.42 - w, -0.42 + w, t)));
		col += vec3(0.16, 0.13, 0.10) * smoothstep(0.90 - w, 0.90 + w, t) * l * gloss;
	} else if (hair && anime_head) {
		float pale = smoothstep(0.22, 0.60, dot(base, vec3(0.30, 0.55, 0.15)));
		vec3 paint = base + vec3(0.010, 0.012, 0.022) * (1.0 - pale);
		l = smoothstep(0.20 - w, 0.20 + w, t);
		col = mix(paint * mix(vec3(0.34, 0.32, 0.52), vec3(0.46, 0.49, 0.66), pale),
			paint * mix(vec3(1.0), key_hue, 0.4) * mix(1.06, 0.86, pale), l);
		col *= mix(mix(0.45, 0.80, pale), 1.0, max(l, smoothstep(-0.36 - w, -0.36 + w, t)));
		float a = atan(r.x, r.z + 0.004), tooth = abs(fract(a * 5.5) - 0.5) * 2.0;
		float y0 = 1.712 + 0.030 * tooth + 0.012 * abs(fract(a * 13.0 + 0.3) - 0.5) * 2.0;
		float thick = 0.006 + 0.022 * tooth * tooth, aa = min(thick, fwidth(r.y) + 0.001);
		float ring = (1.0 - smoothstep(thick - aa, thick + aa, abs(r.y - y0))) * smoothstep(-0.15, 0.25, t);
		col = mix(col, mix(paint * 2.2 + vec3(0.10, 0.15, 0.30),
			paint * 1.12 + vec3(0.10, 0.11, 0.15), pale), clamp(ring * mix(0.9, 0.72, pale) * gloss, 0.0, 1.0));
	} else if (metal) {
		float shine = max(dot(n, normalize(key + v)), 0.0);
		col += sun_color * mix(vec3(0.27), base, 0.55)
			* (0.42 * pow(shine, 48.0) + 0.18 * pow(shine, 7.0)) * gloss;
	}
	float edge = pow(1.0 - max(dot(n, v), 0.0), 3.0);
	col += rim_color * edge * smoothstep(-0.35, 0.85, dot(n, -key)) * rim * 0.16;
	ALBEDO = col;
}
