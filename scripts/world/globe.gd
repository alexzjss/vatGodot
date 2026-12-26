extends "res://scripts/world/globe_data.gd"

const TerrainNoise = preload("res://scripts/world/noise.gd")
const Lands = preload("res://scripts/world/lands.gd")
const Great = preload("res://scripts/world/great_ground.gd")
const DEG = 200.0
const LON0 = -60.0
const LAT0 = -14.0
const MID = 440.0
const WORLD = {"x0": -24400, "x1": 48400, "z0": -19160, "z1": 16840}
const RECT = {"x0": -560, "x1": 560, "z0": -560, "z1": 1440}
const SEA = 12.6
const CG = 100.0
const GW = 729
const GH = 361
const BIG = 256.0
const R_CELL = 128.0
const HIGH = {"vento": [70, 0.56], "metal": [52, 0.58], "agua": [66, 0.55], "terra": [58, 0.57],
	"natureza": [46, 0.60], "fogo": [80, 0.52], "gelo": [62, 0.55]}
const WOODS = {"vento": 0.5, "metal": 0.85, "agua": 0.7, "terra": 0.16, "natureza": 1.0, "fogo": 0.12, "gelo": 0.05}

static var _shore_dist := PackedFloat32Array()
static var _shore_nations: Dictionary = {}
static var _places_by_id: Dictionary = {}
static var _cells: Dictionary = {}
static var _lanes: Dictionary = {}
static var _spans: Dictionary = {}
static var _snowy: Array = []


static func at(lon: float, lat: float) -> Vector2:
	return Vector2((lon - LON0) * DEG, MID - (lat - LAT0) * DEG)


static func lonlat(x: float, z: float) -> Vector2:
	return Vector2(x / DEG + LON0, _latitude(z))


static func _latitude(z: float) -> float:
	return LAT0 - (z - MID) / DEG


static func outside(x: float, z: float) -> bool:
	return x < RECT.x0 or x > RECT.x1 or z < RECT.z0 or z > RECT.z1


static func _inside(p: Array, x: float, z: float) -> bool:
	var inside := false
	var j := p.size() - 1
	for i in p.size():
		var a: Array = p[i]
		var b: Array = p[j]
		if (a[1] > z) != (b[1] > z) and x < (b[0] - a[0]) * (z - a[1]) / (b[1] - a[1]) + a[0]:
			inside = not inside
		j = i
	return inside


static func _coast(x: float, z: float) -> Array:
	var d := 1e9
	var nation := ""
	for c: Dictionary in CONTINENTS:
		var dx := maxf(maxf(c.x0 - x, x - c.x1), 0.0)
		var dz := maxf(maxf(c.z0 - z, z - c.z1), 0.0)
		if dx * dx + dz * dz >= d:
			continue
		var p: Array = c.p
		var q := 1e9
		var j := p.size() - 1
		for i in p.size():
			var ax: float = p[j][0]
			var az: float = p[j][1]
			var ex: float = p[i][0] - ax
			var ez: float = p[i][1] - az
			var t := TerrainNoise.segment_t(ax, az, ex, ez, x, z)
			var a := x - ax - ex * t
			var b := z - az - ez * t
			q = minf(q, a * a + b * b)
			j = i
		if _inside(p, x, z):
			return [sqrt(q), c.nation]
		if q < d:
			d = q
			nation = c.nation
	return [-sqrt(d), nation]


static func _corner(k: int) -> float:
	if _shore_dist.is_empty():
		_shore_dist.resize(GW * GH)
	if not _shore_nations.has(k):
		var c := _coast(WORLD.x0 + (k % GW) * CG, WORLD.z0 + floorf(float(k) / GW) * CG)
		_shore_dist[k] = c[0]
		_shore_nations[k] = c[1]
	return _shore_dist[k]


