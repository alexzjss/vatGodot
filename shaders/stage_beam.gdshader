shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// a shaft of light with dust drifting inside it
uniform vec3 color : source_color = vec3(0.6, 0.7, 1.0);
uniform float power = 0.12;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f); return mix(mix(h(i), h(i+vec2(1,0)), f.x), mix(h(i+vec2(0,1)), h(i+vec2(1,1)), f.x), f.y); }
void fragment() {
	float face = pow(abs(dot(normalize(NORMAL), VIEW)), 2.0);
	float along = 1.0 - clamp(UV.y * 2.0, 0.0, 1.0);
	float dust = 0.6 + 0.4 * vn(vec2(UV.x * 24.0, UV.y * 6.0 - TIME * 0.25));
	ALBEDO = color * power;
	ALPHA = face * smoothstep(0.0, 0.5, along) * smoothstep(1.0, 0.7, along) * dust * smoothstep(1.5, 5.0, -VERTEX.z);
}
