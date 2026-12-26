class_name VfxTinta
extends RefCounted

const INK_SHADER := preload("res://shaders/vfx_tinta.gdshader")

enum Profile { SLASH, BURST, RING, BEAM, PILLAR, HAZARD }


static func brush(profile: Profile, tint: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = INK_SHADER
	material.render_priority = 11
	material.set_shader_parameter(&"profile", profile)
	material.set_shader_parameter(&"tint", tint)
	material.set_shader_parameter(&"dark_color", tint.darkened(0.70))
	material.set_shader_parameter(&"hot_color", tint.lerp(Color.WHITE, 0.71))
	return material
