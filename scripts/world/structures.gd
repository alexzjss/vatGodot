extends "res://scripts/world/structures_data.gd"

const Props = preload("res://scripts/world/props.gd")
const Land = preload("res://scripts/world/land.gd")
const Globe = preload("res://scripts/world/globe.gd")
const Great = preload("res://scripts/world/great.gd")
const Trees = preload("res://scripts/world/trees.gd")
const Weather = preload("res://scripts/world/sky.gd")
const South = preload("res://scripts/world/south.gd")
const Dungeons = preload("res://scripts/world/dungeons.gd")
const Rooms = preload("res://scripts/world/rooms.gd")
const TerrainNoise = preload("res://scripts/world/noise.gd")
const SPAN = Land.CHUNK * Land.STEP
const LANDMARKS := "res://assets/generated/wild/landmarks.glb"
const EARTH := {"heath": Color("#63753f"), "dry": Color("#988a48"), "wood": Color("#3f5234"),
	"farm": Color("#8c7640"), "castle": Color("#4a4c58"), "city": Color("#62564e"),
	"ring": Color("#868450"), "gold": Color("#bc9a3a"), "ash": Color("#57545c"),
	"green": Color("#5c7034"), "lime": Color("#7d8a3a"), "rift": Color("#372a4a"), "bed": Color("#3d4c48")}


static func chunk_at(x: float, z: float) -> Vector2i:
	return Vector2i(floori((x + Land.HALF) / SPAN), floori((z + Land.HALF) / SPAN))


static func _near(point: Vector2, id: String, inner: float, outer: float) -> float:
	var place: Dictionary = Land.PLACE[id]
	return TerrainNoise.smooth(outer, inner, point.distance_to(Vector2(place.x, place.z)))


static func _earth(point: Vector2) -> Color:
	var x := point.x
	var z := point.y
	var n := Land.fbm(x * 0.02 + 3.0, z * 0.02)
	var wood := Land.wood(x, z)
	var color: Color = EARTH.heath.lerp(EARTH.dry, TerrainNoise.smooth(0.42, 0.62, n)).lerp(EARTH.wood, wood * 0.8)
	color = color.lerp(EARTH.farm, _near(point, "farm", 70, 110))
	color = color.lerp(EARTH.castle, _near(point, "castle", 60, 120))
	color = color.lerp(EARTH.city, _near(point, "city", 74, 104))
	color = color.lerp(EARTH.ring, _near(point, "tree", 150, 190) * 0.8)
	color = color.lerp(EARTH.gold, _near(point, "tree", 88, 112))
	color = color.lerp(EARTH.ash, _near(point, "start", 18, 40) * 0.7)
	if z > Land.SOUTH - 40:
		var south: Color = EARTH.green.lerp(EARTH.lime, TerrainNoise.smooth(0.4, 0.66, n)).lerp(EARTH.wood, wood * 0.75)
		color = color.lerp(south, TerrainNoise.smooth(Land.SOUTH - 40, Land.SOUTH + 60, z))
		color = color.lerp(EARTH.rift, TerrainNoise.smooth(-22, 8, Land.beyond(x, z))).lerp(EARTH.bed, Land.wet(x, z))
	return color.lerp(EARTH.ash, 0.85) if Land.in_pass(x, z, 3) else color


