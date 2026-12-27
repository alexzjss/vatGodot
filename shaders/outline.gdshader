shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;

uniform vec3 ink_color = vec3(0.010, 0.008, 0.014);
uniform float line_width : hint_range(0.0, 0.02) = 0.003;
uniform float ink_strength : hint_range(0.0, 3.0) = 1.7;

void vertex() {
	VERTEX += NORMAL * line_width * ink_strength;
}

void fragment() {
	ALBEDO = ink_color;
}
