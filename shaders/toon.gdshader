shader_type spatial;
render_mode cull_back, diffuse_toon, ambient_light_disabled;

uniform sampler2D albedo_map : source_color, filter_linear_mipmap, hint_default_white;
uniform bool use_map = false;
uniform vec3 rim_color : source_color = vec3(0.45, 0.65, 1.0);
uniform float rim_power = 1.0;
uniform vec3 shadow_tint : source_color = vec3(0.40, 0.34, 0.62);
uniform float flash = 0.0;
uniform vec3 flash_color : source_color = vec3(1.0);
// loose cloth: how far its free end trails, and the height it hangs from (0: not cloth)
uniform vec3 sway = vec3(0.0);
uniform float hang_top = 0.0;
uniform float hang_len = 0.8;

varying float kind;
varying vec3 rest;

float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float noise(vec3 p) {
	vec3 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}

void vertex() {
	kind = floor(UV2.y + 0.5);
	rest = VERTEX;
	if (hang_top > 0.0) {
		float w = pow(clamp((hang_top - VERTEX.y) / hang_len, 0.0, 1.0), 1.4);
		vec3 wave = vec3(sin(TIME * 5.3 + VERTEX.y * 7.0), 0.0, cos(TIME * 4.1 + VERTEX.y * 9.0)) * (0.018 + length(sway) * 0.14);
		VERTEX += (sway + wave) * w;
	}
}

void fragment() {
	vec3 base = COLOR.rgb;
	if (use_map) { vec4 t = texture(albedo_map, UV); if (t.a < 0.5) discard; base = t.rgb; }
	bool skin = kind < 2.5;
	bool metal = abs(kind - 4.0) < 0.5;
	if (!skin && !metal && !use_map) {
		// woven cloth and worn leather: fine grain plus broad brushed stains
		float grain = noise(rest * 260.0) - 0.5;
		float stain = noise(rest * vec3(14.0, 7.0, 14.0)) - 0.5;
		base *= 1.0 + grain * 0.22 + stain * 0.35;
	}
	ALBEDO = base;
	ROUGHNESS = metal ? 0.25 : (kind > 16.5 ? 0.45 : 0.9);
	METALLIC = metal ? 0.6 : 0.0;
	SPECULAR = metal ? 0.8 : 0.2;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	// black clothes would vanish into a night stage: they get a wider, stronger edge and a faint lift
	float dark = 1.0 - smoothstep(0.02, 0.16, dot(base, vec3(0.33)));
	float edge = smoothstep(0.35 - 0.16 * dark, 0.55 - 0.12 * dark, fres);
	EMISSION = base * (shadow_tint * 0.55 + vec3(0.22, 0.17, 0.20)) + shadow_tint * 0.045 * dark + rim_color * edge * rim_power * (0.25 + 0.3 * dark + base * 1.5) + flash_color * flash;
	if (abs(kind - 7.0) < 0.5) EMISSION = base * 4.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float att = ATTENUATION;
	float lit = smoothstep(0.02, 0.09, ndl) * smoothstep(0.15, 0.55, att > 1.0 ? 1.0 : att * 2.0);
	float hot = smoothstep(0.72, 0.78, ndl) * 0.35;
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * (lit * (1.0 + hot)) * min(att * 1.6, 1.0);
	vec3 h = normalize(VIEW + LIGHT);
	float sharp = (kind > 2.5 && kind < 3.5) ? 40.0 : 90.0;
	bool shiny = (kind > 2.5 && kind < 4.5) || kind > 16.5;
	if (shiny) SPECULAR_LIGHT += LIGHT_COLOR * smoothstep(0.45, 0.55, pow(max(dot(NORMAL, h), 0.0), sharp)) * lit * (kind == 4.0 ? 0.5 : 0.12);
}
