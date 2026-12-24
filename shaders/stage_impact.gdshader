shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// what a heavy blow leaves on the floor: broken cracks, a crater shadow and a ring of dust running out.
// Dark and pale only: never the red of a warning.
uniform vec3 tint : source_color = vec3(0.7, 0.65, 0.6);
uniform vec3 dust : source_color = vec3(0.6, 0.55, 0.5);
uniform float age = 0.0;
uniform float fade = 1.0;
uniform float seed = 0.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f); return mix(mix(h(i), h(i+vec2(1,0)), f.x), mix(h(i+vec2(0,1)), h(i+vec2(1,1)), f.x), f.y); }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p), a = atan(p.y, p.x);
	// radial cracks, jagged, getting thinner outwards
	float wob = (vn(vec2(r * 9.0, seed)) - 0.5) * 0.9 + (vn(vec2(r * 23.0, seed + 3.0)) - 0.5) * 0.35;
	float t = a * 9.0 / 6.28318 + wob;
	float line_ = abs(fract(t) - 0.5) * 6.28318 * r / 9.0;
	float reach = 0.35 + 0.5 * h(vec2(floor(mod(t, 9.0)), seed));
	float crack = smoothstep(0.040 * (1.0 - r / reach), 0.008 * (1.0 - r / reach), line_) * step(r, reach);
	float rings = smoothstep(0.014, 0.0, abs(r - 0.24 - (vn(vec2(a * 5.0, seed)) - 0.5) * 0.10)) * step(0.45, vn(vec2(a * 3.0, seed + 8.0)));
	crack = max(crack, rings) * step(0.04, r);
	float crater = smoothstep(0.40, 0.0, r) * 0.55;
	float grow = clamp(age / 0.45, 0.0, 1.0);
	float ring = smoothstep(0.16, 0.0, abs(r - grow * 0.92)) * (1.0 - grow) * (0.4 + 0.6 * vn(p * 9.0 + seed));
	float edge = smoothstep(0.02, 0.0, abs(line_ - 0.044 * (1.0 - r / reach))) * step(r, reach) * smoothstep(0.5, 0.0, age);
	vec3 col = mix(vec3(0.008, 0.006, 0.012), tint, edge);
	col = mix(col, dust, ring);
	ALBEDO = col;
	ALPHA = clamp(max(max(crack * 0.9, crater), max(ring * 0.75, edge * 0.8)) * fade, 0.0, 1.0);
}