static func _triangle_grid(heights: PackedFloat32Array, at: Vector2) -> ArrayMesh:
	var w := Land.CHUNK + 1
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var rock := Color("#a19b8b")
	var snow := Color("#aeb2ae")
	var sand := Color("#998b6c")
	vertices.resize(w * w)
	normals.resize(w * w)
	colors.resize(w * w)
	for j in w:
		for i in w:
			var k := j * w + i
			var h := heights[k]
			var x := i * Land.STEP
			var z := j * Land.STEP
			vertices[k] = Vector3(x, h, z)
			var normal: Vector3
			if i > 0 and i < Land.CHUNK and j > 0 and j < Land.CHUNK:
				normal = Vector3(heights[k - 1] - heights[k + 1], 2 * Land.STEP, heights[k - w] - heights[k + w]).normalized()
			else:
				normal = Land.normal(at.x + x, at.y + z)
			normals[k] = normal
			var color := _earth(at + Vector2(x, z)).lerp(rock, smoothstep(0.1, 0.65, 1.0 - normal.y))
			color = color.lerp(snow, smoothstep(85.0, 120.0, h) * 0.8)
			colors[k] = color.lerp(sand, 1.0 - smoothstep(Land.WATER - 2, Land.WATER + 3, h))
			if Land.covered(at.x + x, at.y + z):
				colors[k] = Color("#918270")
			if i < Land.CHUNK and j < Land.CHUNK:
				indices.append_array([k, k + 1, k + w, k + 1, k + w + 1, k + w])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var geometry := ArrayMesh.new()
	geometry.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return geometry


static func chunk(cell: Vector2i, vegetation: bool = true, eye := Vector2.ZERO, foliage: ShaderMaterial = null) -> Node3D:
	var group := Node3D.new()
	group.name = "Terreno_%d_%d" % [cell.x, cell.y]
	var corner := Vector2(cell) * SPAN - Vector2.ONE * Land.HALF
	group.position = Vector3(corner.x, 0, corner.y)
	var surface := _triangle_grid(Land.piece(cell.x, cell.y), corner)
	var draw := MeshInstance3D.new()
	draw.name = "Malha"
	draw.mesh = surface
	draw.material_override = Props.surface("grass", Color.WHITE, true)
	group.add_child(draw)
	var body := StaticBody3D.new()
	body.name = "Chao"
	group.add_child(body)
	# Uma única malha triangular garante a mesma diagonal usada por Land.ground().
	Props.shape(body, surface.create_trimesh_shape())
	if vegetation:
		group.add_child(Trees.build(cell, corner, eye, foliage))
	if Globe.outside(corner.x + SPAN * 0.5, corner.y + SPAN * 0.5):
		var sea := PlaneMesh.new()
		sea.size = Vector2.ONE * SPAN
		Props.mesh(group, sea, Vector3(SPAN * 0.5, Land.WATER, SPAN * 0.5), Color(0.18, 0.35, 0.38, 0.72))
	return group


static func _water() -> MeshInstance3D:
	var surface := South.water_surface()
	var water := MeshInstance3D.new()
	water.name = "RiosELagos"
	var normals := PackedVector3Array()
	normals.resize(surface.vertices.size())
	normals.fill(Vector3.UP)
	water.mesh = Props.triangles(surface.vertices, surface.indices, normals)
	water.material_override = Props.material(Color(0.27, 0.39, 0.35, 0.74))
	return water


static func _passage_roof(group: Node3D, cells: Dictionary) -> void:
	if not cells.has(chunk_at(0, 420)):
		return
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	var heights := Land.crest()
	for j in range(floori((350 + Land.HALF) / Land.STEP) - 1, ceili((490 + Land.HALF) / Land.STEP) + 1):
		for i in range(floori((-60 + Land.HALF) / Land.STEP) - 1, ceili((60 + Land.HALF) / Land.STEP) + 1):
			if not Land.roofed(i, j):
				continue
			var start := vertices.size()
			for d: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]:
				var k := (j + d.y) * (Land.N + 1) + i + d.x
				vertices.append(Vector3((i + d.x) * Land.STEP - Land.HALF, heights[k], (j + d.y) * Land.STEP - Land.HALF))
			indices.append_array([start, start + 1, start + 2, start + 1, start + 3, start + 2])
	if not vertices.is_empty():
		var normals := PackedVector3Array()
		normals.resize(vertices.size())
		normals.fill(Vector3.DOWN)
		var roof := Props.triangles(vertices, indices, normals)
		var cover := Props.mesh(group, roof, Vector3.ZERO, Color("#69615a"))
		cover.name = "TetoDaPassagem"
		var body := StaticBody3D.new()
		group.add_child(body)
		var shape := roof.create_trimesh_shape()
		shape.backface_collision = true
		Props.shape(body, shape)


