extends "res://scripts/world/great_data.gd"

const Props = preload("res://scripts/world/props.gd")
const TerrainNoise = preload("res://scripts/world/noise.gd")
const Land = preload("res://scripts/world/land.gd")
const Globe = preload("res://scripts/world/globe.gd")


static func built() -> Array:
	var volumes := BUILT.duplicate(true)
	for v: Dictionary in volumes:
		if v.kind == "box":
			var y := Land.beyond_edge(v.x, v.z) if Globe.outside(v.x, v.z) else Land.ground(v.x, v.z)
			var base := -1.0 if v.h == 7 else 0.0
			v.y = maxf(Land.WATER, y) - Land.WATER + base + v.h * 0.5
	return volumes


static func _pyramid(group: Node3D, base: Vector3, width: float, height: float, colors: Array, body: StaticBody3D = null) -> void:
	var geometry := ArrayMesh.new()
	var half := width * 0.5
	var points := [Vector3(half, 0, half), Vector3(half, 0, -half),
		Vector3(-half, 0, -half), Vector3(-half, 0, half)]
	var summit := Vector3.UP * height
	for i in 4:
		var side := SurfaceTool.new()
		side.begin(Mesh.PRIMITIVE_TRIANGLES)
		side.set_material(Props.material(Color(colors[i])))
		side.add_vertex(points[i])
		side.add_vertex(summit)
		side.add_vertex(points[(i + 1) % 4])
		side.generate_normals()
		side.commit(geometry)
	var mesh := MeshInstance3D.new()
	mesh.position = base
	mesh.mesh = geometry
	group.add_child(mesh)
	if body:
		Props.shape(body, geometry.create_trimesh_shape(), base)


static func map_volumes() -> Node3D:
	var layer := Node3D.new()
	layer.name = "Monumentos"
	for v: Dictionary in built():
		if v.kind == "pyr":
			_pyramid(layer, Vector3(v.x, v.y - v.h * 0.5, v.z), v.w, v.h, v.colors)
		else:
			_map_box(layer, v)
	return layer


static func _map_box(group: Node3D, volume: Dictionary) -> void:
	var half := Vector3(volume.w, volume.h, volume.d) * 0.5
	var sides := [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]
	var mesh := ArrayMesh.new()
	for i in sides.size():
		var normal: Vector3 = sides[i]
		var axis := Vector3.BACK if i < 2 else Vector3.RIGHT
		var other := normal.cross(axis)
		var face := SurfaceTool.new()
		face.begin(Mesh.PRIMITIVE_TRIANGLES)
		face.set_material(Props.material(Color(volume.colors[i])))
		for corner: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1),
				Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			face.set_normal(normal)
			face.add_vertex((normal + axis * corner.x + other * corner.y) * half)
		face.commit(mesh)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = Vector3(volume.x, volume.y, volume.z)
	instance.rotation.y = volume.yaw
	group.add_child(instance)


static func _run(group: Node3D, body: StaticBody3D, a: Vector3, b: Vector3, width: float, depth: float, color: Color) -> void:
	var delta := b - a
	var angle := atan2(delta.x, delta.z)
	var pitch := atan2(-delta.y, Vector2(delta.x, delta.z).length())
	var size := Vector3(width, depth, delta.length())
	var at := (a + b) * 0.5
	Props.box(group, size, at, color, angle).rotation.x = pitch
	if body:
		var shape := BoxShape3D.new()
		shape.size = size
		Props.shape(body, shape, at, angle).rotation.x = pitch


static func _stone(id: String) -> Color:
	match id:
		"T-07": return Color("#b59871")
		"M-17": return Color("#5e5151")
		"M-05": return Color("#655846")
		_: return Color("#85807c")


