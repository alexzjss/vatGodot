extends "res://scripts/world/land_data.gd"

const TerrainNoise = preload("res://scripts/world/noise.gd")
const Globe = preload("res://scripts/world/globe.gd")
const N = 280
const NZ = 500
const STEP = 4.0
const HALF = 560.0
const ZMAX = 1440.0
const SOUTH = 500.0
const FLOOR = 60.0
const WATER = 12.6
const CHUNK = 64
const KEEP = {"pieces": 90}

static var _grid := PackedFloat32Array()
static var _whole := PackedFloat32Array()
static var _pieces: Dictionary = {}


static func vn(x: float, z: float) -> float:
	return TerrainNoise.vn(x, z)


static func fbm(x: float, z: float, octaves: int = 4) -> float:
	return TerrainNoise.fbm(x, z, octaves)


static func along(path: Array, x: float, z: float) -> Dictionary:
	var d := 1e9
	var w := 0.0
	var px := 0.0
	var pz := 0.0
	for i in range(1, path.size()):
		var a: Array = path[i - 1]
		var b: Array = path[i]
		var ax: float = a[0]
		var az: float = a[1]
		var ex: float = b[0] - ax
		var ez: float = b[1] - az
		var t := TerrainNoise.segment_t(ax, az, ex, ez, x, z)
		var q := TerrainNoise.hypot(x - ax - ex * t, z - az - ez * t)
		if q < d:
			d = q
			w = lerpf(a[2] if a.size() > 2 else 0, b[2] if b.size() > 2 else 0, t)
			px = ax + ex * t
			pz = az + ez * t
	return {"d": d, "w": w, "px": px, "pz": pz}


static func ravine(x: float, z: float) -> float:
	if z < SOUTH or x < 80:
		return 0.0
	var k := 0.0
	var n := (vn(x * 0.09, z * 0.09) - 0.5) * 7
	for path: Array in RAVINES:
		var r := along(path, x, z)
		k = maxf(k, TerrainNoise.smooth(r.w + 5, r.w - 2, r.d + n))
	return k * TerrainNoise.smooth(5.5, 9, along(BRIDGE, x, z).d) if k else 0.0


static func wet(x: float, z: float) -> float:
	if Globe.outside(x, z):
		return 1.0 if Globe.height(x, z) < WATER else 0.0
	if z < SOUTH + 300:
		return 0.0
	var r := along(RIVER, x, z)
	var k := TerrainNoise.smooth(9, 0, r.d - r.w)
	for lake: Array in LAKES:
		k = maxf(k, TerrainNoise.smooth(9, 0, TerrainNoise.hypot(x - lake[0], z - lake[1]) - lake[2] + (vn(x * 0.1, z * 0.1) - 0.5) * 8))
	return k


static func beyond(x: float, z: float) -> float:
	if z < 840 or x > 90:
		return -1e3
	for i in range(1, SCAR.size()):
		var a: Array = SCAR[i - 1]
		var b: Array = SCAR[i]
		if z >= a[1] and z <= b[1]:
			return lerpf(a[0], b[0], (z - a[1]) / (b[1] - a[1])) - x
	return SCAR[0][0] - x - (SCAR[0][1] - z) * 1.5 if z < SCAR[0][1] else -1e3


static func road(x: float, z: float) -> Dictionary:
	if Globe.outside(x, z):
		return Globe.road(x, z)
	var d := 1e9
	var h := 0.0
	var w := 0.0
	for r: Dictionary in ROADS:
		for i in range(1, r.p.size()):
			var a: Array = r.p[i - 1]
			var b: Array = r.p[i]
			var ax: float = a[0]
			var az: float = a[1]
			var bx: float = b[0]
			var bz: float = b[1]
			if x < minf(ax, bx) - d or x > maxf(ax, bx) + d or z < minf(az, bz) - d or z > maxf(az, bz) + d:
				continue
			var ex := bx - ax
			var ez := bz - az
			var t := TerrainNoise.segment_t(ax, az, ex, ez, x, z)
			var q := TerrainNoise.hypot(x - ax - ex * t, z - az - ez * t)
			if q < d:
				d = q
				h = lerpf(a[2], b[2], t)
				w = r.w
	return {"d": d, "h": h, "w": w}


static func cliff(x: float) -> float:
	return 322 + 20 * sin(x * 0.013 + 1) + 16 * (vn(x * 0.02, 3) - 0.5) * 2


