shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// birds, bats and butterflies: two wings beating
uniform vec3 color : source_color = vec3(0.02, 0.01, 0.03);
uniform float beat = 7.0;
uniform float lift = 0.6;
void vertex() {
	float ph = float(INSTANCE_ID) * 1.7;
	float flap = sin(TIME * beat + ph) * smoothstep(-0.35, 0.3, sin(TIME * 0.7 + ph * 3.0));
	VERTEX.y += flap * abs(VERTEX.x) * lift;
}
void fragment() { ALBEDO = color; }
