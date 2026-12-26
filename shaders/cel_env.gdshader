shader_type spatial;
render_mode unshaded, fog_disabled;

#include "res://shaders/scenery.gdshaderinc"

uniform sampler2DArray sheets_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray sheets_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_sheets = false;
uniform int material_override_id = -1;
uniform vec4 material_tint : source_color = vec4(1.0);
uniform int scene_style : hint_range(1, 2) = 2;
uniform float ink_strength : hint_range(0.0, 2.0) = 1.0;
varying vec3 world_position;
varying vec3 world_normal;
varying float material_id;

vec3 rel(float layer, vec2 p) {
	return texture(sheets_albedo, vec3(p, layer)).rgb /
		max(textureLod(sheets_albedo, vec3(0.5, 0.5, layer), 12.0).rgb, vec3(0.01));
}

vec3 tri(float layer, vec3 p, vec3 w) {
	return rel(layer, p.zy) * w.x + rel(layer, p.xz) * w.y + rel(layer, p.xy) * w.z;
}

vec2 bump(float layer, vec2 p) {
	return texture(sheets_normal, vec3(p, layer)).rg * 2.0 - 1.0;
}

vec3 tri_bump(float layer, vec3 p, vec3 w) {
	vec2 x = bump(layer, p.zy), y = bump(layer, p.xz), z = bump(layer, p.xy);
	return vec3(0.0, x.y, x.x) * w.x + vec3(y.x, 0.0, y.y) * w.y + vec3(z, 0.0) * w.z;
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = MODEL_NORMAL_MATRIX * NORMAL;
	material_id = UV2.x;
}

void fragment() {
	vec3 p = world_position, n = normalize(world_normal), ns = n, base = COLOR.rgb * material_tint.rgb;
	int mt = material_override_id >= 0 ? material_override_id : int(floor(material_id + 0.5));
	float ink = float(scene_style == 2);
	float calm = smoothstep(0.70, 0.93, n.y) * (1.0 - smoothstep(0.08, 0.32, abs(p.y)));
	float joint = 0.0;
	vec3 w = pow(abs(n), vec3(4.0));
	w /= max(dot(w, vec3(1.0)), 0.001);
	if (has_sheets && mt != 7 && mt != 23) {
		float layer = 2.0, metres = 0.42, strength = 0.75, relief = 0.60;
		bool horizontal = abs(n.y) > 0.93;
		if (mt == 0 || mt == 1 || mt == 26) {
			layer = 5.0; metres = mt == 26 ? 0.15 : 0.36;
			strength = mt == 26 ? 0.50 : 0.65;
			if (mt != 26 && n.y > 0.35 && !horizontal) {
				layer = 6.0; metres = 0.48;
			} else if (mt != 26 && base.r > base.b * (n.y < 0.70 ? 2.4 : 1.22)) {
				layer = 4.0; metres = 0.55;
			}
		} else if (mt == 9 || mt == 21) {
			layer = 1.0; metres = mt == 9 ? 0.30 : 0.22;
			strength = mt == 9 ? 0.75 : 0.14; relief = mt == 9 ? 0.8 : 0.3;
		} else if (mt == 22) {
			layer = 3.0; metres = 0.38; strength = 1.0; relief = 0.9;
		} else if (mt == 25) {
			metres = 0.055; relief = 0.9; strength = 0.80;
		} else if (mt >= 27 && mt <= 35) {
			if (mt == 27) { layer = 7.0; metres = 0.155; }
			else if (mt == 28) { layer = 8.0; metres = 0.42; }
			else if (mt == 29) { layer = 9.0; metres = 0.24; }
			else if (mt == 31) { layer = 10.0; metres = 0.40; }
			else if (mt == 32) { layer = 13.0; metres = 0.30; }
			else if (mt == 33) { layer = 14.0; metres = 0.36; }
			else if (mt == 34) { layer = 11.0; metres = 0.12; }
			else { layer = 12.0; metres = 0.20; }
			if (horizontal && (mt == 31 || mt == 32 || mt == 34)) { layer = 2.0; }
			strength = 0.95;
		}
		vec3 pic = tri(layer, p * metres, w);
		vec3 bumpiness = tri_bump(layer, p * metres, w);
		if (mt == 22) {
			vec2 q = vec2((p.x + p.z) * 0.9, p.y * 0.38);
			pic = rel(layer, q);
			vec2 bark = bump(layer, q);
			bumpiness = vec3(bark.x, bark.y * 0.4, -bark.x);
		} else if (layer == 2.0 && (mt < 27 || mt == 30)) {
			pic *= mix(vec3(1.0), tri(layer, p * (mt == 25 ? 0.013 : 0.09), w), 0.65);
			bumpiness += tri_bump(layer, p * (mt == 25 ? 0.013 : 0.024), w) * 0.7;
		}
		if (mt == 24) {
			base = mix(vec3(0.19, 0.18, 0.175), base * 1.6, 0.5);
			base = mix(base, vec3(0.075, 0.105, 0.035) * tri(0.0, p * 0.6, w),
				smoothstep(0.45, 0.75, n.y + (pic.g - 1.0) * 0.5) * 0.85);
			relief = 1.2;
		}
		float pl = dot(pic, vec3(0.33));
		float color_detail = mt == 21 || mt == 25 ? 0.0 : (mt == 27 || mt == 29 || mt == 33 ? 0.85 : 0.50);
		float quiet = mt == 21 || mt == 25 ? 0.0 : calm;
		base *= mix(vec3(1.0), mix(vec3(pl), pic, color_detail), strength * mix(0.70, 0.16, quiet));
		ns = normalize(n + bumpiness * relief * mix(0.75, 0.14, quiet));
		joint = (1.0 - smoothstep(0.34, mix(0.52, 0.58, ink), pl)) * mix(0.45, 0.75, ink) * step(abs(n.y), 0.60);
	}
	if ((mt == 0 || mt == 1) && (!has_sheets || calm > 0.0)) {
		vec2 q = abs(n.y) > 0.60 ? p.xz : (abs(n.x) > abs(n.z) ? p.zy : p.xy);
		if (mt == 1) { q = p.xy * 3.1; }
		vec2 blocks = q * vec2(0.85, 1.75);
		float row = floor(blocks.y);
		blocks.x += mod(row, 2.0) * 0.5 + art_hash(vec2(row)) * 0.13;
		vec2 f = fract(blocks);
		float g = min(min(f.x, 1.0 - f.x) / 0.85, min(f.y, 1.0 - f.y) / 1.75);
		float wear = art_noise(q * 1.6);
		float fade = 1.0 - smoothstep(25.0, 70.0, distance(CAMERA_POSITION_WORLD, p));
		float seam = (1.0 - smoothstep(0.022, 0.034 + fwidth(blocks.y) * 1.3, g + (wear - 0.5) * 0.035)) * fade;
		if (mt == 0) {
			joint = max(joint, seam * step(0.32, art_hash(floor(blocks)) + wear * 0.5) * mix(0.8, 0.32, calm));
		} else {
			base *= mix(1.0, 0.78 + wear * 0.43, mix(0.70, 0.16, calm));
		}
	}
	vec3 col = scenery_light(base, ns, 0.0, ink, joint * ink_strength);
	if (mt == 7 || mt == 15) { col = base * 2.0; }
	ALBEDO = scenery_grade(scenery_fog(col, p, CAMERA_POSITION_WORLD));
}