static func cold(x: float, z: float) -> float:
	if Globe.outside(x, z):
		return Globe.cold(x, z)
	return clampf(TerrainNoise.smooth(150, 235, x + (z - 60) * 0.18 + (fbm(x * 0.02, z * 0.02) - 0.5) * 60) * TerrainNoise.smooth(-150, -60, z + (fbm(x * 0.03 + 9, z * 0.03) - 0.5) * 50) * TerrainNoise.smooth(330, 250, z), 0.0, 1.0)


static func wood(x: float, z: float) -> float:
	if Globe.outside(x, z):
		return Globe.wood(x, z)
	if z > SOUTH:
		return _wood_south(x, z)
	var k := TerrainNoise.smooth(0.36, 0.56, fbm(x * 0.011 + 4, z * 0.011 + 8)) * 0.75
	k = maxf(k, TerrainNoise.smooth(190, 90, TerrainNoise.hypot(x + 60, (z - 110) * 1.15)))
	k = maxf(k, TerrainNoise.smooth(110, 50, TerrainNoise.hypot(x + 170, z - 40)))
	k = maxf(k, TerrainNoise.smooth(90, 40, TerrainNoise.hypot(x - 130, z - 40)) * 0.8)
	for id in PLACE:
		var p: Dictionary = PLACE[id]
		k *= TerrainNoise.smooth(p.r + (34 if id == "tree" else 2), p.r + (96 if id == "tree" else 24), TerrainNoise.hypot(x - p.x, z - p.z))
	return k * TerrainNoise.smooth(-300, -240, z + 60)


static func _wood_south(x: float, z: float) -> float:
	var n := (fbm(x * 0.025 + 7, z * 0.025) - 0.5) * 0.55
	var k := TerrainNoise.smooth(1.12, 0.78, TerrainNoise.hypot((x + 20) / 250, (z - 700) / 165) + n)
	k = maxf(k, TerrainNoise.smooth(0.56, 0.70, fbm(x * 0.017 + 31, z * 0.017 + 2)) * 0.7)
	for id in ["tower", "oak", "shrine"]:
		var p: Dictionary = PLACE[id]
		k *= TerrainNoise.smooth(p.r + 4, p.r + 22, TerrainNoise.hypot(x - p.x, z - p.z))
	for p: Array in [[20, 648], [-96, 800], [130, 742]]:
		k *= TerrainNoise.smooth(13, 24, TerrainNoise.hypot(x - p[0], z - p[1]))
	return k * TerrainNoise.smooth(SOUTH + 30, SOUTH + 90, z) * (1 - wet(x, z)) * TerrainNoise.smooth(0, -25, beyond(x, z)) * (1 - ravine(x, z))


static func _south(x: float, z: float) -> float:
	var h := 14 + (fbm(x * 0.011 + 9, z * 0.011) - 0.5) * 11 + (fbm(x * 0.04, z * 0.04 + 5) - 0.5) * 3.4
	var ran := TerrainNoise.ridge(x * 0.0095 + 11, z * 0.0095)
	var w := TerrainNoise.smooth(-205, -345, x + (fbm(z * 0.014, 21) - 0.5) * 70 + TerrainNoise.smooth(820, 1000, z) * 110) * TerrainNoise.smooth(1120, 920, z)
	h += w * (44 + 118 * ran) * TerrainNoise.smooth(1040, 760, z) + w * 16 * ran
	var rim := maxf(TerrainNoise.smooth(405, 545, absf(x) + (fbm(z * 0.012, 7) - 0.5) * 60), TerrainNoise.smooth(1345, 1435, z + (fbm(x * 0.012, 13) - 0.5) * 60))
	h += rim * (40 + 80 * ran) * _jag(x, z, maxf(TerrainNoise.smooth(440, 525, absf(x)), TerrainNoise.smooth(1365, 1425, z)))
	var b := beyond(x, z)
	if b > -6:
		h += TerrainNoise.smooth(-6, 16, b) * (34 + 62 * TerrainNoise.ridge(x * 0.011, z * 0.011) + 14 * TerrainNoise.ridge(x * 0.035, z * 0.035))
	return h


static func _jag(x: float, z: float, out: float) -> float:
	return lerpf(1, 0.12 + 1.35 * TerrainNoise.smooth(0.34, 0.66, fbm(x * 0.0065 + 17, z * 0.0065 + 5)), out)