static func inland(x: float, z: float) -> float:
	var u := clampf((x - WORLD.x0) / CG, 0, GW - 1.001)
	var v := clampf((z - WORLD.z0) / CG, 0, GH - 1.001)
	var i := int(u)
	var j := int(v)
	var a := u - i
	var b := v - j
	var k := j * GW + i
	return lerpf(lerpf(_corner(k), _corner(k + 1), a), lerpf(_corner(k + GW), _corner(k + GW + 1), a), b) + (TerrainNoise.fbm(x * 0.0042 + 3, z * 0.0042) - 0.5) * 260 + (TerrainNoise.vn(x * 0.017, z * 0.017 + 3) - 0.5) * 44


static func nation_at(x: float, z: float) -> String:
	var k := roundi(clampf((z - WORLD.z0) / CG, 0, GH - 1)) * GW + roundi(clampf((x - WORLD.x0) / CG, 0, GW - 1))
	_corner(k)
	return _shore_nations[k]


static func _cell(i: int, j: int) -> int:
	return i * 8192 + j


static func _index_rect(index: Dictionary, size: float, min_x: float, min_z: float, max_x: float, max_z: float, value: Variant) -> void:
	for i in range(floori(min_x / size), floori(max_x / size) + 1):
		for j in range(floori(min_z / size), floori(max_z / size) + 1):
			var key := _cell(i, j)
			if not index.has(key):
				index[key] = []
			index[key].append(value)


static func _index_places() -> void:
	if not _places_by_id.is_empty():
		return
	for p: Dictionary in PLACES + MARKS:
		_places_by_id[p.cod] = p
		var e := 370.0 if p.nacao == "natureza" else 150.0
		if p.has("great"):
			e = p.great.R + 10.0
		elif p.has("story"):
			e = maxf(p.story.edge, p.story.get("reach", 340)) + 10.0
			if p.story.get("cold", 0):
				_snowy.append(p)
		elif p.has("sight"):
			e = 270.0
		_index_rect(_cells, BIG, p.x - e, p.z - e, p.x + e, p.z + e, p)


static func place_of(id: String) -> Dictionary:
	_index_places()
	return _places_by_id.get(id, {})


static func nearby(x: float, z: float) -> Array:
	_index_places()
	return _cells.get(_cell(floori(x / BIG), floori(z / BIG)), []).duplicate()


static func spot_at(x: float, z: float, radius: float = 100.0) -> Dictionary:
	var best: Dictionary = {}
	var k := 1.0
	for p: Dictionary in nearby(x, z):
		if p.has("old"):
			continue
		var r := radius
		if p.has("great"):
			r = p.great.near
		elif p.has("story"):
			r = p.story.flat + 40
		elif p.has("sight"):
			r = p.sight.flat + 22
		var q := TerrainNoise.hypot(x - p.x, z - p.z) / r
		if q < k:
			k = q
			best = p
	return best


static func great_at(x: float, z: float) -> Dictionary:
	var best: Dictionary = {}
	var k := 1.0
	for p: Dictionary in nearby(x, z):
		if not p.has("great"):
			continue
		var q: float = TerrainNoise.hypot(x - p.x, z - p.z) / p.great.R
		if q < k:
			k = q
			best = p
	return best


static func _wild(x: float, z: float, free: float) -> float:
	var s := inland(x, z)
	if s < 0:
		return SEA - 1.6 - minf(13, -s * 0.05)
	var id := nation_at(x, z)
	if id == "natureza":
		return lerpf(SEA - 1.4, Lands.rise(x, z, s, free), TerrainNoise.smooth(0, 60, s))
	var pair: Array = HIGH.get(id, HIGH.natureza)
	var m := TerrainNoise.smooth(pair[1], pair[1] + 0.17, TerrainNoise.fbm(x * 0.0013 + 41, z * 0.0013 + 7))
	var h := SEA + 3.4 + (TerrainNoise.fbm(x * 0.011 + 9, z * 0.011) - 0.5) * 9 + (TerrainNoise.fbm(x * 0.04, z * 0.04 + 5) - 0.5) * 2.6
	if m:
		h += m * pair[0] * (0.25 + 1.5 * TerrainNoise.ridge(x * 0.0075 + 11, z * 0.0075))
	return lerpf(SEA - 1.4, h, TerrainNoise.smooth(0, 80, s))


