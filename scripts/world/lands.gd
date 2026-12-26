extends "res://scripts/world/lands_data.gd"

const TerrainNoise = preload("res://scripts/world/noise.gd")
const SEA = 12.6
const MIX = 640.0

static var _last_land: Dictionary = {}
static var _last_river: Dictionary = {}
static var _ways: Array = _boxed(SPINES, 720)
static var _runs: Array = _boxed(RIVERS, 320)


static func _roll(x: float, z: float, f: float, o: float = 0.0) -> float:
	return TerrainNoise.fbm(x * f + o, z * f + o * 0.7)


static func _fine(x: float, z: float) -> float:
	return (TerrainNoise.vn(x * 0.05, z * 0.05 + 5) - 0.5) * 1.6


static func _steps(h: float, n: float, face: float = 0.75) -> float:
	var t := h / n
	var i := floorf(t)
	return n * (i + TerrainNoise.smooth(face, 1.0, t - i))


static func _pools(x: float, z: float, size: float, many: float, radius: float, o: float) -> float:
	var k := 0.0
	var i := floori(x / size)
	var j := floori(z / size)
	for a in range(-1, 2):
		for b in range(-1, 2):
			var p := i + a
			var q := j + b
			if TerrainNoise.vn(p * 7.31 + o + 0.5, q * 5.17 + 0.5) > many:
				continue
			var r := radius * (0.6 + TerrainNoise.vn(p * 3.7 + 9.5, q * 9.1 + o + 0.5) * 0.9)
			var d := TerrainNoise.hypot(
				x - (p + 0.25 + 0.5 * TerrainNoise.vn(p * 1.7 + 0.5, q * 2.3 + o)) * size,
				z - (q + 0.25 + 0.5 * TerrainNoise.vn(q * 1.9 + 0.5, p * 2.9 + o)) * size
			)
			d += (TerrainNoise.vn(x * 0.07, z * 0.07) - 0.5) * r * 0.7
			k = maxf(k, TerrainNoise.smooth(r, r * 0.55, d))
	return k


static func land_rise(id: String, x: float, z: float, s: float) -> float:
	match id:
		"terracos":
			return 5 + _steps(44 * TerrainNoise.smooth(0.40, 0.74, _roll(x, z, 0.0036, 3)), 4.4) + _fine(x, z) * 0.4
		"falesias":
			var c := s + (_roll(x, z, 0.012, 7) - 0.5) * 90
			return 2 + 25 * TerrainNoise.smooth(46, 74, c) + 12 * TerrainNoise.smooth(0.5, 0.72, _roll(x, z, 0.005, 1)) + _fine(x, z)
		"serra":
			var m := TerrainNoise.smooth(0.38, 0.62, _roll(x, z, 0.0022, 5))
			var p := _pools(x, z, 420, 0.4, 46, 3) * (1 - m)
			return lerpf(12 + 10 * _roll(x, z, 0.008, 2) + m * (22 + 105 * pow(TerrainNoise.ridge(x * 0.0058 + 4, z * 0.0058), 1.5)), -2.6, p)
		"gargantas":
			var n := _roll(x, z, 0.0052, 9)
			var k := TerrainNoise.smooth(0.445, 0.475, n) * 0.55 + TerrainNoise.smooth(0.53, 0.555, n) * 0.45
			return 4.5 + k * 52 + _steps(_roll(x, z, 0.02, 1) * 9, 3) * 0.7
		"lagos":
			return lerpf(5.5 + 17 * TerrainNoise.smooth(0.44, 0.72, _roll(x, z, 0.005, 6)) + _fine(x, z), -3, _pools(x, z, 260, 0.5, 74, 1))
		"vapor":
			return 8 + 26 * TerrainNoise.smooth(0.40, 0.70, _roll(x, z, 0.0055, 4)) + 7 * _roll(x, z, 0.02, 8) - 3 * _pools(x, z, 170, 0.35, 15, 5)
		"brejo":
			var n := _roll(x, z, 0.013, 2)
			return 0.1 + 5.4 * TerrainNoise.smooth(0.40, 0.56, n) + 7 * TerrainNoise.smooth(0.6, 0.8, _roll(x, z, 0.004, 8)) - 2.6 * TerrainNoise.smooth(0.40, 0.30, n)
		"aguas":
			return lerpf(5 + 24 * TerrainNoise.smooth(0.42, 0.7, _roll(x, z, 0.0045, 12)) + _fine(x, z), -2.6, _pools(x, z, 330, 0.3, 40, 7))
		"barro":
			var m := _roll(x, z, 0.0048, 20)
			return 4.5 + 34 * TerrainNoise.smooth(0.575, 0.60, m) + 8 * TerrainNoise.smooth(0.62, 0.64, m) + 3 * _roll(x, z, 0.014, 3) - 3.4 * TerrainNoise.smooth(0.05, 0.0, absf(TerrainNoise.vn(x * 0.006 + 3, z * 0.006) - 0.5))
		"gigantes":
			return 7 + 20 * _roll(x, z, 0.007, 14) + 13 * TerrainNoise.smooth(0.5, 0.66, _roll(x, z, 0.012, 5)) + _fine(x, z)
		"prados":
			return 5 + 13 * (0.5 + 0.5 * sin(x * 0.012 + 3 * _roll(x, z, 0.003, 1))) * TerrainNoise.smooth(0.3, 0.6, _roll(x, z, 0.004, 30)) + 8 * _roll(x, z, 0.006, 3) + _fine(x, z) * 0.5
		"sinos":
			return 7 + 30 * TerrainNoise.smooth(0.42, 0.8, _roll(x, z, 0.0034, 40)) + 5 * _roll(x, z, 0.018, 2)
		"bambuzal":
			return 6 + 22 * TerrainNoise.smooth(0.38, 0.72, _roll(x, z, 0.0062, 60)) + _fine(x, z)
		"cerejeiras":
			return lerpf(5 + 18 * TerrainNoise.smooth(0.42, 0.72, _roll(x, z, 0.0048, 70)) + _fine(x, z) * 0.6, -2.4, _pools(x, z, 300, 0.3, 30, 11))
		"petrea":
			return 6 + _steps(26 * TerrainNoise.smooth(0.40, 0.72, _roll(x, z, 0.006, 80)), 5.2, 0.7) + 3 * _roll(x, z, 0.02, 4)
		"salar":
			return 3.1 + 24 * TerrainNoise.smooth(0.60, 0.66, _roll(x, z, 0.0044, 90)) + 0.5 * TerrainNoise.vn(x * 0.03, z * 0.03)
		"mangue":
			var n := _roll(x, z, 0.016, 100)
			return 0.5 + 3.6 * TerrainNoise.smooth(0.42, 0.54, n) - 2.4 * TerrainNoise.smooth(0.42, 0.33, n) + 3 * TerrainNoise.smooth(0.6, 0.75, _roll(x, z, 0.005, 3))
		"fiordes":
			return lerpf(8 + 30 * TerrainNoise.smooth(0.42, 0.7, _roll(x, z, 0.005, 110)) + _fine(x, z), -4, TerrainNoise.smooth(0.055, 0.02, absf(TerrainNoise.vn(x * 0.0042 + 9, z * 0.0021 + 4) - 0.5)))
	return 0.0


