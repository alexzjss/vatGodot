extends Control

const Voice := preload("res://scripts/story/voice.gd")
var links: Array
var talk := false
var speaking := false
var tint: Color
var seed_value := 1


func _draw() -> void:
	if talk:
		var weights := [Vector3(.62, 1, .55), Vector3(.8, .7, .6), Vector3(.42, .5, .35)]
		for i in weights.size():
			var w: Vector3 = weights[i]
			var base := Color("#0b070d")
			base.a = w.z
			Voice.brush(self, _stroke(size.x, size.y * w.x, i), size.y * w.y, base, i * 6 + 3, 60)
		if speaking:
			var width := minf(size.x * .64, 560.0)
			var points := _stroke(width, size.y * .27, seed_value)
			for i in points.size():
				points[i].x += size.x * .22
			Voice.brush(self, points, 7, tint, seed_value)
	else:
		for i in links.size():
			var link: Array = links[i]
			var a: Vector2 = link[0]
			var b: Vector2 = link[1]
			var mx := (a.x + b.x) / 2
			var points := PackedVector2Array()
			for j in 33:
				points.append(a.bezier_interpolate(Vector2(mx, a.y), Vector2(mx, b.y), b, j / 32.0))
			Voice.brush(self, points, 13, Color("#07050a"), i * 3 + 1)
			Voice.brush(self, points, 6 if link[2] else 3.4,
				Color("#e8884a") if link[2] else Color(.8, .75, .66, .5),
				i * 3 + 2, 9)


func _stroke(width: float, y: float, phase: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 49:
		var u := i / 48.0
		points.append(Vector2(u * width, y + sin(u * 3.1 + phase) * 1.5))
	return points