static func height(x: float, z: float) -> float:
	var places := nearby(x, z)
	var free := 1.0
	for p: Dictionary in places:
		if p.has("sight"):
			free = minf(free, TerrainNoise.smooth(p.sight.flat + 30, 260, TerrainNoise.hypot(x - p.x, z - p.z)))
		elif p.nacao == "natureza" and not p.has("old") and not p.has("story") and not p.has("great"):
			free = minf(free, TerrainNoise.smooth(100, 360, TerrainNoise.hypot(x - p.x, z - p.z)))
	var h := _wild(x, z, free)
	for p: Dictionary in places:
		if p.has("old"):
			continue
		var d := TerrainNoise.hypot(x - p.x, z - p.z)
		if p.has("sight"):
			var f: float = p.sight.flat
			if d < f + 42:
				h = lerpf(h, p.h, TerrainNoise.smooth(f + 42, f, d))
		elif p.has("great"):
			if d < p.great.R:
				h = Great.shape(p.cod, x - p.x, z - p.z, h)
		elif p.has("story"):
			if d < p.story.edge:
				h = lerpf(h, p.h, TerrainNoise.smooth(p.story.edge, p.story.flat, d))
			h = Great.shape(p.cod, x - p.x, z - p.z, h)
		else:
			if d < 105:
				h = lerpf(h, p.h, TerrainNoise.smooth(105, 46, d))
			if p.kind == "lake":
				h = lerpf(h, SEA - 2.6, TerrainNoise.smooth(30, 14, TerrainNoise.hypot(x - p.x - 52, z - p.z + 24) + (TerrainNoise.vn(x * 0.1, z * 0.1) - 0.5) * 8))
	return h


static func _index_roads() -> void:
	if not _lanes.is_empty():
		return
	for r: Dictionary in ROADS:
		for i in range(1, r.p.size()):
			var a: Array = r.p[i - 1]
			var b: Array = r.p[i]
			_index_rect(_lanes, R_CELL, minf(a[0], b[0]) - 32, minf(a[1], b[1]) - 32,
				maxf(a[0], b[0]) + 32, maxf(a[1], b[1]) + 32, [a, b, r.w])
	for b: Dictionary in BRIDGES:
		_index_rect(_spans, BIG, b.x - 60, b.z - 60, b.x + 60, b.z + 60, b)


static func road(x: float, z: float) -> Dictionary:
	_index_roads()
	var d := 1e9
	var h := 0.0
	var w := 0.0
	var over := 0
	for segment: Array in _lanes.get(_cell(floori(x / R_CELL), floori(z / R_CELL)), []):
		var a: Array = segment[0]
		var b: Array = segment[1]
		var ex: float = b[0] - a[0]
		var ez: float = b[1] - a[1]
		var t := TerrainNoise.segment_t(a[0], a[1], ex, ez, x, z)
		var q := TerrainNoise.hypot(x - a[0] - ex * t, z - a[1] - ez * t)
		if q < d:
			d = q
			h = lerpf(a[2], b[2], t)
			w = segment[2]
			over = a[3] if a.size() > 3 else 0
	return {"d": d, "h": h, "w": w, "over": over}


static func deck(x: float, z: float) -> float:
	var h := -1e6
	for p: Dictionary in nearby(x, z):
		var g: Dictionary = p.get("great", p.get("story", {}))
		h = maxf(h, Great.deck_at(g, x - p.x, z - p.z))
	_index_roads()
	for b: Dictionary in _spans.get(_cell(floori(x / BIG), floori(z / BIG)), []):
		h = maxf(h, Great.deck_at(b, x - b.x, z - b.z))
	return h


static func steep(x: float, z: float) -> float:
	var h := -1e6
	for p: Dictionary in nearby(x, z):
		for d: Dictionary in p.get("great", {}).get("decks", []):
			if d.k == "pyr":
				var u := maxf(absf(x - p.x - d.x), absf(z - p.z - d.z))
				if u < d.b:
					h = maxf(h, d.h + d.H * (1 - u / d.b))
	return h