static func _land_at(x: float, z: float) -> Dictionary:
	if not _last_land.is_empty() and x == _last_land.x and z == _last_land.z:
		return _last_land
	var u := x + (TerrainNoise.fbm(x * 0.0026 + 17, z * 0.0026) - 0.5) * 620 + (TerrainNoise.vn(x * 0.013 + 5, z * 0.013) - 0.5) * 90
	var v := z + (TerrainNoise.fbm(x * 0.0026, z * 0.0026 + 51) - 0.5) * 620 + (TerrainNoise.vn(x * 0.013, z * 0.013 + 29) - 0.5) * 90
	var ids := TERRAS.keys()
	var distances := PackedFloat64Array()
	var nearest := 1e9
	for id in ids:
		var d := 1e9
		for p: Array in TERRAS[id].at:
			d = minf(d, TerrainNoise.hypot(u - p[0], v - p[1]))
		distances.append(d)
		nearest = minf(nearest, d)
	var indices := PackedInt32Array()
	var weights := PackedFloat64Array()
	var first := 0
	var second := -1
	var total := 0.0
	for i in distances.size():
		var e := 1.0 - (distances[i] - nearest) / MIX
		if e <= 0.0:
			continue
		var weight := e * e * (3.0 - 2.0 * e)
		var j := weights.size()
		indices.append(i)
		weights.append(weight)
		total += weight
		if weight > weights[first]:
			second = first
			first = j
		elif j and (second < 0 or weight > weights[second]):
			second = j
	for i in weights.size():
		weights[i] /= total
	var a: String = ids[indices[first]]
	var b: String = ids[indices[second]] if second >= 0 else ""
	var k := weights[second] / (weights[first] + weights[second]) if second >= 0 else 0.0
	_last_land = {"x": x, "z": z, "a": a, "b": b, "k": k, "i": indices, "w": weights, "n": weights.size()}
	return _last_land


static func land_at(x: float, z: float) -> Dictionary:
	return _land_at(x, z).duplicate()


static func dominant(x: float, z: float) -> String:
	return _land_at(x, z).a


static func blend(x: float, z: float, sample: Callable) -> float:
	var l := _land_at(x, z)
	var ids := TERRAS.keys()
	var result := 0.0
	for i in l.n:
		var id: String = ids[l.i[i]]
		result += l.w[i] * float(sample.call(TERRAS[id], id))
	return result


