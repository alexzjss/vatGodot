extends "res://scripts/world/south_data.gd"

const Land = preload("res://scripts/world/land.gd")
const TerrainNoise = preload("res://scripts/world/noise.gd")


static func barriers() -> Array[Dictionary]:
	var solids: Array[Dictionary] = []
	for path: Array in [Land.SCAR, Land.BARRIER]:
		for i in range(1, path.size()):
			var a: Array = path[i - 1]
			var b: Array = path[i]
			var dx: float = b[0] - a[0]
			var dz: float = b[1] - a[1]
			var l := TerrainNoise.hypot(dx, dz)
			solids.append({"x": (a[0] + b[0]) * 0.5, "z": (a[1] + b[1]) * 0.5, "hw": l * 0.5 + 0.5,
				"hd": 1.4, "c": dx / l, "s": -dz / l, "top": 500})
	return solids


static func water_surface() -> Dictionary:
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in range(1, Land.RIVER.size()):
		var a: Array = Land.RIVER[i - 1]
		var b: Array = Land.RIVER[i]
		var dx: float = b[0] - a[0]
		var dz: float = b[1] - a[1]
		var l := TerrainNoise.hypot(dx, dz)
		var ux := dx / l
		var uz := dz / l
		var k := vertices.size()
		for p: Array in [[a[0] - ux * 3, a[1] - uz * 3, a[2]], [b[0] + ux * 3, b[1] + uz * 3, b[2]]]:
			vertices.append(Vector3(p[0] - uz * (p[2] + 6), Land.WATER, p[1] + ux * (p[2] + 6)))
			vertices.append(Vector3(p[0] + uz * (p[2] + 6), Land.WATER, p[1] - ux * (p[2] + 6)))
		indices.append_array([k, k + 2, k + 1, k + 1, k + 2, k + 3])
	for p: Array in Land.LAKES:
		var k := vertices.size()
		var h := Land.WATER + 0.02
		vertices.append(Vector3(p[0], h, p[1]))
		for i in 31:
			var a := float(i) / 30.0 * TAU
			vertices.append(Vector3(p[0] + sin(a) * (p[2] + 7), h, p[1] + cos(a) * (p[2] + 7)))
			if i:
				indices.append_array([k, k + i + 1, k + i])
	return {"vertices": vertices, "indices": indices}
