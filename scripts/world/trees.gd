extends RefCounted

const Data = preload("res://scripts/world/structures_data.gd")
const Land = preload("res://scripts/world/land.gd")
const Props = preload("res://scripts/world/props.gd")
const COLORS = [Color("#34493c"), Color("#849394"), Color("#564b48"), Color("#aa812f")]
const CELL_SIZE = Land.CHUNK * Land.STEP

static var _cells: Dictionary = {}


static func in_chunk(cell: Vector2i) -> Array:
	if _cells.is_empty():
		for tree: Array in Data.WOODS:
			var key := Vector2i(floori((tree[0] + Land.HALF) / CELL_SIZE), floori((tree[1] + Land.HALF) / CELL_SIZE))
			if not _cells.has(key):
				_cells[key] = []
			_cells[key].append(tree)
	return _cells.get(cell, [])


static func batch(group: Node3D, mesh: Mesh, transforms: Array, color: Color) -> void:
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
	draw.material_override = Props.material(color)
	group.add_child(draw)


static func build(cell: Vector2i, local_origin: Vector2) -> Node3D:
	var group := Node3D.new()
	group.name = "Bosque"
	var grove := in_chunk(cell)
	if grove.is_empty():
		return group
	var trunks := []
	var crowns := [[], [], [], []]
	var body := StaticBody3D.new()
	group.add_child(body)
	for tree: Array in grove:
		var at := Vector3(tree[0] - local_origin.x, Land.ground(tree[0], tree[1]), tree[1] - local_origin.y)
		var dimensions := Vector3(tree[4], tree[4] * (0.9 + tree[6] * 0.05), tree[4])
		var orient := Basis(Vector3.UP, tree[6]).scaled_local(dimensions)
		trunks.append(Transform3D(orient, at + Vector3.UP * 3.1 * dimensions.y))
		var kind: int = tree[3]
		match kind:
			0, 1:
				for i in 3:
					var taper := 1.0 - 0.22 * i
					crowns[kind].append(Transform3D(orient.scaled_local(Vector3(taper, 1, taper)),
						at + Vector3.UP * (3.7 + i * 1.85) * dimensions.y))
			2:
				for s in [-1, 1]:
					crowns[2].append(Transform3D(orient.rotated(Vector3.FORWARD, s * 0.55),
						at + orient * Vector3(s * 0.9, 5.2, 0)))
			3:
				crowns[3].append(Transform3D(orient, at + Vector3.UP * 6.0 * dimensions.y))
		var shape := CylinderShape3D.new()
		shape.radius = tree[7]
		shape.height = 9.0
		Props.shape(body, shape, at + Vector3.UP * 4.5)
	var trunk := CylinderMesh.new()
	trunk.height = 6.3
	trunk.bottom_radius = 0.35
	trunk.top_radius = 0.12
	trunk.radial_segments = 6
	batch(group, trunk, trunks, Color("#493c32"))
	var needle := CylinderMesh.new()
	needle.height = 4.8
	needle.top_radius = 0
	needle.bottom_radius = 2.15
	needle.radial_segments = 8
	batch(group, needle, crowns[0], COLORS[0])
	batch(group, needle, crowns[1], COLORS[1])
	var twig := CylinderMesh.new()
	twig.height = 3.7
	twig.bottom_radius = 0.18
	twig.top_radius = 0.05
	twig.radial_segments = 5
	batch(group, twig, crowns[2], COLORS[2])
	var leaf := SphereMesh.new()
	leaf.radius = 3.3
	leaf.height = 4.1
	leaf.radial_segments = 9
	leaf.rings = 5
	batch(group, leaf, crowns[3], COLORS[3])
	return group
