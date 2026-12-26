class_name HairSway
extends RefCounted

const Data := preload("res://scripts/combat/actors/tuning.gd")
const DEFAULT := {"who": ["mikhail", "shinkai", "thomas"], "amount": 1, "reach": .05, "stiff": 110,
	"damp": 8, "lag": .45, "jolt": 60, "drag": .0055, "hang": .028, "breeze": .0035}

var config: Dictionary
var enabled: bool
var displacement := Vector3.ZERO
var center := Vector3.ZERO
var breeze := 0.0
var _spring := Vector3.ZERO
var _head_velocity := Vector3.ZERO
var _on := false


func _init(id: StringName = &"shinkai", options: Dictionary = {}) -> void:
	config = DEFAULT.merged(Data.new(null, {}).TUNE.get("hair", {}), true).merged(options, true)
	enabled = id in config.who


static func weigh(positions: PackedVector3Array, materials: PackedFloat32Array, folds: PackedVector3Array, colors: PackedColorArray) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(positions.size())
	if positions.size() != materials.size() or positions.size() != folds.size() or positions.size() != colors.size():
		return out
	var hair: Array[int] = []
	var paint: Array[int] = []
	var shades: Array[float] = []
	for i in range(positions.size()):
		if absf(materials[i] - 3.0) < .5:
			hair.append(i)
			shades.append(_lum(colors[i]))
	if hair.is_empty():
		return out
	shades.sort()
	var main := shades[shades.size() >> 1]
	for i in hair:
		if absf(folds[i].z - .18) < .02 or (main > .3 and _lum(colors[i]) < main * .72):
			paint.append(i)
		else:
			out[i] = pow(smoothstep(.22, 1, folds[i].y), 1.3)
	if main > .3:
		var field := {}
		var skipped := {}
		for i in paint:
			skipped[i] = true
		for i in hair:
			if skipped.has(i):
				continue
			for corner: Array in _corners(positions[i]):
				var sum: Vector2 = field.get(corner[0], Vector2.ZERO)
				field[corner[0]] = sum + Vector2(out[i], 1) * float(corner[1])
		for i in hair:
			var sample := Vector2.ZERO
			for corner: Array in _corners(positions[i]):
				var sum: Vector2 = field.get(corner[0], Vector2.ZERO)
				if sum.y > 0.0:
					sample += Vector2(sum.x / sum.y, 1) * float(corner[1])
			out[i] = sample.x / sample.y if sample.y > 0.0 else 0.0
	else:
		var grid := {}
		for i in hair:
			if out[i] > 0.0:
				var cell := Vector3i((positions[i] / .03).floor())
				if not grid.has(cell):
					grid[cell] = []
				grid[cell].append(i)
		for i in paint:
			var cell := Vector3i((positions[i] / .03).floor())
			var best := .02 * .02
			for x in range(-1, 2):
				for y in range(-1, 2):
					for z in range(-1, 2):
						for j: int in grid.get(cell + Vector3i(x, y, z), []):
							var d := positions[i].distance_squared_to(positions[j])
							if d < best:
								best = d
								out[i] = out[j]
	return out


static func _lum(c: Color) -> float:
	return c.r * .3 + c.g * .55 + c.b * .15


static func _corners(p: Vector3) -> Array:
	var at := p / .028
	var cell := at.floor()
	var remain := at - cell
	var result := []
	for i in range(8):
		var x := i & 1
		var y := (i >> 1) & 1
		var z := i >> 2
		var weight := (remain.x if x else 1.0 - remain.x) * (remain.y if y else 1.0 - remain.y) * (remain.z if z else 1.0 - remain.z)
		result.append([Vector3i(cell) + Vector3i(x, y, z), weight])
	return result


func update(dt: float, head: Transform3D, gust: Vector3 = Vector3.ZERO) -> Vector3:
	if not enabled:
		return Vector3.ZERO
	var up := head.basis.y.normalized()
	var at := head.origin + up * .12
	breeze = float(config.breeze) * float(config.amount)
	if not _on or at.distance_to(center) > 1.2:
		_on = true
		center = at
		displacement = Vector3.ZERO
		_spring = Vector3.ZERO
		_head_velocity = Vector3.ZERO
		return displacement
	if dt <= .0001:
		return displacement * float(config.amount)
	var velocity := (at - center) / dt
	var accel := ((velocity - _head_velocity) / dt).limit_length(config.jolt)
	center = at
	_head_velocity = velocity
	var aim := (-velocity * float(config.drag) + (up - Vector3.UP) * float(config.hang) + gust * .004).limit_length(config.reach)
	var time := minf(dt, .1)
	while time > .00001:
		var h := minf(time, 1.0 / 120.0)
		_spring += ((aim - displacement) * float(config.stiff) - _spring * float(config.damp) - accel * float(config.lag)) * h
		displacement += _spring * h
		time -= h
	displacement = displacement.limit_length(config.reach)
	return displacement * float(config.amount)
