extends "res://scripts/world/clear_data.gd"

const CELL = 32.0
static var _grid: Dictionary = {}


static func _cell(i: int, j: int) -> int:
	return i * 4096 + j


static func _build_grid() -> void:
	for point: Array in POINTS:
		var x: float = point[2]
		var z: float = point[3]
		var r: float = ROOM.get(point[0], 11)
		for i in range(floori((x - r) / CELL), floori((x + r) / CELL) + 1):
			for j in range(floori((z - r) / CELL), floori((z + r) / CELL) + 1):
				var key := _cell(i, j)
				if not _grid.has(key):
					_grid[key] = []
				_grid[key].append([x, z, r])


static func cleared(x: float, z: float) -> bool:
	if _grid.is_empty():
		_build_grid()
	for clearing: Array in _grid.get(_cell(floori(x / CELL), floori(z / CELL)), []):
		var a: float = x - clearing[0]
		var b: float = z - clearing[1]
		if a * a + b * b < clearing[2] * clearing[2]:
			return true
	return false