static func _rocks(group: Node3D, body: StaticBody3D, cells: Dictionary) -> void:
	var geometry := SphereMesh.new()
	geometry.radial_segments = 6
	geometry.rings = 3
	var parts := [[], [], [], [], [], []]
	for stone: Array in BOULDERS:
		if cells.has(chunk_at(stone[0], stone[2])):
			var basis := Basis(Quaternion(stone[3], stone[4], stone[5], stone[6])).scaled_local(Vector3(stone[7], stone[8], stone[9]))
			parts[stone[10]].append(Transform3D(basis, Vector3(stone[0], stone[1], stone[2])))
	for i in parts.size():
		var color := Color("#706e69") if i < 3 else Color("#9babb4")
		Trees.batch(group, geometry, parts[i], color, "rock")
	for rock: Dictionary in BOULDER_SOLIDS:
		if cells.has(chunk_at(rock.x, rock.z)):
			var base := Land.ground(rock.x, rock.z)
			var cylinder := CylinderShape3D.new()
			cylinder.radius = rock.r
			cylinder.height = maxf(0.1, rock.top - base)
			Props.shape(body, cylinder, Vector3(rock.x, base + cylinder.height * 0.5, rock.z))


static func _portal(group: Node3D, id: String, at: Vector2, color: Color) -> void:
	var threshold := Node3D.new()
	threshold.name = id
	threshold.position = Vector3(at.x, Land.floor(at.x, at.y), at.y)
	threshold.set_meta("destination", id)
	group.add_child(threshold)
	for side in [-1, 1]:
		Props.box(threshold, Vector3(0.42, 2.8, 0.68), Vector3(side * 1.3, 1.4, 0), color)
	Props.box(threshold, Vector3(3.1, 0.42, 0.8), Vector3(0, 2.75, 0), color)


