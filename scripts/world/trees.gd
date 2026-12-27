extends RefCounted

const Data = preload("res://scripts/world/structures_data.gd")
const Land = preload("res://scripts/world/land.gd")
const Props = preload("res://scripts/world/props.gd")
const TerrainNoise = preload("res://scripts/world/noise.gd")
const CELL_SIZE = Land.CHUNK * Land.STEP
const WOODS := "res://assets/generated/wild/woods.glb"
const GRASS_SHADER := preload("res://shaders/wild_grass.gdshader")

static var _cells: Dictionary = {}
static var _wood_meshes: Dictionary = {}


static func in_chunk(cell: Vector2i) -> Array:
	if _cells.is_empty():
		for tree: Array in Data.WOODS:
			var key := Vector2i(floori((tree[0] + Land.HALF) / CELL_SIZE), floori((tree[1] + Land.HALF) / CELL_SIZE))
			if not _cells.has(key):
				_cells[key] = []
			_cells[key].append(tree)
	return _cells.get(cell, [])


static func batch(group: Node3D, mesh: Mesh, transforms: Array, color: Color, texture := "", material: Material = null) -> void:
	if transforms.is_empty():
		return
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.mesh = mesh
	copies.instance_count = transforms.size()
	for i in transforms.size():
		copies.set_instance_transform(i, transforms[i])
	var draw := MultiMeshInstance3D.new()
	draw.multimesh = copies
	draw.material_override = material if material != null else (Props.material(color) if texture.is_empty() else Props.surface(texture, color))
	group.add_child(draw)


static func _blades() -> ArrayMesh:
	var blades := SurfaceTool.new()
	blades.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 9:
		var angle := i * 2.39996
		var origin := Vector3(sin(angle), 0, cos(angle)) * (0.05 + sqrt(i / 9.0) * 0.24)
		var height := 0.46 + (i * 7 % 9) * 0.075
		var length := height * (0.22 + (i * 5 % 7) * 0.075)
		var turn := angle + (i % 4 - 1.5) * 0.5
		var lean := Vector3(sin(turn), 0, cos(turn)) * length
		var width := Vector3(cos(turn), 0, -sin(turn)) * (0.017 + (i % 3) * 0.004)
		var shoulder := origin + lean * 0.35 + Vector3.UP * height * 0.66
		var points := [origin - width, origin + width, shoulder - width * 0.72,
			shoulder + width * 0.72, origin + lean + Vector3.UP * (height * 0.93 - length * 0.12)]
		for k: int in [0, 1, 2, 1, 3, 2, 2, 3, 4]:
			blades.set_normal(Vector3.UP)
			blades.set_color(Color.WHITE.darkened(0.43 * (1.0 - float(k) / 4.0)))
			blades.add_vertex(points[k])
	return blades.commit()


static func grass(group: Node3D, eye: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var blades := _blades()
	_plant_grass(group, blades, rng, eye - Vector2.ONE * 34.0, 68.0, 11000, 0.8)
	_plant_grass(group, blades, rng, eye - Vector2.ONE * 15.0, 30.0, 8000, 0.42)


static func _plant_grass(group: Node3D, blades: Mesh, rng: RandomNumberGenerator, start: Vector2,
		span: float, count: int, tall: float) -> void:
	var placements := []
	for i in count:
		var local := Vector2(rng.randf(), rng.randf()) * span
		var edge := TerrainNoise.smooth(span * 0.5, span * 0.36, local.distance_to(Vector2.ONE * span * 0.5))
		if edge <= 0.0:
			continue
		var at := start + local
		var y := Land.ground(at.x, at.y)
		if y < Land.WATER + 1.0 or Land.in_pass(at.x, at.y, 3.0):
			continue
		var road := Land.road(at.x, at.y)
		var flat := TerrainNoise.smooth(0.76, 0.88, Land.normal(at.x, at.y).y)
		var density := 0.35 + 0.65 * TerrainNoise.smooth(0.34, 0.55, Land.fbm(at.x * 0.02 + 3, at.y * 0.02) * 0.7
			+ Land.vn(at.x * 0.09, at.y * 0.09) * 0.3)
		var snow := maxf(Land.cold(at.x, at.y), TerrainNoise.smooth(92, 128, y))
		if rng.randf() * 0.92 > density * flat * edge * TerrainNoise.smooth(0.2, 2.6, road.d - road.w) * TerrainNoise.smooth(0.62, 0.30, snow):
			continue
		var width := rng.randf_range(0.6, 1.3)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled_local(Vector3(width, tall * rng.randf_range(0.55, 1.35), width))
		placements.append(Transform3D(basis, Vector3(at.x, y, at.y)))
	batch(group, blades, placements, Color("#68774b"))
	if not placements.is_empty():
		var grass_draw := group.get_child(-1) as MultiMeshInstance3D
		var finish := ShaderMaterial.new()
		finish.shader = GRASS_SHADER
		grass_draw.material_override = finish
		grass_draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func build(cell: Vector2i, local_origin: Vector2, eye: Vector2, material: ShaderMaterial) -> Node3D:
	var group := Node3D.new()
	group.name = "Bosque"
	var grove := in_chunk(cell)
	if grove.is_empty():
		return group
	if _wood_meshes.is_empty() and ResourceLoader.exists(WOODS, "PackedScene"):
		var source := (load(WOODS) as PackedScene).instantiate()
		for draw: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
			_wood_meshes[draw.name] = draw.mesh
		source.free()
	var stands := {}
	var body := StaticBody3D.new()
	group.add_child(body)
	for tree: Array in grove:
		var point := Vector2(tree[0], tree[1])
		var at := Vector3(point.x - local_origin.x, Land.ground(point.x, point.y) - 0.15, point.y - local_origin.y)
		var dimensions := Vector3(tree[4], tree[4] * (0.9 + tree[6] * 0.05), tree[4])
		var orient := Basis(Vector3.UP, tree[6]).scaled_local(dimensions)
		var key := "wood_%d_%d_%d" % [tree[3], tree[5], int(point.distance_to(eye) >= 62.0)]
		if _wood_meshes.has(key):
			if not stands.has(key):
				stands[key] = []
			stands[key].append(Transform3D(orient, at))
		var shape := CylinderShape3D.new()
		shape.radius = tree[7]
		shape.height = 9.0
		Props.shape(body, shape, at + Vector3.UP * 4.65)
	for key: String in stands:
		batch(group, _wood_meshes[key], stands[key], Color.WHITE, "", material)
	return group
