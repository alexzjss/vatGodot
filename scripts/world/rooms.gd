extends "res://scripts/world/rooms_data.gd"

const Props = preload("res://scripts/world/props.gd")


static func _bound(data: Dictionary, p: Vector3, extra: float) -> Vector3:
	if data.has("r"):
		var flat := Vector2(p.x, p.z).limit_length(maxf(0.0, data.r + extra))
		p.x = flat.x
		p.z = flat.y
	else:
		p.x = clampf(p.x, -data.x - extra, data.x + extra)
		p.z = clampf(p.z, -data.z - extra, data.z + extra)
	return p


static func hold(id: String, p: Vector3, radius: float = 0.4) -> Vector3:
	if not ROOMS.has(id):
		return p
	var data: Dictionary = ROOMS[id]
	p = _bound(data, p, 0.4 - radius if data.has("r") else 0.0)
	for block: Array in data.get("block", []):
		var dx: float = p.x - block[0]
		var dz: float = p.z - block[1]
		var u: float = block[2] + radius - absf(dx)
		var v: float = block[3] + radius - absf(dz)
		if u > 0 and v > 0:
			if u < v:
				p.x += -u if dx < 0 else u
			else:
				p.z += -v if dz < 0 else v
	return p


static func camera_hold(id: String, p: Vector3) -> Vector3:
	if not ROOMS.has(id):
		return p
	var data: Dictionary = ROOMS[id]
	p = _bound(data, p, 0.2)
	p.y = minf(p.y, data.top - 1.4)
	return p


static func build(id: String, stage: Node3D = null) -> Node3D:
	if not ROOMS.has(id):
		return null
	var data: Dictionary = ROOMS[id]
	var zone := Node3D.new()
	zone.name = id
	zone.set_meta("room", data)
	if stage:
		zone.add_child(stage)
	var body := StaticBody3D.new()
	zone.add_child(body)
	var points := []
	if data.has("r"):
		for i in 32:
			var a := i * TAU / 32.0
			points.append([cos(a) * data.r, sin(a) * data.r])
	else:
		points = [[-data.x, -data.z], [data.x, -data.z], [data.x, data.z], [-data.x, data.z]]
	if not stage:
		Props.polygon(zone, points, 0, Color("#69574b"), body)
		Props.polygon(zone, points, data.top, Color("#392f29"), body, true)
		for i in points.size():
			var a := Vector2(points[i][0], points[i][1])
			var b := Vector2(points[(i + 1) % points.size()][0], points[(i + 1) % points.size()][1])
			var center := (a + b) * 0.5
			Props.box(zone, Vector3(a.distance_to(b) + 0.16, data.top, 0.3),
				Vector3(center.x, data.top * 0.5, center.y), Color("#54423b"), -(b - a).angle(), body)
	for block: Array in data.get("block", []):
		var shape := BoxShape3D.new()
		shape.size = Vector3(block[2] * 2, data.top, block[3] * 2)
		Props.shape(body, shape, Vector3(block[0], data.top * 0.5, block[1]))
	return zone
