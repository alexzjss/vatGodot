shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 shadow_color = vec3(0.032, 0.021, 0.037);
uniform float opacity : hint_range(0.0, 1.0) = 0.48;

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	ALBEDO = shadow_color;
	ALPHA = opacity * (1.0 - smoothstep(0.15, 1.0, r)) * exp(-r * r * 1.6);
}
