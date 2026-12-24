shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec3 hot : source_color = vec3(1.0, 0.82, 0.35);
uniform vec3 cold : source_color = vec3(0.95, 0.18, 0.05);
uniform float power = 2.6;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz),0,0,0), vec4(0,length(MODEL_MATRIX[1].xyz),0,0), vec4(0,0,1,0), vec4(0,0,0,1));
}
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f); return mix(mix(h(i), h(i+vec2(1,0)), f.x), mix(h(i+vec2(0,1)), h(i+vec2(1,1)), f.x), f.y); }
void fragment() {
	vec2 uv = UV; float up = 1.0 - uv.y;
	float n = vn(vec2(uv.x * 5.0, uv.y * 4.0 + TIME * 3.4)) * 0.6 + vn(vec2(uv.x * 11.0, uv.y * 9.0 + TIME * 6.0)) * 0.4;
	float x = (uv.x - 0.5 + (n - 0.5) * 0.35 * up) * 2.0;
	float shape = 1.0 - abs(x) / max(0.02, 0.95 * (1.0 - up) * (0.6 + 0.6 * smoothstep(0.0, 0.25, up)));
	float a = smoothstep(0.0, 0.25, shape + (n - 0.55) * 0.9) * smoothstep(0.0, 0.12, up);
	ALBEDO = mix(cold, hot, smoothstep(0.2, 0.9, shape - up * 0.5)) * power;
	ALPHA = a;
}
