shader_type spatial;
render_mode unshaded, cull_front;

uniform float width = 0.0055;
uniform vec3 ink : source_color = vec3(0.012, 0.006, 0.022);
uniform bool smooth_from_uv = true;
uniform vec3 sway = vec3(0.0);
uniform float hang_top = 0.0;
uniform float hang_len = 0.8;

void vertex() {
	vec3 h = vec3(UV, UV2.x);
	vec3 n = (smooth_from_uv && length(h) > 0.5) ? normalize(h) : NORMAL;
	float d = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	// brush line: it swells and thins along the body
	float brush = 0.82 + 0.45 * abs(sin(VERTEX.y * 19.0 + VERTEX.x * 11.0));
	if (hang_top > 0.0) {
		float w = pow(clamp((hang_top - VERTEX.y) / hang_len, 0.0, 1.0), 1.4);
		vec3 wave = vec3(sin(TIME * 5.3 + VERTEX.y * 7.0), 0.0, cos(TIME * 4.1 + VERTEX.y * 9.0)) * (0.018 + length(sway) * 0.14);
		VERTEX += (sway + wave) * w;
	}
	VERTEX += n * width * brush * (0.45 + clamp(d, 1.5, 14.0) * 0.14);
}

void fragment() { ALBEDO = ink; }
