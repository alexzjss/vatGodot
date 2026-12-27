extends RefCounted

static var _materials: Dictionary = {}
static var _surfaces: Dictionary = {}


static func surface(texture: String, color := Color.WHITE, vertex_colors := false) -> StandardMaterial3D:
	var key := [texture, color, vertex_colors]
	if not _surfaces.has(key):
		var finish := StandardMaterial3D.new()
		finish.albedo_color = color
		finish.vertex_color_use_as_albedo = vertex_colors
		finish.roughness = 0.94
		var path := "res://assets/generated/world/tex/%s" % texture
		if ResourceLoader.exists(path + ".webp", "Texture2D"):
			finish.albedo_texture = load(path + ".webp")
			finish.uv1_triplanar = true
			finish.uv1_world_triplanar = true
			finish.uv1_scale = Vector3.ONE * 0.32
			if ResourceLoader.exists(path + "_n.webp", "Texture2D"):
				finish.normal_enabled = true
				finish.normal_texture = load(path + "_n.webp")
				finish.normal_scale = 0.55
		_surfaces[key] = finish
	return _surfaces[key]


static func material(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var finish := StandardMaterial3D.new()
		finish.albedo_color = color
		finish.roughness = 0.9
		if color.a < 1.0:
			finish.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			finish.cull_mode = BaseMaterial3D.CULL_DISABLED
		_materials[color] = finish
	return _materials[color]


static func mesh(parent: Node3D, geometry: Mesh, at: Vector3, color: Color, yaw: float = 0.0) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = geometry
	instance.position = at
	instance.rotation.y = yaw
	instance.material_override = material(color)
	parent.add_child(instance)
	return instance


static func shape(parent: Node3D, collider: Shape3D, at: Vector3 = Vector3.ZERO, yaw: float = 0.0) -> CollisionShape3D:
	var instance := CollisionShape3D.new()
	instance.shape = collider
	instance.position = at
	instance.rotation.y = yaw
	parent.add_child(instance)
	return instance


static func box(parent: Node3D, size: Vector3, at: Vector3, color: Color, yaw: float = 0.0, body: StaticBody3D = null) -> MeshInstance3D:
	var block := BoxMesh.new()
	block.size = size
	if body:
		var collider := BoxShape3D.new()
		collider.size = size
		shape(body, collider, at, yaw)
	return mesh(parent, block, at, color, yaw)


static func cylinder(parent: Node3D, top: float, bottom: float, height: float, at: Vector3, color: Color, sides: int = 12, yaw: float = 0.0) -> MeshInstance3D:
	var radial := CylinderMesh.new()
	radial.top_radius = top
	radial.bottom_radius = bottom
	radial.height = height
	radial.radial_segments = sides
	return mesh(parent, radial, at, color, yaw)


static func polygon(parent: Node3D, points: Array, y: float, color: Color, body: StaticBody3D = null, underside: bool = false) -> MeshInstance3D:
	var vertices := PackedVector3Array()
	var flat := PackedVector2Array()
	for p: Array in points:
		vertices.append(Vector3(p[0], y, p[1]))
		flat.append(Vector2(p[0], p[1]))
	var indices := Geometry2D.triangulate_polygon(flat)
	if underside:
		for i in range(0, indices.size(), 3):
			var b := indices[i + 1]
			indices[i + 1] = indices[i + 2]
			indices[i + 2] = b
	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	normals.fill(Vector3.DOWN if underside else Vector3.UP)
	var geometry := triangles(vertices, indices, normals)
	if body:
		shape(body, geometry.create_trimesh_shape())
	return mesh(parent, geometry, Vector3.ZERO, color)


static func triangles(vertices: PackedVector3Array, indices: PackedInt32Array, normals: PackedVector3Array = PackedVector3Array()) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	if not normals.is_empty():
		arrays[Mesh.ARRAY_NORMAL] = normals
	var geometry := ArrayMesh.new()
	geometry.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return geometry


static func solid(parent: Node3D, body: StaticBody3D, data: Dictionary, base: float, color: Color) -> void:
	var height := maxf(0.1, data.top - base)
	var at := Vector3(data.x, base + height * 0.5, data.z)
	if data.has("r"):
		cylinder(parent, data.r, data.r, height, at, color)
		if body:
			var post := CylinderShape3D.new()
			post.height = height
			post.radius = data.r
			shape(body, post, at)
	else:
		box(parent, Vector3(data.hw * 2, height, data.hd * 2), at, color, atan2(data.get("s", 0), data.get("c", 1)), body)
