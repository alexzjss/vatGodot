class_name VfxFormas
extends RefCounted


static func slash(effect: VfxReal.Effect, origin: Vector3, direction: Vector3, width: float, tint: Color) -> void:
	var axis := horizontal(direction)
	var side := axis.cross(Vector3.UP)
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(28):
		var a := float(i) / 28.0
		var b := float(i + 1) / 28.0
		var pa := (axis * cos((a - 0.5) * 2.9) + side * sin((a - 0.5) * 2.9)) * width
		var pb := (axis * cos((b - 0.5) * 2.9) + side * sin((b - 0.5) * 2.9)) * width
		pa.y = (a - 0.5) * width * 0.58
		pb.y = (b - 0.5) * width * 0.58
		var points := [pa * 0.62, pa, pb, pa * 0.62, pb, pb * 0.62]
		var uv := [Vector2(a, 0), Vector2(a, 1), Vector2(b, 1), Vector2(a, 0), Vector2(b, 1), Vector2(b, 0)]
		for j in points.size():
			mesh.surface_set_uv(uv[j])
			mesh.surface_add_vertex(points[j])
	mesh.surface_end()
	effect.attach(mesh, VfxTinta.brush(VfxTinta.Profile.SLASH, tint), origin, Vector3.ONE, direction * 0.5, 1.25)


static func disk(effect: VfxReal.Effect, profile: VfxTinta.Profile, origin: Vector3, size: float, tint: Color,
		growth := 1.0) -> MeshInstance3D:
	var node := card(effect, profile, origin, Vector2.ONE * size, tint, Vector3.ZERO, growth)
	node.rotation.x = -PI / 2.0
	return node


static func card(effect: VfxReal.Effect, profile: VfxTinta.Profile, origin: Vector3, size: Vector2, tint: Color,
		velocity := Vector3.ZERO, growth := 1.0) -> MeshInstance3D:
	return effect.attach(VfxReal.QUAD, VfxTinta.brush(profile, tint), origin,
		Vector3(size.x, size.y, size.x), velocity, growth)


static func beam(effect: VfxReal.Effect, from: Vector3, to: Vector3, width: float, tint: Color) -> void:
	var axis := to - from
	if axis.length_squared() < 0.000001:
		return
	var up := axis.normalized()
	var side := up.cross(Vector3.UP if absf(up.y) < 0.95 else Vector3.RIGHT).normalized()
	for cross in [side, up.cross(side)]:
		var node := card(effect, VfxTinta.Profile.BEAM, (from + to) * 0.5, Vector2(width, axis.length()), tint)
		node.basis = Basis(cross, up, cross.cross(up)).scaled_local(node.scale)


static func pillar(effect: VfxReal.Effect, origin: Vector3, width: float, height: float, tint: Color) -> void:
	for i in range(3):
		var node := card(effect, VfxTinta.Profile.BEAM, origin + Vector3.UP * height * 0.5, Vector2(width, height), tint)
		node.rotation.y = PI * i / 3.0


static func hex_shield(effect: VfxReal.Effect, origin: Vector3, size: float, tint: Color, seed: int) -> void:
	var borders := ImmediateMesh.new()
	borders.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(-1, 2):
		for column in range(-1, 2):
			var center := origin + Vector3(float(column) * 0.6 + float(row & 1) * 0.3, float(row) * 0.53, 0) * size
			center.z -= center.length_squared() * 0.19
			for i in 6:
				var a := float(i) * TAU / 6.0 + PI / 6.0
				var b := a + TAU / 6.0
				VfxReal.stroke_segment(borders, center + Vector3(cos(a), sin(a), 0) * size * 0.34,
					center + Vector3(cos(b), sin(b), 0) * size * 0.34, size * 0.025)
	borders.surface_end()
	effect.attach(borders, VfxReal.material_for(VfxReal.Profile.LIGHTNING, tint, tint.lerp(Color.WHITE, 0.45), false, seed))


static func shards(effect: VfxReal.Effect, origin: Vector3, size: float, tint: Color, seed: int, scatter: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for i in (15 if scatter else 7):
		var piece := ImmediateMesh.new()
		piece.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		piece.surface_set_uv(Vector2(0.0, 0.15))
		piece.surface_add_vertex(Vector3(-0.5, -0.4, 0))
		piece.surface_set_uv(Vector2(0.55, 1))
		piece.surface_add_vertex(Vector3(rng.randf_range(-0.2, 0.2), 0.6, 0))
		piece.surface_set_uv(Vector2(1, 0.25))
		piece.surface_add_vertex(Vector3(0.5, -0.35, 0))
		piece.surface_end()
		var offset := Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.3, 0.6), rng.randf_range(-0.4, 0.4))
		var material := VfxReal.material_for(VfxReal.Profile.WATER, tint, tint.lerp(Color.WHITE, 0.65), false, seed + i)
		var node := effect.attach(piece, material, origin + offset * size, Vector3.ONE * size * rng.randf_range(0.23, 0.48),
			offset * (4.0 if scatter else 0.5), 0.7, 5.0 if scatter else 0.0)
		node.rotation = offset * TAU


static func horizontal(direction: Vector3) -> Vector3:
	var flat := Vector3(direction.x, 0.0, direction.z)
	return Vector3.FORWARD if flat.is_zero_approx() else flat.normalized()