static func lot(x: float, z: float, t: float) -> String:
	var l := _land_at(x, z)
	if l.n < 2:
		return l.a
	var r := clampf(t * 0.45 + (TerrainNoise.vn(x * 0.021 + 71, z * 0.021) * 1.5 - 0.25) * 0.55, 0.0, 0.9999)
	var i := 0
	while i < l.n - 1:
		r -= l.w[i]
		if r < 0:
			break
		i += 1
	return TERRAS.keys()[l.i[i]]


static func _near(path: Array, x: float, z: float) -> Array:
	var d := 1e18
	var w := 0.0
	for i in range(1, path.size()):
		var a: Array = path[i - 1]
		var b: Array = path[i]
		var ex: float = b[0] - a[0]
		var ez: float = b[1] - a[1]
		var t := TerrainNoise.segment_t(a[0], a[1], ex, ez, x, z)
		var p: float = x - a[0] - ex * t
		var q: float = z - a[1] - ez * t
		var r := p * p + q * q
		if r < d:
			d = r
			w = lerpf(a[2] if a.size() > 2 else 0, b[2] if b.size() > 2 else 0, t)
	return [sqrt(d), w]


static func _boxed(lines: Array, margin: float) -> Array:
	var boxes: Array = []
	for path: Array in lines:
		var xs := path.map(func(p: Array) -> float: return p[0])
		var zs := path.map(func(p: Array) -> float: return p[1])
		boxes.append({"p": path, "x0": xs.min() - margin, "x1": xs.max() + margin,
			"z0": zs.min() - margin, "z1": zs.max() + margin})
	return boxes


static func river(x: float, z: float) -> Dictionary:
	if not _last_river.is_empty() and x == _last_river.x and z == _last_river.z:
		return _last_river.duplicate()
	var d := 1e9
	var w := 0.0
	var u := NAN
	var v := NAN
	for box: Dictionary in _runs:
		if x < box.x0 or x > box.x1 or z < box.z0 or z > box.z1:
			continue
		if is_nan(u):
			var k := 1 - TerrainNoise.smooth(560, 380, TerrainNoise.hypot(x - 970, z - 3932))
			u = x + (TerrainNoise.fbm(x * 0.0065 + 3, z * 0.0065) - 0.47) * 170 * k
			v = z + (TerrainNoise.fbm(x * 0.0065, z * 0.0065 + 13) - 0.47) * 170 * k
		var r := _near(box.p, u, v)
		if r[0] < d:
			d = r[0]
			w = r[1] * (0.85 + 0.4 * TerrainNoise.vn(x * 0.02, z * 0.02))
	_last_river = {"x": x, "z": z, "d": d, "w": w}
	return _last_river.duplicate()


static func mountain_range(x: float, z: float, free: float = 1.0) -> float:
	if free <= 0.0:
		return 0.0
	var d := 720.0
	for box: Dictionary in _ways:
		if x >= box.x0 and x <= box.x1 and z >= box.z0 and z <= box.z1:
			d = minf(d, _near(box.p, x, z)[0])
	var u := d + (TerrainNoise.fbm(x * 0.005 + 77, z * 0.005) - 0.5) * 190
	var far := TerrainNoise.smooth(150, 640, u) * free
	if far <= 0.0:
		return 0.0
	var top := blend(x, z, func(t: Dictionary, _id: String) -> float: return t.high)
	var m := TerrainNoise.smooth(0.34, 0.60, TerrainNoise.fbm(x * 0.0013 + 41, z * 0.0013 + 7))
	if m * top < 0.01:
		return 0.0
	var wx := (TerrainNoise.vn(x * 0.004, z * 0.004) - 0.5) * 110
	var a := TerrainNoise.ridge((x + wx) * 0.0024 + 11, (z - wx) * 0.0024)
	var b := TerrainNoise.ridge(x * 0.0092 + 4, z * 0.0092 + 9)
	return far * m * top * (24 + 150 * a * a * (0.55 + 0.75 * b) * TerrainNoise.smooth(0.25, 0.75, a) + 12 * (b - 0.45))


static func rise(x: float, z: float, s: float, free: float = 1.0) -> float:
	var h := blend(x, z, func(_t: Dictionary, id: String) -> float: return land_rise(id, x, z, s))
	if h > 9:
		h += (TerrainNoise.ridge(x * 0.017 + 7, z * 0.017) - 0.5) * minf(9, (h - 9) * 0.32)
	h += mountain_range(x, z, free) * TerrainNoise.smooth(20, 260, s)
	var r := river(x, z)
	if r.d < 260:
		h = lerpf(h, 2.6 + (TerrainNoise.vn(x * 0.05, z * 0.05) - 0.5) * 1.6 + TerrainNoise.smooth(r.w + 8, 200, r.d) * 5, TerrainNoise.smooth(210, r.w + 14, r.d))
		h = lerpf(h, -3.4, TerrainNoise.smooth(r.w + 5, r.w - 4, r.d))
	return SEA + h


static func chill(x: float, z: float) -> float:
	return blend(x, z, func(t: Dictionary, _id: String) -> float: return t.get("cold", 0.0))