static func build(id: String) -> Node3D:
	if id == "domino":
		return build_domino()
	if id == "infinity":
		return _build_infinity()
	if DEEP.has(id):
		return build_deep(id)
	if not GREAT.has(id):
		return null
	var place := Globe.place_of(id)
	var data: Dictionary = GREAT[id]
	var group := Node3D.new()
	group.name = id
	group.set_meta("place", place)
	var body := StaticBody3D.new()
	group.add_child(body)
	var color := _stone(id)
	for solid: Dictionary in SOLIDS[id]:
		var ground := Land.ground(solid.x, solid.z)
		Props.solid(group, body, solid, minf(ground, solid.top - 0.1), color)
	for deck: Dictionary in data.decks:
		if deck.k == "pyr":
			_pyramid(group, Vector3(place.x + deck.x, deck.h, place.z + deck.z), deck.b * 2, deck.H,
				["#a48a5e", "#8d7650", "#c0a476", "#d8bd8c"], body)
		elif deck.k == "box" and deck.part != "wall":
			var center := Vector3(place.x + deck.x, 0, place.z + deck.z)
			var heading := Vector3(deck.s, 0, deck.c) * float(deck.hd)
			_run(group, body, center - heading + Vector3.UP * (deck.h - 0.17),
				center + heading + Vector3.UP * (deck.h1 - 0.17), deck.hw * 2, 0.34, color)
		elif deck.k == "arc":
			var along := Vector3.RIGHT if deck.get("side", false) else Vector3.BACK
			var previous := Vector3.ZERO
			for i in range(13):
				var t := i / 6.0 - 1.0
				var y: float = deck.h + deck.up * cos(t * PI * 0.5)
				y -= 1.2 * TerrainNoise.smooth(deck.hd - 2.2, deck.hd, absf(t * deck.hd))
				var next := Vector3(place.x + deck.x, y - 0.15, place.z + deck.z) + along * t * float(deck.hd)
				if i:
					_run(group, body, previous, next, deck.hw * 2, 0.3, color)
				previous = next
	for room: Array in data.rooms:
		var center := Vector3(place.x + (room[0] + room[2]) * 0.5, data.floor + room[4], place.z + (room[1] + room[3]) * 0.5)
		Props.box(group, Vector3(room[2] - room[0] + 0.8, 0.65, room[3] - room[1] + 0.8), center,
			Color("#39414e"), 0.0, body)
	if id == "T-07":
		group.set_meta("entrance", Vector2(place.x + GIZA_DOOR[0], place.z + GIZA_DOOR[1]))
	elif id == "M-17":
		group.set_meta("entrance", Vector2(place.x + FORGE_GATE[0], place.z + FORGE_GATE[1]))
	return group


static func _build_infinity() -> Node3D:
	var group := Node3D.new()
	group.name = "Infinito"
	group.set_meta("room", INFINITY)
	var body := StaticBody3D.new()
	group.add_child(body)
	var rooms: Array = INFINITY_LAYOUT.ROOM
	for room: Array in rooms:
		Props.box(group, Vector3(room[2] * 2, 0.8, room[3] * 2), Vector3(room[0], room[4] - 0.4, room[1]),
			Color("#a88c54"), 0.0, body)
		for x in [-1, 1]:
			for z in [-1, 1]:
				Props.box(group, Vector3(0.7, 70, 0.7), Vector3(room[0] + x * (room[2] + 0.5), room[4] - 28,
					room[1] + z * (room[3] + 0.5)), Color("#6e2a22"))
	for link: Array in INFINITY_LAYOUT.WAY:
		var first: Array = rooms[link[0]]
		var last: Array = rooms[link[1]]
		var a := Vector2(first[0], first[1])
		var b := Vector2(last[0], last[1])
		var direction := (b - a).normalized()
		var start := minf(first[2] / maxf(0.000001, absf(direction.x)), first[3] / maxf(0.000001, absf(direction.y)))
		var end := minf(last[2] / maxf(0.000001, absf(direction.x)), last[3] / maxf(0.000001, absf(direction.y)))
		a += direction * start
		b -= direction * end
		_run(group, body, Vector3(a.x, first[4] - 0.2, a.y), Vector3(b.x, last[4] - 0.2, b.y),
			INFINITY_LAYOUT.HALFW * 2, 0.4, Color("#6c442a"))
	return group


static func _deep_at(rooms: Array, x: float, z: float) -> Dictionary:
	var best := INF
	var selected: Dictionary
	for room: Dictionary in rooms:
		var dist := maxf(maxf(room.x0 - x, x - room.x1), maxf(room.z0 - z, z - room.z1))
		if dist < best:
			best = dist
			selected = room
	return selected


static func deep_height(id: String, x: float, z: float) -> float:
	if not DEEP.has(id):
		return 0.0
	var room := _deep_at(DEEP[id].rooms, x, z)
	return lerpf(room.a, room.b, clampf(inverse_lerp(room.z0, room.z1, z), 0, 1))


