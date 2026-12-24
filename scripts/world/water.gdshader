shader_type spatial;
render_mode blend_mix, cull_disabled;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float a = vn(wp.xz * 0.35 + vec2(TIME * 0.35, 0.0)), b = vn(wp.xz * 0.9 - vec2(0.0, TIME * 0.5));
	ALBEDO = vec3(0.03, 0.09, 0.15);
	ROUGHNESS = 0.08;
	METALLIC = 0.3;
	EMISSION = vec3(0.35, 0.45, 0.75) * step(0.78, a * 0.6 + b * 0.4) * 0.5;
	ALPHA = 0.82;
}
