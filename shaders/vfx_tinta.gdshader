shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color;
uniform vec4 dark_color : source_color;
uniform vec4 hot_color : source_color;
uniform int profile = 0;
uniform float progress = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float phase = TIME * 7.0;
	float grain = sin(UV.x * 86.0 + sin(UV.y * 126.0 + phase) * 1.8)
		* sin(UV.y * 73.0 - phase);
	float edge = p.y + grain * 0.09;
	float mask;
	if (profile == 0) {
		float width = pow(max(0.0, sin(UV.x * 3.141593)), 0.7);
		mask = (1.0 - smoothstep(width * 0.45, max(width, 0.01), abs(edge))) * width;
	} else if (profile == 1) {
		float spokes = 0.65 + 0.19 * sin(atan(p.y, p.x) * 13.0 + r * 7.0);
		mask = 1.0 - smoothstep(spokes - 0.13, spokes + grain * 0.07, r);
	} else if (profile == 2) {
		mask = 1.0 - smoothstep(0.027, 0.16, abs(r - 0.78 + grain * 0.035));
	} else if (profile == 5) {
		mask = (1.0 - smoothstep(0.45, 0.89, r + grain * 0.07)) * (0.33 + grain * 0.18);
	} else {
		float axis = profile == 3 ? p.x : p.y;
		mask = 1.0 - smoothstep(0.10, 0.89, abs(axis + grain * 0.08));
	}
	float fiber = smoothstep(-0.68, 0.58, grain + mask);
	vec3 paint = mix(dark_color.rgb, tint.rgb, clamp(mask * 0.92 + fiber * 0.23, 0.0, 1.0));
	ALBEDO = mix(paint, hot_color.rgb * 1.35, smoothstep(0.64, 1.0, mask) * fiber * 0.73);
	ALPHA = mask * (0.45 + 0.55 * fiber) * tint.a * (1.0 - smoothstep(0.14, 1.0, progress));
}