static func build_deep(id: String) -> Node3D:
	if not DEEP.has(id):
		return null
	var data: Dictionary = DEEP[id]
	var group := Node3D.new()
	group.name = id
	group.set_meta("room", data)
	var body := StaticBody3D.new()
	group.add_child(body)
	for room: Dictionary in data.rooms:
		var x: float = (room.x0 + room.x1) * 0.5
		var a := Vector3(x, room.a - 0.2, room.z0)
		var b := Vector3(x, room.b - 0.2, room.z1)
		_run(group, body, a, b, room.x1 - room.x0, 0.4, Color(data.floor))
		_run(group, body, a + Vector3.UP * (room.H + 0.4), b + Vector3.UP * (room.H + 0.4),
			room.x1 - room.x0, 0.4, Color(data.trim))
	for solid: Dictionary in DEEP_SOLIDS[id]:
		var base := deep_height(id, solid.x, solid.z) - 0.4
		Props.solid(group, body, solid, base, Color(data.wall))
	return group


static func _domino_mid(z: float) -> float:
	var length: float = DOMINO_LAYOUT.LONG
	return 30.0 * sin(clampf(-z / length, 0, 1) * PI * 1.5) * TerrainNoise.smooth(0, 90, -z) * TerrainNoise.smooth(length, length - 110, -z)


static func domino_height(z: float) -> float:
	return lerpf(DOMINO_LAYOUT.TOP, DOMINO_LAYOUT.DEEP, TerrainNoise.smooth(8, DOMINO_LAYOUT.LONG - 26, -z))


static func domino_hold(p: Vector3, radius: float = 0.4) -> Vector3:
	var layout := DOMINO_LAYOUT
	var width := maxf(0, layout.HALF - radius)
	if p.z >= -layout.LONG - 4:
		var center := _domino_mid(p.z)
		return Vector3(clampf(p.x, center - width, center + width), p.y, minf(p.z, -0.6 - radius))
	if p.z > -layout.LONG - 14 and absf(p.x) < 12:
		p.x = clampf(p.x, -width, width)
		return p
	var at := Vector2(p.x, p.z - layout.DOME.z).limit_length(maxf(0, layout.DOME.r - radius))
	return Vector3(at.x, p.y, at.y + layout.DOME.z)


static func build_domino() -> Node3D:
	var layout := DOMINO_LAYOUT
	var group := Node3D.new()
	group.name = "Domino"
	group.set_meta("room", DOMINO)
	var body := StaticBody3D.new()
	group.add_child(body)
	var deck := Color("#8f8b86")
	var glass := Color(0.37, 0.63, 0.66, 0.14)
	var edge := Color("#5d666a")
	var from := Vector3(0, domino_height(0) - 0.2, 0)
	for i in range(6, layout.LONG + 6, 6):
		var z := -minf(i, layout.LONG)
		var to := Vector3(_domino_mid(z), domino_height(z) - 0.2, z)
		_run(group, body, from, to, layout.HALF * 2, 0.4, deck)
		for s in [-1, 1]:
			var off := Vector3(s * layout.HALF, 0.75, 0)
			_run(group, null, from + off, to + off, 0.2, 1.0, edge)
		var roof := Vector3.UP * float(layout.TUBE)
		_run(group, null, from + roof, to + roof, layout.HALF * 2, 0.15, glass)
		from = to
	var dome: Dictionary = layout.DOME
	var bottom := Vector3(0, layout.DEEP, dome.z)
	Props.cylinder(group, dome.R, dome.R, 0.4, bottom - Vector3.UP * 0.2, deck, 48)
	var floor_shape := CylinderShape3D.new()
	floor_shape.radius = dome.R
	floor_shape.height = 0.4
	Props.shape(body, floor_shape, bottom - Vector3.UP * 0.2)
	var cover := SphereMesh.new()
	cover.is_hemisphere = true
	cover.radius = dome.R
	cover.height = dome.R * 2.0
	cover.radial_segments = 48
	cover.rings = 12
	Props.mesh(group, cover, bottom, glass)
	for solid: Dictionary in DOMINO_SOLIDS:
		Props.solid(group, body, solid, domino_height(solid.z), Color("#8f7b6b"))
	return group
