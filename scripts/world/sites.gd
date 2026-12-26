extends "res://scripts/world/sites_data.gd"

const Land = preload("res://scripts/world/land.gd")
const COVER_STEP = 4
const COVER_MAX = 40.0
const COVER_STARTS = [Vector2i(0, 424), Vector2i(0, 200), Vector2i(0, 624)]
const NEIGHBORS = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]


static func by_id(id: String) -> Array:
	for site: Array in SITES:
		if site[1] == id:
			return site
	return []


static func of_kind(kind: String) -> Array:
	return SITES.filter(func(site: Array) -> bool: return site[0] == kind)


static func _cell(p: Vector2, size: float) -> Vector2i:
	return Vector2i(floori(p.x / size), floori(p.y / size))


static func _walkable(x: int, z: int, height: float) -> bool:
	if height <= 2 or (height > 60 and not (absi(x) < 150 and z > 300 and z < 560)):
		return false
	var slope := maxf(absf(Land.ground(x + 3, z) - Land.ground(x - 3, z)),
		absf(Land.ground(x, z + 3) - Land.ground(x, z - 3))) / 6.0
	return slope < 1.35 and Land.wet(x, z) == 0.0 and Land.ravine(x, z) <= 0.4 and Land.beyond(x, z) < -6.0


static func coverage(max_distance: float = COVER_MAX) -> Dictionary:
	if max_distance <= 0:
		return {}
	var points := COVERAGE_POINTS.duplicate()
	var ids := {}
	var duplicates: Array[String] = []
	for site: Array in SITES:
		points.append([site[2], site[3]])
		if ids.has(site[1]):
			duplicates.append(site[1])
		ids[site[1]] = true
	var cells := {}
	for xy: Array in points:
		var p := Vector2(xy[0], xy[1])
		var cell := _cell(p, max_distance)
		if not cells.has(cell):
			cells[cell] = []
		cells[cell].append(xy)
	var walk := {}
	for z in range(-328, 1345, COVER_STEP):
		for x in range(-408, 409, COVER_STEP):
			var h := Land.ground(x, z)
			if _walkable(x, z, h):
				walk[Vector2i(x, z)] = h
	var seen := {}
	var queue: Array[Vector2i] = []
	for p: Vector2i in COVER_STARTS:
		if walk.has(p):
			queue.append(p)
			seen[p] = true
	var bad := 0
	var by_region := {}
	var head := 0
	var max_squared := max_distance * max_distance
	while head < queue.size():
		var p := queue[head]
		head += 1
		for delta: Vector2i in NEIGHBORS:
			var next := p + delta * COVER_STEP
			if not seen.has(next) and walk.has(next) and walk[next] - walk[p] < 5.2:
				seen[next] = true
				queue.append(next)
		var base := _cell(Vector2(p), max_distance)
		var covered := false
		for j in range(-1, 2):
			for i in range(-1, 2):
				for xy: Array in cells.get(base + Vector2i(i, j), []):
					var dx: float = xy[0] - p.x
					var dz: float = xy[1] - p.y
					if dx * dx + dz * dz <= max_squared:
						covered = true
						break
				if covered:
					break
			if covered:
				break
		var region := Land.region(p.x, p.y)
		if not by_region.has(region):
			by_region[region] = {"cells": 0, "far": 0}
		by_region[region].cells += 1
		if not covered:
			bad += 1
			by_region[region].far += 1
	return {"cells": queue.size(), "far": bad, "duplicate_ids": duplicates, "regions": by_region}
