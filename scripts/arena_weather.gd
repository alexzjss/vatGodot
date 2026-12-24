class_name ArenaWeather
extends RefCounted
# the air of a place: snow, rain, embers, leaves, fog... each one a cloud of GPU particles.
# Everything fades out close to the lens (see the mote shader) and the Qualidade option thins it.

const MIX := preload("res://shaders/stage_mote.gdshader")
const ADD := preload("res://shaders/stage_glow.gdshader")

## amount (at high quality), size, colour, shape, additive, strength, opacity, spin, life,
## direction, speed, spread in degrees, gravity, turbulence, band of heights, ring (only outside the fight)
const KINDS := {
	"snow": {"n": 1500, "size": Vector2(0.07, 0.07), "col": Color(0.90, 0.95, 1.0), "shape": 1, "alpha": 0.9, "life": 9.0, "dir": Vector3(0.3, -1, 0.1), "v": 1.1, "turb": 0.5, "low": 0.0, "high": 9.0},
	"blizzard": {"n": 2600, "size": Vector2(0.08, 0.05), "col": Color(0.85, 0.92, 1.0), "shape": 0, "alpha": 0.8, "life": 3.0, "dir": Vector3(1, -0.25, 0.15), "v": 9.0, "turb": 1.2, "low": 0.0, "high": 8.0},
	"rain": {"n": 2200, "size": Vector2(0.014, 0.55), "col": Color(0.62, 0.74, 0.95), "shape": 3, "alpha": 0.5, "life": 0.75, "dir": Vector3(0.12, -1, 0), "v": 15.0, "spread": 1.0, "low": 4.0, "high": 11.0},
	"splash": {"n": 500, "size": Vector2(0.035, 0.035), "col": Color(0.70, 0.82, 1.0), "shape": 0, "alpha": 0.7, "life": 0.28, "dir": Vector3.UP, "v": 1.6, "spread": 70.0, "g": -9.0, "low": 0.02, "high": 0.05},
	"embers": {"n": 420, "size": Vector2(0.035, 0.055), "col": Color(1.0, 0.45, 0.10), "shape": 0, "add": true, "power": 4.0, "life": 6.0, "dir": Vector3.UP, "v": 0.9, "g": 0.12, "turb": 1.0, "low": 0.0, "high": 2.0},
	"ash": {"n": 650, "size": Vector2(0.05, 0.045), "col": Color(0.34, 0.28, 0.30), "shape": 6, "alpha": 0.8, "spin": 2.0, "life": 9.0, "dir": Vector3(0.2, -1, 0), "v": 0.55, "turb": 0.8, "low": 0.5, "high": 8.0},
	"smoke": {"n": 46, "size": Vector2(3.4, 3.4), "col": Color(0.10, 0.07, 0.09), "shape": 4, "alpha": 0.34, "life": 9.0, "dir": Vector3.UP, "v": 0.6, "low": 0.0, "high": 1.0, "ring": true},
	"fog": {"n": 90, "size": Vector2(5.0, 2.0), "col": Color(1, 1, 1), "shape": 4, "alpha": 0.10, "life": 14.0, "dir": Vector3(1, 0, 0.3), "v": 0.35, "low": 0.3, "high": 0.9, "ring": true, "tint": true},
	"leaves": {"n": 300, "size": Vector2(0.13, 0.13), "col": Color(0.55, 0.30, 0.09), "shape": 2, "spin": 3.0, "life": 9.0, "dir": Vector3(1, -0.6, 0.2), "v": 1.1, "turb": 0.9, "low": 0.5, "high": 7.0},
	"petals": {"n": 320, "size": Vector2(0.08, 0.08), "col": Color(1.0, 0.58, 0.72), "shape": 2, "spin": 4.0, "life": 9.0, "dir": Vector3(1, -0.55, 0.2), "v": 0.9, "turb": 0.9, "low": 0.5, "high": 7.0},
	"fireflies": {"n": 140, "size": Vector2(0.07, 0.07), "col": Color(0.70, 1.0, 0.30), "shape": 0, "add": true, "power": 3.5, "life": 5.0, "dir": Vector3.UP, "v": 0.2, "turb": 1.6, "low": 0.3, "high": 2.8},
	"motes": {"n": 340, "size": Vector2(0.028, 0.028), "col": Color(1, 1, 1), "shape": 0, "add": true, "power": 1.8, "life": 8.0, "dir": Vector3.UP, "v": 0.18, "turb": 0.6, "low": 0.2, "high": 4.5, "tint": true},
	"glitter": {"n": 260, "size": Vector2(0.06, 0.06), "col": Color(1, 1, 1), "shape": 1, "add": true, "power": 3.0, "life": 2.2, "dir": Vector3.DOWN, "v": 0.3, "low": 0.5, "high": 5.0, "tint": true},
	"stars": {"n": 200, "size": Vector2(0.02, 0.22), "col": Color(1, 1, 1), "shape": 3, "add": true, "power": 2.6, "life": 4.5, "dir": Vector3.UP, "v": 1.2, "spread": 4.0, "low": 0.0, "high": 4.0, "tint": true},
	"spirits": {"n": 70, "size": Vector2(0.16, 0.30), "col": Color(1, 1, 1), "shape": 4, "add": true, "power": 1.6, "life": 7.0, "dir": Vector3.UP, "v": 0.45, "turb": 0.7, "low": 0.0, "high": 1.5, "tint": true},
	"sand": {"n": 550, "size": Vector2(0.20, 0.012), "col": Color(0.85, 0.66, 0.44), "shape": 0, "alpha": 0.45, "life": 2.5, "dir": Vector3(1, -0.04, 0.2), "v": 7.0, "spread": 6.0, "turb": 0.4, "low": 0.05, "high": 2.6},
	"wind": {"n": 80, "size": Vector2(1.4, 0.014), "col": Color(0.90, 0.95, 1.0), "shape": 0, "alpha": 0.35, "life": 1.3, "dir": Vector3(1, 0, 0.2), "v": 14.0, "spread": 2.0, "low": 0.8, "high": 6.0},
	"drips": {"n": 90, "size": Vector2(0.018, 0.16), "col": Color(0.65, 0.78, 1.0), "shape": 3, "alpha": 0.8, "life": 1.1, "dir": Vector3.DOWN, "v": 1.0, "spread": 0.0, "g": -12.0, "low": 6.0, "high": 8.0},
	"bubbles": {"n": 90, "size": Vector2(0.07, 0.07), "col": Color(0.50, 0.85, 0.55), "shape": 0, "add": true, "power": 0.7, "life": 3.0, "dir": Vector3.UP, "v": 0.35, "turb": 0.4, "low": 0.0, "high": 0.2},
	"spores": {"n": 260, "size": Vector2(0.06, 0.06), "col": Color(1.0, 0.45, 0.65), "shape": 0, "add": true, "power": 1.8, "life": 8.0, "dir": Vector3.UP, "v": 0.25, "turb": 1.3, "low": 0.0, "high": 4.0},
	"blood": {"n": 320, "size": Vector2(0.03, 0.07), "col": Color(0.85, 0.04, 0.10), "shape": 3, "alpha": 0.85, "life": 7.0, "dir": Vector3.UP, "v": 0.35, "turb": 0.5, "low": 0.0, "high": 3.0},
	"paper": {"n": 110, "size": Vector2(0.15, 0.20), "col": Color(0.78, 0.72, 0.62), "shape": 5, "spin": 2.0, "alpha": 0.95, "life": 10.0, "dir": Vector3(0.6, -0.5, 0.2), "v": 0.8, "turb": 1.0, "low": 1.0, "high": 8.0},
	"confetti": {"n": 500, "size": Vector2(0.07, 0.10), "col": Color(1, 1, 1), "shape": 6, "spin": 5.0, "life": 8.0, "dir": Vector3.DOWN, "v": 0.8, "turb": 0.6, "low": 4.0, "high": 9.0,
		"many": [Color(1.0, 0.78, 0.20), Color(0.95, 0.20, 0.45), Color(0.30, 0.70, 1.0), Color(0.95, 0.95, 0.95)]},
}

