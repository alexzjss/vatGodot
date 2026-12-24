uniform vec3 color : source_color = vec3(1.0);
uniform float power = 1.0;
uniform float alpha = 1.0;
uniform int shape = 0;
uniform float spin = 0.0;
varying float id;

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f); return mix(mix(h(i), h(i+vec2(1,0)), f.x), mix(h(i+vec2(0,1)), h(i+vec2(1,1)), f.x), f.y); }

void vertex() {
	id = fract(float(INSTANCE_ID) * 0.6180339);
	vec3 v = VERTEX;
	if (spin > 0.0) {
		float a = TIME * spin * (0.5 + id) + id * 40.0;
		v.xy = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * v.xy;
		v.x *= cos(a * 1.7);
	}
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX = v * s;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p), a = 0.0;
	vec3 c = color;
	if (shape == 1) { a = smoothstep(1.0, 0.2, r) * (0.75 + 0.25 * cos(atan(p.y, p.x) * 6.0)); }
	else if (shape == 2) { float w = (1.0 - p.y * p.y) * 0.6; a = step(abs(p.x + p.y * p.y * 0.2), w); c *= 0.7 + 0.6 * step(p.x, 0.0); c *= 1.0 - 0.4 * step(abs(p.x), 0.06); }
	else if (shape == 3) { a = smoothstep(1.0, 0.0, abs(p.x)) * smoothstep(1.0, 0.3, abs(p.y)); }
	else if (shape == 4) { a = smoothstep(1.0, 0.1, r) * (0.35 + 0.65 * vn(p * 2.0 + id * 17.0 + TIME * 0.15)); }
	else if (shape == 5) { a = step(abs(p.x), 0.7) * step(abs(p.y), 0.9); c *= 0.8 + 0.2 * step(0.5, fract(p.y * 4.0)); }
	else if (shape == 6) { a = step(abs(p.x) + abs(p.y) * 0.7, 0.9); c *= 0.6 + 0.6 * step(p.x, p.y); }
	else { a = smoothstep(1.0, 0.0, r); a *= a; }
	// nothing right in front of the lens: the fighters must stay readable
	a *= smoothstep(1.2, 4.5, -VERTEX.z);
	ALBEDO = c * power * COLOR.rgb;
	ALPHA = clamp(a * alpha * COLOR.a, 0.0, 1.0);
}
