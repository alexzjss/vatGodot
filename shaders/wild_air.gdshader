shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled, depth_draw_never, blend_add;

uniform vec3 air_color = vec3(1.15, 1.0, 0.55);
uniform float fall = 0.06;
uniform float size = 0.022;
uniform float blink = 0.0;
uniform float density = 0.45;
varying float opacity;

void vertex() {
	float seed = INSTANCE_CUSTOM.w;
	vec3 extent = vec3(36.0, 13.0, 36.0);
	vec3 velocity = vec3(0.9 + sin(seed * 30.0) * 0.5, -fall * (0.5 + seed), 0.35);
	vec3 drift = vec3(sin(TIME * 0.9 + seed * 50.0), sin(TIME * 1.3 + seed * 47.0), cos(TIME * 0.7 + seed * 30.0));
	vec3 p = mod(INSTANCE_CUSTOM.xyz * extent + velocity * TIME + drift, extent) - extent * 0.5;
	vec3 eye = (VIEW_MATRIX * vec4(CAMERA_POSITION_WORLD + p, 1.0)).xyz;
	float dist = length(p);
	opacity = step(seed, density) * smoothstep(0.6, 2.0, dist) * (1.0 - smoothstep(12.0, 19.0, dist));
	opacity *= mix(1.0, pow(max(0.0, sin(TIME * 2.8 + seed * 39.0)), 4.0), blink);
	POSITION = PROJECTION_MATRIX * vec4(eye + vec3(VERTEX.xy * size * (0.55 + seed), 0.0), 1.0);
}

void fragment() {
	ALBEDO = air_color;
	ALPHA = (1.0 - smoothstep(0.0, 0.5, length(UV - 0.5))) * opacity;
}
