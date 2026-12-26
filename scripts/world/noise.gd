extends RefCounted

const MASK = 0xffffffff


static func smooth(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func hypot(x: float, z: float) -> float:
	return sqrt(x * x + z * z)


static func _hash(x: int, z: int) -> float:
	var n := (x * 374761393 + z * 668265263) & MASK
	n = ((n ^ (n >> 13)) * 1274126177) & MASK
	return float(n ^ (n >> 16)) / 4294967295.0


static func vn(x: float, z: float) -> float:
	var i := floori(x)
	var j := floori(z)
	var f := x - i
	var g := z - j
	var u := f * f * (3.0 - 2.0 * f)
	var v := g * g * (3.0 - 2.0 * g)
	return lerpf(lerpf(_hash(i, j), _hash(i + 1, j), u), lerpf(_hash(i, j + 1), _hash(i + 1, j + 1), u), v)


static func fbm(x: float, z: float, octaves: int = 4) -> float:
	var result := 0.0
	var amplitude := 0.5
	for i in octaves:
		result += amplitude * vn(x, z)
		x = x * 2.03 + 17.1
		z = z * 2.03 + 9.2
		amplitude *= 0.5
	return result


static func ridge(x: float, z: float) -> float:
	var result := 0.0
	var amplitude := 0.5
	for i in 4:
		result += amplitude * (1.0 - absf(vn(x, z) * 2.0 - 1.0))
		x = x * 2.1 + 5.3
		z = z * 2.1 + 3.7
		amplitude *= 0.5
	return result


static func segment_t(ax: float, az: float, ex: float, ez: float, x: float, z: float) -> float:
	var square := ex * ex + ez * ez
	return clampf(((x - ax) * ex + (z - az) * ez) / square, 0.0, 1.0) if square else 0.0
