class_name ArenaReact
extends Node3D
# the floor answers a heavy blow: cracks, a ring of dust and whatever the ground is made of flying up.
# Only dark and pale colours, short lived, so it is never taken for a warning.

const IMPACT := preload("res://shaders/stage_impact.gdshader")
const MAX := 5
## dust colour, then pieces: shape, colour, additive, size, speed, gravity, amount
const KINDS := {
	"dust": {"dust": Color(0.48, 0.42, 0.40), "shape": 6, "col": Color(0.20, 0.16, 0.20), "size": Vector2(0.12, 0.10), "v": 5.0, "g": -14.0, "n": 34},
	"snow": {"dust": Color(0.82, 0.88, 1.0), "shape": 1, "col": Color(0.95, 0.97, 1.0), "size": Vector2(0.14, 0.14), "v": 4.5, "g": -7.0, "n": 70},
	"water": {"dust": Color(0.60, 0.74, 0.88), "shape": 3, "col": Color(0.75, 0.88, 1.0), "size": Vector2(0.035, 0.22), "v": 6.5, "g": -15.0, "n": 80},
	"ember": {"dust": Color(0.30, 0.22, 0.22), "shape": 0, "col": Color(1.0, 0.55, 0.14), "add": true, "size": Vector2(0.07, 0.09), "v": 6.0, "g": -6.0, "n": 60},
	"leaf": {"dust": Color(0.40, 0.36, 0.28), "shape": 2, "col": Color(0.42, 0.38, 0.12), "size": Vector2(0.17, 0.17), "v": 4.5, "g": -4.0, "n": 46},
	"spark": {"dust": Color(0.45, 0.45, 0.62), "shape": 0, "col": Color(0.70, 0.82, 1.0), "add": true, "size": Vector2(0.04, 0.12), "v": 7.5, "g": -10.0, "n": 55},
	"shard": {"dust": Color(0.66, 0.82, 0.95), "shape": 6, "col": Color(0.70, 0.92, 1.0), "size": Vector2(0.09, 0.18), "v": 6.0, "g": -13.0, "n": 46},
	"flesh": {"dust": Color(0.30, 0.10, 0.20), "shape": 0, "col": Color(0.30, 0.01, 0.07), "size": Vector2(0.10, 0.10), "v": 5.0, "g": -12.0, "n": 50},
}

var kind := "dust"
var live: Array = []   # [node, material of the decal, age]
var rng := RandomNumberGenerator.new()

func _burst(at: Vector3, amount: int, size: Vector2, mat: Material, v: float, g: float, life: float, spread: float, ring: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = maxi(4, int(amount * Settings.pick(0.4, 0.7, 1.0)))
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.96
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-8, -2, -8), Vector3(16, 10, 16))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = ring
	pm.emission_ring_inner_radius = ring * 0.4
	pm.emission_ring_height = 0.05
	pm.direction = Vector3.UP
	pm.spread = spread
	pm.initial_velocity_min = v * 0.35
	pm.initial_velocity_max = v
	pm.gravity = Vector3(0, g, 0)
	pm.damping_min = 0.5
	pm.damping_max = 2.0
	pm.scale_min = 0.5
	pm.scale_max = 1.5
	pm.color_ramp = ArenaWeather._fade()
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = size
	q.material = mat
	p.draw_pass_1 = q
	p.position = at
	return p

func strike(at: Vector3, power: float) -> void:
	while live.size() >= MAX:
		live.pop_front()[0].queue_free()
	var k: Dictionary = KINDS.get(kind, KINDS.dust)
	var node := Node3D.new()
	add_child(node)
	node.position = Vector3(at.x, 0.025 + rng.randf() * 0.008, at.z)
	var m := ShaderMaterial.new()
	m.shader = IMPACT
	m.render_priority = -2  # under the warning circles
	m.set_shader_parameter("dust", k.dust)
	m.set_shader_parameter("tint", (k.dust as Color).lerp(Color.WHITE, 0.4))
	m.set_shader_parameter("seed", rng.randf() * 50.0)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * (2.6 + 3.2 * power)
	var decal := MeshInstance3D.new()
	decal.mesh = plane
	decal.material_override = m
	decal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	decal.rotation.y = rng.randf() * TAU
	node.add_child(decal)
	var bits := _burst(Vector3(0, 0.1, 0), int(k.n * power), k.size,
		ArenaWeather.material(k.shape, k.col, k.get("add", false), 3.5 if k.get("add", false) else 1.0, 1.0, 5.0),
		float(k.v) * (0.7 + 0.3 * power), k.g, 1.1, 55.0, 0.6 * power + 0.2)
	node.add_child(bits)
	var puffs := _burst(Vector3(0, 0.25, 0), int(18 * power), Vector2(1.1, 0.8),
		ArenaWeather.material(4, k.dust, false, 1.0, 0.34), 1.8, 0.2, 0.9, 85.0, 1.0 * power + 0.3)
	node.add_child(puffs)
	bits.restart()
	puffs.restart()
	live.append([node, m, 0.0])

func _process(dt: float) -> void:
	for e in live.duplicate():
		e[2] += dt
		e[1].set_shader_parameter("age", e[2])
		e[1].set_shader_parameter("fade", 1.0 - smoothstep(1.3, 2.6, e[2]))
		if e[2] > 2.6:
			e[0].queue_free()
			live.erase(e)
