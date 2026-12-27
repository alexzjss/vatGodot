extends "res://scripts/world/zones_data.gd"

const Land = preload("res://scripts/world/land.gd")
const TerrainNoise = preload("res://scripts/world/noise.gd")
const CRYPT_STEPS = 150
const CRYPT_FIRES = [[-3.9, -17, 1.1, 0.35], [-19, -45, 0.1, 0.6], [-8, -58, 1.1, 0.35],
	[9, -99, 0.1, 0.7], [21, -86, 0.1, 0.7], [13.4, -96.6, 0.95, 0.3], [16.6, -96.6, 0.95, 0.3]]

static var _crypt_points: Array = _make_crypt_points()
static var _hollow_ways: Array = _make_hollow_ways()


static func _centripetal_axis(a: float, b: float, c: float, d: float, dt0: float, dt1: float, dt2: float, t: float) -> float:
	var t1 := ((b - a) / dt0 - (c - a) / (dt0 + dt1) + (c - b) / dt1) * dt1
	var t2 := ((c - b) / dt1 - (d - b) / (dt1 + dt2) + (d - c) / dt2) * dt1
	return b + t1 * t + (-3 * b + 3 * c - 2 * t1 - t2) * t * t + (2 * b - 2 * c + t1 + t2) * t * t * t


static func _make_crypt_points() -> Array:
	var points: Array = []
	for j in CRYPT_STEPS + 1:
		var q := float(j) / CRYPT_STEPS * (TP.size() - 1)
		var i := mini(int(q), TP.size() - 2)
		var t := q - i
		var b: Array = TP[i]
		var c: Array = TP[i + 1]
		var a: Array = TP[i - 1] if i else [2 * b[0] - c[0], 2 * b[1] - c[1]]
		var d: Array = TP[i + 2] if i + 2 < TP.size() else [2 * c[0] - b[0], 2 * c[1] - b[1]]
		var dt0 := sqrt(TerrainNoise.hypot(b[0] - a[0], b[1] - a[1]))
		var dt1 := sqrt(TerrainNoise.hypot(c[0] - b[0], c[1] - b[1]))
		var dt2 := sqrt(TerrainNoise.hypot(d[0] - c[0], d[1] - c[1]))
		points.append([_centripetal_axis(a[0], b[0], c[0], d[0], dt0, dt1, dt2, t),
			_centripetal_axis(a[1], b[1], c[1], d[1], dt0, dt1, dt2, t), lerpf(b[2], c[2], TerrainNoise.smooth(0, 1, t))])
	return points


static func crypt_points() -> Array:
	return _crypt_points.duplicate(true)


static func crypt_near(x: float, z: float) -> Array:
	var best := 1e9
	var k := 0
	for i in _crypt_points.size():
		var p: Array = _crypt_points[i]
		var dx: float = p[0] - x
		var dz: float = p[1] - z
		var d := dx * dx + dz * dz
		if d < best:
			best = d
			k = i
	return [_crypt_points[k].duplicate(), sqrt(best)]


static func _make_hollow_ways() -> Array:
	var ways: Array = []
	for edge: Array in WAY:
		var a: Array = ISLE[edge[0]]
		var b: Array = ISLE[edge[1]]
		var dx: float = b[0] - a[0]
		var dz: float = b[1] - a[1]
		var l := TerrainNoise.hypot(dx, dz)
		var u := dx / l
		var v := dz / l
		ways.append({
			"p": [a[0] + u * (a[2] - 0.8), a[1] + v * (a[2] - 0.8), a[3]],
			"q": [b[0] - u * (b[2] - 0.8), b[1] - v * (b[2] - 0.8), b[3]], "w": 1.75,
		})
	return ways


static func hollow_ways() -> Array:
	return _hollow_ways.duplicate(true)


static func hollow_height(x: float, z: float) -> float:
	var h := -300.0
	for i: Array in ISLE:
		if TerrainNoise.hypot(x - i[0], z - i[1]) < i[2] + 0.1:
			h = maxf(h, i[3])
	if h > -200:
		return h
	for w: Dictionary in _hollow_ways:
		var ex: float = w.q[0] - w.p[0]
		var ez: float = w.q[1] - w.p[1]
		var k := TerrainNoise.segment_t(w.p[0], w.p[1], ex, ez, x, z)
		if TerrainNoise.hypot(x - w.p[0] - ex * k, z - w.p[1] - ez * k) < w.w:
			h = maxf(h, lerpf(w.p[2], w.q[2], k))
	return h


static func offset(zone: String) -> Vector2:
	match zone:
		"plaza":
			return Vector2(Land.PLACE.city.x, Land.PLACE.city.z)
		"overlook":
			return Vector2(30, 358)
	return Vector2.ZERO


static func height(zone: String, x: float, z: float) -> float:
	match zone:
		"land":
			return Land.floor(x, z)
		"plaza", "overlook":
			var shift := offset(zone)
			return Land.ground(x + shift.x, z + shift.y)
		"hollow":
			return hollow_height(x, z)
		"tunnel", "prairie":
			return 0.0
	return NAN


static func hold(zone: String, p: Vector3, radius: float = 0.4) -> Vector3:
	match zone:
		"tunnel":
			var pair := crypt_near(p.x, p.z)
			var q: Array = pair[0]
			var d: float = pair[1]
			var w: float = q[2] + 0.1 - radius
			if d > w:
				p.x = q[0] + (p.x - q[0]) / d * w
				p.z = q[1] + (p.z - q[1]) / d * w
			p.z = minf(p.z, 3.6)
		"prairie":
			var r := TerrainNoise.hypot(p.x, p.z - 20)
			if r > 150:
				p.x *= 150 / r
				p.z = 20 + (p.z - 20) * 150 / r
			p.z = maxf(p.z, FRONT + 3.4 if p.x > -7.2 and p.x < 7.2 else -200)
			var x: float = p.x - TREE.x
			var z: float = p.z - TREE.z
			var d := TerrainNoise.hypot(x, z)
			if d > 0 and d < 1:
				p.x = TREE.x + x / d
				p.z = TREE.z + z / d
	return p


static func camera_hold(zone: String, p: Vector3) -> Vector3:
	if zone == "tunnel":
		p = hold(zone, p, 0.1)
		p.y = minf(p.y, 2.0 + crypt_near(p.x, p.z)[0][2] * 0.24)
	return p


static func fires(zone: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if zone == "tunnel":
		for f: Array in CRYPT_FIRES:
			out.append({"x": f[0], "z": f[1], "y": f[2], "s": f[3], "c": "fire"})
	elif zone == "hollow":
		for i in [1, 3, 5, 7]:
			var p: Array = ISLE[i]
			out.append({"x": p[0] + p[2] * 0.6, "z": p[1] - p[2] * 0.5, "y": p[3], "s": 1, "c": "violet"})
		for i in 4:
			out.append({"x": sin(i * 1.57 + 0.8) * 16.4, "z": cos(i * 1.57 + 0.8) * 16.4, "y": 0, "s": 1.6, "c": "violet"})
	return out
