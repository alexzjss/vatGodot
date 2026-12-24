shader_type canvas_item;
// frame of an impact: speed lines from the edges, ink vignette, a touch of colour split
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float lines = 0.0;
uniform vec2 center = vec2(0.5, 0.5);
float h(float x) { return fract(sin(x * 91.7) * 43758.5453); }
void fragment() {
	vec2 d = SCREEN_UV - center;
	float r = length(d * vec2(1.6, 1.0));
	vec2 split = d * 0.006 * smoothstep(0.15, 0.8, r);
	vec3 col = vec3(texture(screen, SCREEN_UV + split).r, texture(screen, SCREEN_UV).g, texture(screen, SCREEN_UV - split).b);
	col *= 1.0 - smoothstep(0.45, 1.05, r) * 0.55;
	float a = atan(d.y, d.x * 1.6);
	float id = floor((a + 3.14159) * 90.0);
	float in_from = 0.42 + h(id) * 0.45;
	float line = step(0.80, h(id + 3.0)) * smoothstep(in_from, in_from + 0.35, r);
	col = mix(col, vec3(0.92, 0.90, 1.0), line * lines);
	COLOR = vec4(col, 1.0);
}