static func _raw(x: float, z: float, solid: bool = false) -> float:
	var h := 15 + (fbm(x * 0.0085, z * 0.0085) - 0.5) * 26 + (fbm(x * 0.035 + 40, z * 0.035) - 0.5) * 5
	var e := maxf(TerrainNoise.smooth(395, 545, absf(x) + (fbm(z * 0.012, 7) - 0.5) * 60), TerrainNoise.smooth(-345, -520, z + (fbm(x * 0.012, 3) - 0.5) * 60))
	var ran := TerrainNoise.ridge(x * 0.0085 + 3, z * 0.0085)
	h += e * (60 + 120 * ran) * _jag(x, z, TerrainNoise.smooth(440, 525, maxf(absf(x), 30 - z)))
	h += TerrainNoise.smooth(150, 40, TerrainNoise.hypot(x + 400, z + 250)) * 40 * ran
	var d := TerrainNoise.hypot(x, (z - 418) * 0.82) + (fbm(x * 0.04, z * 0.04) - 0.5) * 34
	h = maxf(h, 80 * TerrainNoise.smooth(150, 14, d) + (TerrainNoise.ridge(x * 0.03, z * 0.03) - 0.5) * 14 * TerrainNoise.smooth(12, 60, d))
	var c := cliff(x)
	var over := TerrainNoise.smooth(c, c + 26, z)
	var keep := TerrainNoise.smooth(125, 75, absf(x) + (fbm(z * 0.03, 5) - 0.5) * 30)
	var far := TerrainNoise.smooth(SOUTH - 6, SOUTH + 30, z + (fbm(x * 0.02, 9) - 0.5) * 44)
	h = lerpf(h, -90, over * (1 - keep) * (1 - far))
	if far > 0:
		h = lerpf(h, _south(x, z), maxf(far * (1 - keep), TerrainNoise.smooth(SOUTH + 10, SOUTH + 90, z)))
	for id in PLACE:
		var p: Dictionary = PLACE[id]
		d = TerrainNoise.hypot(x - p.x, z - p.z)
		var out: float = 34 if id == "start" else p.r + (26 if id == "castle" else 46)
		if d < out:
			h = lerpf(h, p.h, TerrainNoise.smooth(out, p.r, d))
	var k := wet(x, z)
	if k:
		h = lerpf(h, WATER - 2.6, k)
	var r := road(x, z)
	if r.d < 26:
		h = lerpf(h, r.h, TerrainNoise.smooth(r.w + 20, r.w + 1.5, r.d))
	k = ravine(x, z)
	if k:
		h = lerpf(h, -30 + 6 * vn(x * 0.08, z * 0.08), k)
	if not solid and in_pass(x, z):
		h = minf(h, FLOOR)
	return h


static func in_pass(x: float, z: float, by: float = 0.0) -> bool:
	if z < 350 or z > 490 or absf(x) > 60:
		return false
	var p := along(PASS, x, z)
	return p.d < p.w + by


static func _old_corner(i: int, j: int) -> float:
	if _grid.is_empty():
		_grid.resize((N + 1) * (NZ + 1))
		_grid.fill(NAN)
	var k := j * (N + 1) + i
	if is_nan(_grid[k]):
		_grid[k] = _raw(i * STEP - HALF, j * STEP - HALF)
	return _grid[k]


static func heights() -> PackedFloat32Array:
	for j in NZ + 1:
		for i in N + 1:
			_old_corner(i, j)
	return _grid


static func crest() -> PackedFloat32Array:
	if _whole.is_empty():
		_whole = heights().duplicate()
		for j in range(ceili((350 + HALF) / STEP), floori((490 + HALF) / STEP) + 1):
			for i in range(ceili((-60 + HALF) / STEP), floori((60 + HALF) / STEP) + 1):
				var x := i * STEP - HALF
				var z := j * STEP - HALF
				if in_pass(x, z):
					_whole[j * (N + 1) + i] = _raw(x, z, true)
	return _whole


static func roofed(i: int, j: int) -> bool:
	var cut := false
	for b in 2:
		for a in 2:
			var x := (i + a) * STEP - HALF
			var z := (j + b) * STEP - HALF
			if not in_pass(x, z):
				continue
			cut = true
			var corner := PackedFloat32Array([_raw(x, z, true)])
			if corner[0] < FLOOR + 9.5:
				return false
	return cut


static func covered(x: float, z: float) -> bool:
	return in_pass(x, z, 4) and roofed(floori((x + HALF) / STEP), floori((z + HALF) / STEP))


