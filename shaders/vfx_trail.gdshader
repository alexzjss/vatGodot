shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 edge_color : source_color = vec4(0.48, 0.8, 1.0, 1.0);
uniform vec4 dark_color : source_color = vec4(0.10, 0.23, 0.48, 1.0);
uniform vec4 hot_color : source_color = vec4(0.96, 0.99, 1.0, 1.0);
uniform bool painted = false;

void fragment() {
	float y = UV.y;
	float age = UV.x;
	float grain = sin(y * 146.0 + sin(age * 31.0) * 4.0 - TIME * 7.0);
	float lip = 0.80 + (painted ? grain * 0.035 : 0.0);
	float d = y - lip;
	float edge = exp(-d * d * (d > 0.0 ? 900.0 : 260.0));
	float smear = pow(smoothstep(lip - 0.62, lip, y), 2.0) * step(d, 0.0) * (0.35 + 0.28 * grain);
	vec3 tint = mix(dark_color.rgb, edge_color.rgb, y);
	ALBEDO = mix(tint, hot_color.rgb * 1.5, edge * 0.82);
	ALPHA = painted ? clamp(edge + smear, 0.0, 1.0) * pow(age, 1.4) * 0.72
		: edge * age * age * 0.42;
}
