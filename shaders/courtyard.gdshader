shader_type spatial;

uniform sampler2D stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D floor_stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 local_position;
varying vec3 local_normal;

void vertex() {
	local_position = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	vec3 w = pow(abs(normalize(local_normal)), vec3(5.0));
	w /= max(w.x + w.y + w.z, 0.001);
	vec3 grain = texture(stone, local_position.zy).rgb * w.x
		+ texture(stone, local_position.xz).rgb * w.y
		+ texture(stone, local_position.xy).rgb * w.z;
	float floor_mix = (1.0 - smoothstep(0.09, 0.21, local_position.y)) * w.y;
	vec3 floor_grain = texture(floor_stone, local_position.xz * 0.56).rgb;
	ALBEDO = COLOR.rgb * mix(0.62 + grain * 1.1, 0.85 + floor_grain * 0.4, floor_mix);
	ROUGHNESS = 0.94;
}