static func material(shape: int, color: Color, add: bool, power: float, alpha: float, spin := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ADD if add else MIX
	m.render_priority = -1
	m.set_shader_parameter("shape", shape)
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("power", power)
	m.set_shader_parameter("alpha", alpha)
	m.set_shader_parameter("spin", spin)
	return m

static func _fade() -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.12, 0.8, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	var t := GradientTexture1D.new()
	t.gradient = g
	return t

## a cloud of the given kind over an arena of that radius
static func make(kind: String, radius: float, tint: Color) -> GPUParticles3D:
	var k: Dictionary = KINDS[kind]
	var p := GPUParticles3D.new()
	p.name = kind
	p.amount = maxi(8, int(k.n * Settings.pick(0.3, 0.65, 1.0)))
	p.lifetime = k.life
	p.preprocess = k.life
	p.fixed_fps = 30
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-40, -8, -40), Vector3(80, 30, 80))
	var pm := ParticleProcessMaterial.new()
	var high: float = k.high
	var low: float = k.low
	if k.get("ring", false):
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		pm.emission_ring_axis = Vector3.UP
		pm.emission_ring_radius = radius + 7.0
		pm.emission_ring_inner_radius = radius - 0.5
		pm.emission_ring_height = high - low
	else:
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(radius + 4.0, (high - low) * 0.5, radius + 4.0)
	pm.direction = (k.dir as Vector3).normalized()
	pm.spread = k.get("spread", 20.0)
	pm.initial_velocity_min = float(k.v) * 0.6
	pm.initial_velocity_max = float(k.v) * 1.25
	pm.gravity = Vector3(0, k.get("g", 0.0), 0)
	if k.get("turb", 0.0) > 0.0 and Settings.values.quality > 0:
		pm.turbulence_enabled = true
		pm.turbulence_noise_strength = k.turb
		pm.turbulence_noise_scale = 3.0
		pm.turbulence_influence_min = 0.03
		pm.turbulence_influence_max = 0.12
	pm.scale_min = 0.6
	pm.scale_max = 1.35
	pm.color_ramp = _fade()
	if k.has("many"):
		var g := Gradient.new()
		g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
		g.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75])
		g.colors = PackedColorArray(k.many)
		var t := GradientTexture1D.new()
		t.gradient = g
		pm.color_initial_ramp = t
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = k.size
	var color: Color = k.col
	if k.get("tint", false):
		color = tint.lerp(Color.WHITE, 0.35)
	q.material = material(k.shape, color, k.get("add", false), k.get("power", 1.0), k.get("alpha", 1.0), k.get("spin", 0.0))
	p.draw_pass_1 = q
	p.position = Vector3(0, (high + low) * 0.5, 0)
	return p
