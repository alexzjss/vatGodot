extends "res://scripts/world/gameplay_data.gd"

const Land = preload("res://scripts/world/land.gd")
const Globe = preload("res://scripts/world/globe.gd")


class Random:
	var value: int

	func _init(initial: int) -> void:
		value = initial & 0xffffffff

	func next() -> float:
		value = (value + 0x6d2b79f5) & 0xffffffff
		var t := ((value ^ (value >> 15)) * (1 | value)) & 0xffffffff
		t = ((t + (t ^ (t >> 7)) * (61 | t)) ^ t) & 0xffffffff
		return float(t ^ (t >> 14)) / 4294967296.0


static func point(p: Dictionary) -> Vector3:
	return Vector3(p.x, p.get("y", 0.0), p.z)


static func slope(x: float, z: float, step: float) -> float:
	var h := Land.ground(x, z)
	return Vector2(Land.ground(x + step, z) - h, Land.ground(x, z + step) - h).length()


static func near_place(at: Vector3, plain: float, extra: float, great_extra: float) -> bool:
	for p: Dictionary in Globe.PLACES:
		var margin: float = p.story.flat + extra if p.get("story") is Dictionary else plain
		if p.get("great") is Dictionary:
			margin = p.great.get("R", plain) + great_extra
		if Vector2(at.x - p.x, at.z - p.z).length() < margin:
			return true
	return false