static func beyond_edge(x: float, z: float) -> float:
	var d := TerrainNoise.hypot(x - clampf(x, -HALF, HALF), z - clampf(z, -HALF, ZMAX))
	var h := Globe.height(x, z)
	if d < 700:
		var bend := TerrainNoise.smooth(0, 90, d) * 330
		var u := clampf(x + (fbm(x * 0.009 + 5, z * 0.009) - 0.47) * bend, -HALF, HALF)
		var v := clampf(z + (fbm(x * 0.009, z * 0.009 + 23) - 0.47) * bend, -HALF, ZMAX)
		var reach := 90 + 1150 * clampf(fbm(x * 0.006 + 61, z * 0.006) - 0.2, 0, 0.5)
		var e := _old_corner(roundi((u + HALF) / STEP), roundi((v + HALF) / STEP))
		e = lerpf(e, maxf(e, WATER + 4), TerrainNoise.smooth(0, 70, d))
		h = lerpf(e, h, TerrainNoise.smooth(0, reach, d))
		if e > 32:
			var k := TerrainNoise.smooth(0, 90, d) * TerrainNoise.smooth(700, 180, d) * TerrainNoise.smooth(32, 75, e) * TerrainNoise.smooth(0.50, 0.72, fbm(x * 0.0055 + 3, z * 0.0055 + 31))
			if k > 0:
				for p: Dictionary in Globe.nearby(x, z):
					if not p.has("old"):
						var f: float = p.get("story", {}).get("edge", p.get("sight", {}).get("flat", 90)) + 50
						k *= TerrainNoise.smooth(f, f + 140, TerrainNoise.hypot(x - p.x, z - p.z))
			h += k * 105 * TerrainNoise.ridge(x * 0.009, z * 0.009)
	var r := Globe.road(x, z)
	if r.d < 26 and not r.over:
		h = lerpf(h, r.h, TerrainNoise.smooth(r.w + 20, r.w + 1.5, r.d) * TerrainNoise.smooth(0, 30, d))
	return h


static func _corner(i: int, j: int) -> float:
	if i >= 0 and i <= N and j >= 0 and j <= NZ:
		return _old_corner(i, j)
	var y := PackedFloat32Array([beyond_edge(i * STEP - HALF, j * STEP - HALF)])
	return y[0]


static func piece(a: int, b: int) -> PackedFloat32Array:
	var k := a * 8192 + b
	if _pieces.has(k):
		return _pieces[k]
	var h := PackedFloat32Array()
	var w := CHUNK + 1
	h.resize(w * w)
	for j in w:
		for i in w:
			h[j * w + i] = _corner(a * CHUNK + i, b * CHUNK + j)
	if _pieces.size() > KEEP.pieces:
		_pieces.erase(_pieces.keys()[0])
	_pieces[k] = h
	return h


## A diagonal (0, 1)–(1, 0) é a mesma para consulta, malha e colisão.
static func ground(x: float, z: float) -> float:
	var u := (x + HALF) / STEP
	var v := (z + HALF) / STEP
	var oi := 0
	var oj := 0
	if Globe.outside(x, z):
		oi = floori(u / CHUNK) * CHUNK
		oj = floori(v / CHUNK) * CHUNK
		u = clampf(u - oi, 0, CHUNK - 1e-4)
		v = clampf(v - oj, 0, CHUNK - 1e-4)
	else:
		u = clampf(u, 0, N - 1e-4)
		v = clampf(v, 0, NZ - 1e-4)
	var i := int(u) + oi
	var j := int(v) + oj
	var a := u - int(u)
	var b := v - int(v)
	var q := _corner(i + 1, j)
	var r := _corner(i, j + 1)
	if a + b <= 1:
		var h := _corner(i, j)
		return h + (q - h) * a + (r - h) * b
	var h := _corner(i + 1, j + 1)
	return h + (r - h) * (1 - a) + (q - h) * (1 - b)


static func floor(x: float, z: float) -> float:
	var g := ground(x, z)
	return maxf(g, Globe.deck(x, z)) if Globe.outside(x, z) else g


static func normal(x: float, z: float, e: float = 3.0) -> Vector3:
	return Vector3(ground(x - e, z) - ground(x + e, z), 2 * e, ground(x, z - e) - ground(x, z + e)).normalized()


static func region(x: float, z: float) -> String:
	if Globe.outside(x, z):
		return Globe.region(x, z)
	for id in ["start", "farm", "castle", "snow", "city", "tower", "oak", "shrine"]:
		var p: Dictionary = PLACE[id]
		if TerrainNoise.hypot(x - p.x, z - p.z) < p.r + 14:
			return id
	if z > SOUTH:
		if x > 100 and z < 950:
			for path: Array in RAVINES:
				if along(path, x, z).d < 55:
					return "ravines"
		return "hunt" if wood(x, z) > 0.3 or TerrainNoise.hypot((x + 20) / 250, (z - 700) / 165) < 1 else "meadow"
	if TerrainNoise.hypot(x, z + 140) < 178:
		return "ruins"
	if cold(x, z) > 0.5:
		return "white"
	if z > 250 and absf(x) < 110:
		return "start"
	return "wood" if wood(x, z) > 0.3 else "heath"
