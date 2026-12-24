shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// the sea of cloud at the bottom of the gulf and of the cracks
uniform vec3 color : source_color = vec3(0.30, 0.17, 0.30);
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float n = vn(wp.xz * 0.011 + vec2(TIME * 0.012, 0.0));
	float k = n * 0.6 + vn(wp.xz * 0.031 - vec2(TIME * 0.02, 0.0) + n * 2.0) * 0.4;
	ALBEDO = color * (k > 0.55 ? 1.36 : k > 0.46 ? 1.16 : 0.98);
}
