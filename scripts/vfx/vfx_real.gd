class_name VfxReal
extends RefCounted

const REAL_SHADER := preload("res://shaders/vfx_real.gdshader")
const QUAD := preload("res://scripts/vfx/vfx_quad.tres")

enum Profile { LIGHTNING, FIRE, WIND, WATER, POISON, SMOKE, MIST, SPARK }

class Effect extends Node3D:
	var duration: float
	var age := 0.0
	var darken := 0.0
	var parts: Array[Dictionary] = []

	func _init(lifetime: float) -> void:
		duration = maxf(0.01, lifetime)

	func step(delta: float, gust := Vector3.ZERO) -> bool:
		age += maxf(delta, 0.0)
		if age >= duration:
			hide()
			return false
		var t := age / duration
		for part in parts:
			var node: MeshInstance3D = part.node
			node.position = part.origin + part.velocity * age - Vector3.UP * float(part.gravity) * age * age * 0.5
			if part.airborne:
				node.position += gust * age
			node.scale = part.size * lerpf(1.0, part.growth, t)
			var material: ShaderMaterial = node.material_override
			material.set_shader_parameter(&"progress", t)
		return true

	func attach(mesh: Mesh, material: ShaderMaterial, origin := Vector3.ZERO, size := Vector3.ONE,
			velocity := Vector3.ZERO, growth := 1.0, gravity := 0.0, airborne := false) -> MeshInstance3D:
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.position = origin
		node.scale = size
		add_child(node)
		parts.append({"node": node, "origin": origin, "size": size, "velocity": velocity, "growth": growth,
			"gravity": gravity, "airborne": airborne})
		return node


static func material_for(profile: Profile, tint: Color, hot: Color, billboard: bool, seed: int) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = REAL_SHADER
	material.set_shader_parameter(&"profile", profile)
	material.set_shader_parameter(&"tint", tint)
	material.set_shader_parameter(&"core", hot)
	material.set_shader_parameter(&"billboard", billboard)
	material.set_shader_parameter(&"seed", float(seed % 199))
	material.render_priority = 13 if profile in [Profile.LIGHTNING, Profile.SPARK] else 9
	return material


static func lightning(effect: Effect, from: Vector3, to: Vector3, tint: Color, width: float, seed: int) -> void:
	var axis := to - from
	if axis.length_squared() < 0.000001:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var direction := axis.normalized()
	var side := direction.cross(Vector3.UP if absf(direction.y) < 0.95 else Vector3.RIGHT).normalized()
	var normal := direction.cross(side)
	var points := PackedVector3Array()
	var length := axis.length()
	for i in range(13):
		var t := float(i) / 12.0
		var jitter := side * rng.randf_range(-1.0, 1.0) + normal * rng.randf_range(-1.0, 1.0)
		points.append(from.lerp(to, t) + jitter * length * 0.085 * sin(t * PI))
	var strokes := ImmediateMesh.new()
	strokes.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, points.size()):
		stroke_segment(strokes, points[i - 1], points[i], width)
		if i in [3, 5, 8, 10]:
			var branch_side := (side * rng.randf_range(-1, 1) + normal * rng.randf_range(-1, 1)).normalized()
			var a := points[i]
			for j in range(1, 5):
				var b := points[i] + (branch_side * (0.65 + j * 0.1) + direction) * j * length * 0.044
				stroke_segment(strokes, a, b, width * (0.67 - j * 0.10))
				a = b
	strokes.surface_end()
	effect.attach(strokes, material_for(Profile.LIGHTNING, tint, Color("#f1f6ff"), false, seed))


static func stroke_segment(mesh: ImmediateMesh, a: Vector3, b: Vector3, width: float) -> void:
	var along := (b - a).normalized()
	var side := along.cross(Vector3.UP if absf(along.y) < 0.95 else Vector3.RIGHT).normalized()
	for normal in [side, along.cross(side)]:
		var edge: Vector3 = normal * width
		var vertices := [a - edge, a + edge, b + edge, a - edge, b + edge, b - edge]
		var uvs := [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.DOWN]
		for i in vertices.size():
			mesh.surface_set_uv(uvs[i])
			mesh.surface_add_vertex(vertices[i])


static func plume(effect: Effect, profile: Profile, center: Vector3, direction: Vector3, tint: Color,
		size: float, seed: int, count := 6) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var hot := Color("#fff3bf") if profile == Profile.FIRE else tint.lerp(Color.WHITE, 0.72)
	var floating := profile in [Profile.SMOKE, Profile.MIST, Profile.POISON]
	for i in count:
		var spread := Vector3(rng.randf_range(-0.48, 0.48), rng.randf_range(-0.26, 0.26), rng.randf_range(-0.48, 0.48))
		var origin := center + spread * size
		var scale := size * rng.randf_range(0.45, 0.95)
		var dims := Vector3(scale, scale * (1.65 if profile == Profile.FIRE else 1.0), scale)
		effect.attach(QUAD, material_for(profile, tint, hot, true, seed + i * 17), origin, dims,
			direction + spread * 0.7, 1.65 if floating else 1.18, 0.0, floating)


static func sparks(effect: Effect, center: Vector3, tint: Color, hot: Color, seed: int, count: int, speed: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for i in count:
		var velocity := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.35, 1), rng.randf_range(-1, 1))
		var width := rng.randf_range(0.065, 0.16)
		effect.attach(QUAD, material_for(Profile.SPARK, tint, hot, true, seed + i), center,
			Vector3(width, width * 1.5, width), velocity * speed, 0.35, 12.0)
