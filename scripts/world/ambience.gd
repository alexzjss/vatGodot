extends "res://scripts/world/ambience_data.gd"

const TerrainNoise = preload("res://scripts/world/noise.gd")
const Globe = preload("res://scripts/world/globe.gd")
const Lands = preload("res://scripts/world/lands.gd")


static func quarters(t: float) -> Array:
	t = fposmod(fposmod(t, 1.0) + 1.0, 1.0)
	var dawn := TerrainNoise.smooth(0.21, 0.27, t) * TerrainNoise.smooth(0.38, 0.31, t)
	var day := TerrainNoise.smooth(0.31, 0.38, t) * TerrainNoise.smooth(0.69, 0.60, t)
	var dusk := TerrainNoise.smooth(0.60, 0.69, t) * TerrainNoise.smooth(0.88, 0.80, t)
	return [dawn, day, dusk, maxf(0, 1 - dawn - day - dusk)]


static func _of4(values: Array, q: Array) -> float:
	return values[0] * q[0] + values[1] * q[1] + values[2] * q[2] + values[3] * q[3]


static func _at(x: float, z: float, land: String, f: Callable) -> float:
	if land.is_empty():
		return f.call(OTHER)
	return Lands.blend(x, z, func(_terrain: Dictionary, id: String) -> float: return f.call(CLIMES.get(id, OTHER)))


static func climate(x: float, z: float, t: float, output: Dictionary = {}) -> Dictionary:
	var q := quarters(t)
	var land := Globe.land_of(x, z)
	var main: Dictionary = CLIMES.get(land, OTHER)
	var top := q.find(q.max())
	output.q = q
	output.land = land
	for key in ["far", "cover"]:
		output[key] = _at(x, z, land, func(c: Dictionary) -> float: return c[key])
	output.mist = _at(x, z, land, func(c: Dictionary) -> float: return _of4(c.mist, q))
	output.hue = []
	output.tint = []
	for i in 3:
		output.hue.append(_at(x, z, land, func(c: Dictionary) -> float:
			return _of4([c.hue[0][i], c.hue[1][i], c.hue[2][i], c.hue[3][i]], q)))
		output.tint.append(_of4([HOURS[0][2][i], HOURS[1][2][i], HOURS[2][2][i], HOURS[3][2][i]], q))
	output.sat = _hour(0, q) * _at(x, z, land, func(c: Dictionary) -> float: return c.sat)
	output.expo = _hour(1, q)
	output.bloom = _hour(3, q)
	output.line = _hour(4, q) * _at(x, z, land, func(c: Dictionary) -> float: return c.line)
	output.air = FLOAT[main.air[top]]
	output.aurora = 0.0
	if not land.is_empty():
		output.aurora = Lands.blend(x, z, func(_t: Dictionary, id: String) -> float:
			return 1.0 if id == "fiordes" else (0.55 if id == "serra" else 0.0)) * q[3]
	return output


static func _hour(i: int, q: Array) -> float:
	return _of4([HOURS[0][i], HOURS[1][i], HOURS[2][i], HOURS[3][i]], q)


static func weathers(x: float, z: float) -> Array:
	return CLIMES.get(Globe.land_of(x, z), OTHER).sky


static func wildlife(x: float, z: float, night: bool) -> Array:
	var land := Globe.land_of(x, z)
	var population: Array = WHO[land] if not land.is_empty() else (FAR_ if Globe.outside(x, z) else OLD)
	return population[1 if night else 0]
