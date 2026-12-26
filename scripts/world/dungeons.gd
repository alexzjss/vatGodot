extends "res://scripts/world/dungeons_data.gd"

const Props = preload("res://scripts/world/props.gd")


static func _contains(points: Array, at: Vector2, margin: float) -> bool:
	var sign_of_room := 0.0
	for i in points.size():
		var a := Vector2(points[i][0], points[i][1])
		var b := Vector2(points[(i + 1) % points.size()][0], points[(i + 1) % points.size()][1])
		var c := Vector2(points[(i + 2) % points.size()][0], points[(i + 2) % points.size()][1])
		var edge := b - a
		if sign_of_room == 0.0:
			sign_of_room = signf(edge.cross(c - a))
		if edge.cross(at - a) / edge.length() * sign_of_room < margin:
			return false
	return true


static func inside(id: String, x: float, z: float, margin: float = 0.0) -> bool:
	for room: Dictionary in DUNGEONS.get(id, {}).get("rooms", []):
		if _contains(room.pts, Vector2(x, z), margin):
			return true
	return false


static func height(id: String, x: float, z: float, sink: float = POOL.float) -> float:
	var pool: Dictionary = DUNGEONS.get(id, {}).get("pool", {})
	if not pool.is_empty() and z > pool.z0 and z < pool.z1 and absf(x) <= pool.x + 0.5:
		return -sink * minf(1.0, minf(z - pool.z0, pool.z1 - z) / pool.ramp)
	return 0.0


static func keep(id: String, p: Vector3, margin: float = 0.4) -> Vector3:
	if not DUNGEONS.has(id):
		return p
	var dungeon: Dictionary = DUNGEONS[id]
	p.y = minf(p.y, dungeon.H - 0.5)
	if inside(id, p.x, p.z, margin):
		return p
	var origin := Vector2(p.x, p.z)
	var best := origin
	var nearest := INF
	for room: Dictionary in dungeon.rooms:
		var center := Vector2(room.x, room.z)
		for step in range(1, 21):
			var at := origin.lerp(center, step * 0.05)
			if _contains(room.pts, at, margin):
				var distance := origin.distance_squared_to(at)
				if distance < nearest:
					nearest = distance
					best = at
				break
	return Vector3(best.x, p.y, best.y)


static func door_open(door: Dictionary, completed: Array) -> bool:
	for requirement: String in door.needs:
		if requirement not in completed:
			return false
	return true


static func update_doors(zone: Node3D, completed: Array) -> void:
	for gate: StaticBody3D in zone.get_meta("doors", []):
		var opened := door_open(gate.get_meta("door"), completed)
		gate.visible = not opened
		for child in gate.get_children():
			if child is CollisionShape3D:
				child.set_deferred("disabled", opened)


static func _pool_floor(zone: Node3D, body: StaticBody3D, room: Dictionary, pool: Dictionary, color: Color) -> void:
	var z_start: float = room.pts[0][1]
	var z_end: float = room.pts[2][1]
	var edges: Array = [[z_start, 0.0], [pool.z0, 0.0], [pool.z0 + pool.ramp, -pool.deep],
		[pool.z1 - pool.ramp, -pool.deep], [pool.z1, 0.0], [z_end, 0.0]]
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	for edge: Array in edges:
		vertices.append(Vector3(-pool.x, edge[1], edge[0]))
		vertices.append(Vector3(pool.x, edge[1], edge[0]))
	for i in range(0, vertices.size() - 2, 2):
		indices.append_array([i, i + 1, i + 2, i + 1, i + 3, i + 2])
	var floor_mesh := Props.triangles(vertices, indices)
	Props.mesh(zone, floor_mesh, Vector3.ZERO, color)
	Props.shape(body, floor_mesh.create_trimesh_shape())
	Props.box(zone, Vector3(pool.x * 2, 0.02, pool.z1 - pool.z0),
		Vector3(0, -0.06, (pool.z0 + pool.z1) * 0.5), Color(0.18, 0.56, 0.53, 0.34))


static func build(id: String, completed: Array = []) -> Node3D:
	if not DUNGEONS.has(id):
		return null
	var data: Dictionary = DUNGEONS[id]
	var zone := Node3D.new()
	zone.name = id
	var body := StaticBody3D.new()
	body.name = "Sala"
	zone.add_child(body)
	var pool: Dictionary = data.get("pool", {})
	for room: Dictionary in data.rooms:
		if not pool.is_empty() and absf(room.z - (pool.z0 + pool.z1) * 0.5) < 4 and room.pts[0][0] == -pool.x:
			_pool_floor(zone, body, room, pool, Color(data.look.floor))
		else:
			Props.polygon(zone, room.pts, 0, Color(data.look.floor), body)
		Props.polygon(zone, room.pts, data.H, Color(data.look.trim), body, true)
	var gates: Array[StaticBody3D] = []
	var solids: Array = SOLIDS[id]
	var doors: Array = data.doors
	for i in solids.size() - doors.size():
		Props.solid(zone, body, solids[i], 0, Color(data.look.wall))
	for i in doors.size():
		var gate := StaticBody3D.new()
		gate.name = "Porta%d" % (i + 1)
		gate.set_meta("door", doors[i])
		zone.add_child(gate)
		Props.solid(gate, gate, solids[solids.size() - doors.size() + i], 0, Color(data.look.trim))
		gates.append(gate)
	zone.set_meta("doors", gates)
	zone.set_meta("dungeon", data)
	update_doors(zone, completed)
	return zone