static func _scenery(group: Node3D, cells: Dictionary, include_land_water: bool, materials: ArtMaterials, foliage: ShaderMaterial) -> void:
	var dressing := Node3D.new()
	dressing.name = "Cenario"
	group.add_child(dressing)
	var body := StaticBody3D.new()
	dressing.add_child(body)
	for id: String in Great.GREAT:
		var p := Globe.place_of(id)
		if cells.has(chunk_at(p.x, p.z)):
			dressing.add_child(Great.build(id))
	for key: String in SOLIDS:
		for prop: Dictionary in SOLIDS[key]:
			if not cells.has(chunk_at(prop.x, prop.z)) or prop.get("off", false):
				continue
			var ground := Land.ground(prop.x, prop.z)
			Props.solid(dressing, body, prop, minf(ground, prop.top - 0.1), Color("#746453"))
	for block: Array in FLOATING_BLOCKS:
		if cells.has(chunk_at(block[0], block[2])):
			Props.box(dressing, Vector3(block[3], block[3] * 0.7, block[3] * 0.8),
				Vector3(block[0], block[1], block[2]), Color("#857f74"), block[4])
	for sign: Dictionary in SIGNS:
		if cells.has(chunk_at(sign.x, sign.z)):
			var base := Vector3(sign.x, Land.ground(sign.x, sign.z), sign.z)
			Props.box(dressing, Vector3(0.17, 2.4, 0.17), base + Vector3.UP * 1.2, Color("#5e4c44"))
			for i in sign.arms.size():
				var arm: Dictionary = sign.arms[i]
				Props.box(dressing, Vector3(1.15, 0.24, 0.08), base + Vector3.UP * (2.25 - i * 0.3),
					Color("#89755c"), arm.yaw)
	for thorn: Dictionary in South.barriers():
		if cells.has(chunk_at(thorn.x, thorn.z)):
			var block := BoxShape3D.new()
			var base := Land.ground(thorn.x, thorn.z)
			block.size = Vector3(thorn.hw * 2, maxf(1.0, thorn.top - base), thorn.hd * 2)
			Props.shape(body, block, Vector3(thorn.x, base + block.size.y * 0.5, thorn.z), atan2(thorn.s, thorn.c))
	for id: String in Dungeons.LAND_ENTRANCES:
		var at: Array = Dungeons.LAND_ENTRANCES[id]
		if cells.has(chunk_at(at[0], at[1])):
			_portal(dressing, id, Vector2(at[0], at[1]), Color("#69645e"))
	for id: String in Rooms.ROOMS:
		var door: Variant = Rooms.ROOMS[id].door
		if door != null and cells.has(chunk_at(door.x, door.z)):
			_portal(dressing, id, Vector2(door.x, door.z), Color("#614b3b"))
	for id: String in ["domino", "infinity"]:
		var at: Array = Great.DOMINO_DOOR if id == "domino" else Great.INFINITY_DOOR
		if cells.has(chunk_at(at[0], at[1])):
			_portal(dressing, id, Vector2(at[0], at[1]), Color("#65787e"))
	if include_land_water:
		group.add_child(_water())
	_rocks(dressing, body, cells)
	_passage_roof(dressing, cells)
	var finishes := {}
	for draw: MeshInstance3D in dressing.find_children("*", "MeshInstance3D", true, false):
		var base := draw.material_override as StandardMaterial3D
		if base != null and base.albedo_color.a == 1.0 and base.albedo_texture == null:
			var key := [2 if draw.name == &"TetoDaPassagem" else 0, base.albedo_color]
			if not finishes.has(key):
				finishes[key] = materials.create_material(&"cel_env", {
					&"material_override_id": key[0], &"material_tint": base.albedo_color.lightened(0.18),
					&"scene_style": 1})
			draw.material_override = finishes[key]
	if include_land_water and ResourceLoader.exists(LANDMARKS, "PackedScene"):
		var vista := (load(LANDMARKS) as PackedScene).instantiate() as Node3D
		vista.name = "MarcosDistantes"
		var masonry := materials.create_material(&"cel_env", {&"scene_style": 2})
		var gold := StandardMaterial3D.new()
		gold.albedo_color = Color("#eebe59")
		gold.emission_enabled = true
		gold.emission = Color("#ffc859")
		gold.emission_energy_multiplier = 0.7
		for draw: MeshInstance3D in vista.find_children("*", "MeshInstance3D", true, false):
			if draw.name == &"TreeOfLightCrown":
				draw.material_override = foliage
			elif String(draw.name).begins_with("TreeOfLight"):
				draw.material_override = gold
			else:
				draw.material_override = masonry
		group.add_child(vista)


static func build(cells: Array[Vector2i], time: float = 0.42, eye := Vector2.INF) -> Node3D:
	var group := Node3D.new()
	group.name = "MundoAberto"
	if cells.is_empty():
		return group
	var selected := {}
	var has_land := false
	var center := (Vector2(cells[0]) + Vector2.ONE * 0.5) * SPAN - Vector2.ONE * Land.HALF
	var materials := ArtMaterials.new()
	group.set_meta(&"scenery_materials", materials)
	var foliage := materials.create_material(&"cel_tree", {&"scene_style": 2})
	for cell: Vector2i in cells:
		if selected.has(cell):
			continue
		selected[cell] = true
		group.add_child(chunk(cell, true, eye if eye.is_finite() else center, foliage))
		var corner := Vector2(cell) * SPAN - Vector2.ONE * Land.HALF
		has_land = has_land or Rect2(-Land.HALF, -Land.HALF, Land.N * Land.STEP, Land.NZ * Land.STEP).intersects(
			Rect2(corner, Vector2.ONE * SPAN))
	_scenery(group, selected, has_land, materials, foliage)
	var sky := Weather.build(center.x, center.y, time)
	group.add_child(sky)
	Weather.update_scenery(group.get_meta(&"scenery_materials"), sky.get_child(1), time, 0.0)
	return group


static func zone(id: String) -> Node3D:
	if Dungeons.DUNGEONS.has(id):
		return Dungeons.build(id)
	if Rooms.ROOMS.has(id):
		return Rooms.build(id)
	return Great.build(id)
