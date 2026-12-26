class_name TrunkShape
extends RefCounted

const Y := [.80, .88, .94, 1.00, 1.06, 1.12, 1.18, 1.24, 1.31, 1.40, 1.50]
const HEROES := {
	"thomas": [[1, 1], [.945, 1], [.97, .99], [1.11, .99], [1.18, .95], [1.14, .95], [1.08, .99], [1, .95], [.95, .93], [.96, .94], [1, 1]],
	"mikhail": [[1, 1], [.925, .99], [.955, 1], [1.11, 1.02], [1.17, 1.04], [1.16, 1.05], [1.10, 1.03], [1.01, 1], [1, 1], [1, 1], [1, 1]],
	"shinkai": [[1, 1], [.91, .97], [.93, .975], [1.05, .985], [1.09, .99], [1.08, .99], [1.03, .98], [.965, .97], [1, 1], [1, 1], [1, 1]],
}
const ARM := [[.19, 1], [.29, .84], [.45, .82], [.55, .80], [.72, .80], [.77, 1]]
const AXIS := Vector2(1.404, .004)


static func profile(id: StringName, y: float) -> Vector2:
	if not HEROES.has(id) or y <= Y.front() or y >= Y.back():
		return Vector2.ONE
	var i := 1
	while y > Y[i]:
		i += 1
	var row: Array = HEROES[id]
	var a := Vector2(row[i - 1][0], row[i - 1][1])
	var b := Vector2(row[i][0], row[i][1])
	return a.lerp(b, (y - Y[i - 1]) / (Y[i] - Y[i - 1]))


static func _arm(x: float) -> float:
	if x <= ARM[0][0] or x >= ARM[-1][0]:
		return 1.0
	var i := 1
	while x > ARM[i][0]:
		i += 1
	return lerpf(ARM[i - 1][1], ARM[i][1], (x - ARM[i - 1][0]) / (ARM[i][0] - ARM[i - 1][0]))


static func _shape(id: StringName, p: Vector3, lift: float) -> Dictionary:
	var torso := profile(id, p.y - lift) if absf(p.x) < .30 else Vector2.ONE
	var axis := AXIS + Vector2(lift, 0)
	var arm := _arm(absf(p.x)) if id == &"thomas" and Vector2(p.y, p.z).distance_to(axis) < .19 else 1.0
	p.x *= torso.x
	p.z *= torso.y
	p.y = axis.x + (p.y - axis.x) * arm
	p.z = axis.y + (p.z - axis.y) * arm
	return {"point": p, "scale": Vector3(torso.x, arm, torso.y * arm)}


static func shape_trunk(id: StringName, surface: Dictionary, lift: float = 0.0) -> Dictionary:
	if not HEROES.has(id) or not surface.has("position"):
		return surface
	var out := surface.duplicate(true)
	var points: PackedVector3Array = out.position
	var normals: PackedVector3Array = out.get("normal", PackedVector3Array())
	var smooth_normals: PackedVector3Array = out.get("aSN", PackedVector3Array())
	for i in range(points.size()):
		var value := _shape(id, points[i], lift)
		points[i] = value.point
		if value.scale != Vector3.ONE:
			if i < normals.size():
				normals[i] = (normals[i] / Vector3(value.scale)).normalized()
			if i < smooth_normals.size():
				smooth_normals[i] = (smooth_normals[i] / Vector3(value.scale)).normalized()
	out.position = points
	if out.has("normal"):
		out.normal = normals
	if out.has("aSN"):
		out.aSN = smooth_normals
	return out


static func shape_net(id: StringName, soft: Dictionary, lift: float = 0.0) -> Dictionary:
	if not HEROES.has(id) or not soft.has("P"):
		return soft
	var result := soft.duplicate()
	var points := PackedFloat32Array(soft.P)
	for i in range(0, points.size() - 2, 3):
		var p: Vector3 = _shape(id, Vector3(points[i], points[i + 1], points[i + 2]), lift).point
		points[i] = p.x
		points[i + 1] = p.y
		points[i + 2] = p.z
	result.P = points
	return result
