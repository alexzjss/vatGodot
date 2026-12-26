shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled, depth_draw_never, depth_test_disabled;

uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform float strength = 0.4;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth, SCREEN_UV).r, 1.0);
	float distance_blend = smoothstep(11.0, 32.0, -view.z / view.w);
	vec3 base = texture(screen, SCREEN_UV).rgb;
	vec3 sum = base;
	for (int i = 0; i < 8; i++) {
		float angle = float(i) * 0.785 + 0.4;
		float radius = i % 2 == 0 ? 3.4 : 1.8;
		sum += texture(screen, SCREEN_UV + vec2(cos(angle), sin(angle)) * radius / VIEWPORT_SIZE).rgb;
	}
	ALBEDO = mix(base, sum / 9.0, distance_blend * strength);
}
