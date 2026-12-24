shader_type spatial;
render_mode unshaded, cull_front;

uniform float width = 0.0055;
uniform vec3 ink : source_color = vec3(0.012, 0.006, 0.022);
uniform bool smooth_from_uv = true;

void vertex() {
	vec3 h = vec3(UV, UV2.x);
	vec3 n = (smooth_from_uv && length(h) > 0.5) ? normalize(h) : NORMAL;
	float d = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	// brush line: it swells and thins along the body
	float brush = 0.82 + 0.45 * abs(sin(VERTEX.y * 19.0 + VERTEX.x * 11.0));
	VERTEX += n * width * brush * (0.45 + clamp(d, 1.5, 14.0) * 0.14);
}

void fragment() { ALBEDO = ink; }