static func roof(x: float, z: float) -> float:
	for p: Dictionary in nearby(x, z):
		if p.has("great"):
			var h := Great.roof_at(p.great, x - p.x, z - p.z)
			if h:
				return h
	return 0.0


static func heat(x: float, z: float) -> float:
	var g := great_at(x, z)
	return TerrainNoise.smooth(150, 88, TerrainNoise.hypot(x - g.x, z - g.z)) if g.get("cod") == "M-17" else 0.0


static func kept(x: float, z: float) -> bool:
	var g := great_at(x, z)
	return not g.is_empty() and TerrainNoise.hypot(x - g.x, z - g.z) < g.great.R * 0.85


static func cold(x: float, z: float) -> float:
	var n := nation_at(x, z)
	var lat := _latitude(z)
	if n == "metal" and lat > 58:
		return TerrainNoise.smooth(52, 60, lat + (TerrainNoise.fbm(x * 0.004, z * 0.004) - 0.5) * 9) * (1 - heat(x, z))
	if n == "natureza":
		_index_places()
		var k := Lands.chill(x, z)
		for p: Dictionary in _snowy:
			k = maxf(k, TerrainNoise.smooth(p.story.cold * 1.5, p.story.cold * 0.25, TerrainNoise.hypot(x - p.x, z - p.z) + (TerrainNoise.fbm(x * 0.0035, z * 0.0035) - 0.5) * 640 + (TerrainNoise.fbm(x * 0.016 + 3, z * 0.016) - 0.5) * 170))
		return k
	if n == "gelo":
		return 1.0
	if n == "fogo" or n == "terra":
		return 0.0
	return TerrainNoise.smooth(52, 60, lat + (TerrainNoise.fbm(x * 0.004, z * 0.004) - 0.5) * 9)


static func wood(x: float, z: float) -> float:
	if inland(x, z) < 45:
		return 0.0
	var g := great_at(x, z)
	if not g.is_empty() and TerrainNoise.hypot(x - g.x, z - g.z) < g.great.R * 0.85:
		return Great.wood(g.cod, x - g.x, z - g.z)
	var has_land := not land_of(x, z).is_empty()
	var density: float = WOODS.get(nation_at(x, z), 0.5)
	if has_land:
		density = Lands.blend(x, z, func(t: Dictionary, _id: String) -> float: return t.tree[1]) * 1.25
	var k := TerrainNoise.smooth(0.40 if has_land else 0.50, 0.66, TerrainNoise.fbm(x * 0.006 + 31, z * 0.006 + 2)) * density
	var p := spot_at(x, z, 200)
	if not p.is_empty():
		var d := TerrainNoise.hypot(x - p.x, z - p.z)
		if p.has("sight"):
			return k * TerrainNoise.smooth(p.sight.flat - 4, p.sight.flat + 22, d)
		if p.has("story"):
			return k * TerrainNoise.smooth(p.story.flat - 6, p.story.flat + 30, d)
		if not p.has("great"):
			return maxf(k, 0.8) * TerrainNoise.smooth(40, 70, d) if p.kind == "forest" else k * TerrainNoise.smooth(70, 150, d)
	return k


static func land_of(x: float, z: float) -> String:
	return Lands.dominant(x, z) if outside(x, z) and nation_at(x, z) == "natureza" else ""


static func old(x: float, z: float) -> bool:
	return great_at(x, z).get("cod") in ["M-04", "M-05"]


static func region(x: float, z: float) -> String:
	var p := spot_at(x, z)
	if not p.is_empty():
		return "g:" + p.cod
	for id in PORTS:
		if TerrainNoise.hypot(x - PORTS[id].x, z - PORTS[id].z) < 90:
			return "p:" + id
	if inland(x, z) < -20:
		return "sea"
	var l := land_of(x, z)
	return "g_" + nation_at(x, z) if l.is_empty() else "l_" + l
