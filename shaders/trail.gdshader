shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec3 color : source_color = vec3(0.4, 0.7, 1.0);
uniform float power = 3.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f); return mix(mix(h(i), h(i+vec2(1,0)), f.x), mix(h(i+vec2(0,1)), h(i+vec2(1,1)), f.x), f.y); }
void fragment() {
	// UV.x: age (0 newest), UV.y: across the blade (1 tip)
	float streak = vn(vec2(UV.x * 3.0 - TIME * 4.0, UV.y * 22.0));
	float edge = smoothstep(0.80, 0.97, UV.y);
	float body = smoothstep(0.0, 0.75, UV.y) * (0.35 + 0.9 * smoothstep(0.35, 0.75, streak));
	float fade = pow(1.0 - UV.x, 1.4);
	ALBEDO = mix(color, vec3(1.0), edge * 0.85) * power;
	ALPHA = clamp((body * 0.75 + edge) * fade, 0.0, 1.0);
}
