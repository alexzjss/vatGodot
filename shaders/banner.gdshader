shader_type spatial;
render_mode cull_disabled;
uniform vec3 cloth : source_color = vec3(0.30, 0.02, 0.07);
uniform vec3 gold : source_color = vec3(0.85, 0.56, 0.18);
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f); return mix(mix(h(i), h(i+vec2(1,0)), f.x), mix(h(i+vec2(0,1)), h(i+vec2(1,1)), f.x), f.y); }
void vertex() {
	float k = UV.y; vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.z += sin(TIME * 2.1 + UV.y * 7.0 + UV.x * 2.0 + w.x) * 0.22 * k;
	VERTEX.x += sin(TIME * 1.3 + UV.y * 4.0 + w.z) * 0.09 * k;
}
void fragment() {
	vec2 u = UV;
	float torn = 0.82 + vn(vec2(u.x * 9.0, 3.0)) * 0.18;
	if (u.y > torn) discard;
	vec2 c = (u - vec2(0.5, 0.36)) * vec2(1.0, 2.6);
	float r = length(c);
	float dial = smoothstep(0.012, 0.0, abs(r - 0.33)) + smoothstep(0.008, 0.0, abs(r - 0.27));
	dial += step(0.28, r) * step(r, 0.33) * step(0.82, fract(atan(c.y, c.x) / 6.28318 * 12.0));
	dial += smoothstep(0.014, 0.0, abs(c.x)) * step(c.y, 0.0) * step(-0.24, c.y) + smoothstep(0.014, 0.0, abs(c.y - c.x * 0.6)) * step(0.0, c.x) * step(c.x, 0.17);
	float border = step(u.x, 0.06) + step(0.94, u.x);
	vec3 col = cloth * (0.55 + 0.7 * vn(u * vec2(30.0, 80.0)) * 0.5 + vn(u * 6.0) * 0.5);
	col = mix(col, gold, clamp(dial + border, 0.0, 1.0));
	ALBEDO = col; ROUGHNESS = 0.8; EMISSION = gold * clamp(dial, 0.0, 1.0) * 0.25;
	BACKLIGHT = col * 0.4;
}
