extends RefCounted

const Data = preload("res://scripts/world/globe_data.gd")
const TerrainNoise = preload("res://scripts/world/noise.gd")
const YARD = 46.0
const CRATER = 58.0
const SAND = 22.0


static func _on_path(x: float, z: float) -> Array:
	var d := 1e9
	var h := 0.0
	for i in range(1, Data.FORGE_PATH.size()):
		var a: Array = Data.FORGE_PATH[i - 1]
		var b: Array = Data.FORGE_PATH[i]
		var ex: float = b[0] - a[0]
		var ez: float = b[1] - a[1]
		var t := TerrainNoise.segment_t(a[0], a[1], ex, ez, x, z)
		var q := TerrainNoise.hypot(x - a[0] - ex * t, z - a[1] - ez * t)
		if q < d:
			d = q
			h = lerpf(a[2], b[2], t)
	return [d, h]


static func shape(id: String, x: float, z: float, h: float) -> float:
	var r := TerrainNoise.hypot(x, z)
	match id:
		"M-04":
			var e0 := TerrainNoise.hypot(x / 1.12, z)
			var d := e0 + (TerrainNoise.fbm(x * 0.02 + 5, z * 0.02) - 0.5) * 26 * TerrainNoise.smooth(112, 140, e0)
			var y := lerpf(18 + (TerrainNoise.fbm(x * 0.02, z * 0.02) - 0.5) * 4, h, TerrainNoise.smooth(300, 372, e0))
			if d < 192:
				var t := TerrainNoise.smooth(110, 184, d)
				y = maxf(y if d > 175 else 0, lerpf(YARD, 16.5, t) + (TerrainNoise.ridge(x * 0.03 + 2, z * 0.03) - 0.45) * 13 * sin(t * PI) * TerrainNoise.smooth(-40, 60, -z + absf(x) * 0.4))
			var stadium: Dictionary = Data.GREAT[id].stadium
			var e := TerrainNoise.hypot((x - stadium.x) / 42, (z - stadium.z) / 49)
			y = lerpf(y, stadium.h, TerrainNoise.smooth(1.32, 1, e))
			y = lerpf(y, 8.4, TerrainNoise.smooth(20, 8, absf(d - 201)))
			e = TerrainNoise.hypot((x + 238) / 96, (z + 10) / 104) + (TerrainNoise.fbm(x * 0.03, z * 0.03 + 8) - 0.5) * 0.3
			return lerpf(y, 3.5, TerrainNoise.smooth(1.1, 0.8, e))
		"M-05":
			return lerpf(18 + (TerrainNoise.fbm(x * 0.03, z * 0.03) - 0.5) * 3.5 * TerrainNoise.smooth(20, 50, r), h, TerrainNoise.smooth(150, 230, r))
		"M-17":
			var n := TerrainNoise.fbm(x * 0.013 + 7, z * 0.013)
			var y := lerpf(20 + (TerrainNoise.fbm(x * 0.02, z * 0.02) - 0.5) * 5, h, TerrainNoise.smooth(262, 318, r))
			var t := TerrainNoise.smooth(240, 84, r + (n - 0.5) * 90)
			y += pow(t, 1.35) * (74 + 66 * TerrainNoise.ridge(x * 0.011 + 3, z * 0.011) + 46 * TerrainNoise.smooth(120, 20, TerrainNoise.hypot(x + 8, z + 100)) + 20 * TerrainNoise.smooth(90, 20, TerrainNoise.hypot(x - 96, z - 20)))
			y = lerpf(y, CRATER, TerrainNoise.smooth(66, 46, r + (TerrainNoise.fbm(x * 0.05, z * 0.05) - 0.5) * 14))
			var p := _on_path(x, z)
			if r > 40:
				y = minf(y, p[1] + pow(maxf(0, p[0] - 6), 1.32) * (1 + n))
			for pool: Array in Data.GREAT[id].pools:
				y = lerpf(y, CRATER - 5, TerrainNoise.smooth(1.05, 0.7, TerrainNoise.hypot((x - pool[0]) / pool[2], (z - pool[1]) / pool[3])))
			return y
		"T-07":
			var y := SAND + (TerrainNoise.fbm(x * 0.02, z * 0.02) - 0.5) * 1.6 + TerrainNoise.smooth(275, 350, r + (TerrainNoise.fbm(x * 0.01, z * 0.01) - 0.5) * 60) * 16 * TerrainNoise.ridge(x * 0.009 + 4, z * 0.014)
			y = lerpf(y, h, TerrainNoise.smooth(345, 405, r))
			for p: Dictionary in Data.PYRAMIDS:
				y = lerpf(y, SAND, TerrainNoise.smooth(p.b + 26, p.b + 6, maxf(absf(x - p.x), absf(z - p.z))))
			y = lerpf(y, SAND, TerrainNoise.smooth(70, 48, TerrainNoise.hypot(x - 150, (z - 72) * 1.5)))
			var o := TerrainNoise.hypot(x - Data.POND[0], z - Data.POND[1]) + (TerrainNoise.fbm(x * 0.05, z * 0.05) - 0.5) * 16
			y = lerpf(y, 14.6, TerrainNoise.smooth(78, 36, o))
			return lerpf(y, 9.4, TerrainNoise.smooth(27, 15, o))
		"N-26":
			return h + 46 * TerrainNoise.smooth(105, 190, r) * TerrainNoise.smooth(330, 215, r)
		"N-29":
			if absf(x) < 40 and z < -38 and z > -90:
				return h + (-z - 38) * 0.25 * TerrainNoise.smooth(40, 26, absf(x)) * TerrainNoise.smooth(-90, -66, z)
		"N-31":
			return lerpf(h, 12.6 - 3.2, TerrainNoise.smooth(3, 0, maxf(z - 15.5, -31 - z)) * TerrainNoise.smooth(420, 330, absf(x)))
	return h


static func wood(id: String, x: float, z: float) -> float:
	var r := TerrainNoise.hypot(x, z)
	match id:
		"M-04":
			var e := TerrainNoise.hypot(x / 1.12, z)
			if e < 122 or TerrainNoise.hypot((x - 152) / 48, (z + 46) / 55) < 1 or TerrainNoise.hypot((x + 238) / 100, (z + 10) / 108) < 1:
				return 0.0
			if e < 188:
				return 0.22 * TerrainNoise.smooth(122, 140, e)
			if e < 222:
				return 0.0
			return 0.92 * TerrainNoise.smooth(222, 246, e) * TerrainNoise.smooth(26, 62, TerrainNoise.hypot(x, (z - 268) * 0.8))
		"M-05":
			return 0.95 * TerrainNoise.smooth(21, 32, r) * TerrainNoise.smooth(17, 28, TerrainNoise.hypot(x - 58, z + 70))
		"M-17":
			return 0.0 if r < 118 else 0.7 * TerrainNoise.smooth(130, 200, r) * TerrainNoise.smooth(16, 30, _on_path(x, z)[0])
	return 0.0


static func skin(id: String, x: float, z: float) -> Array:
	match id:
		"M-04":
			for bounds: Array in Data.GREAT[id].rooms:
				if x > bounds[0] - 2 and x < bounds[2] + 2 and z > bounds[1] - 2 and z < bounds[3] + 2:
					return [0, "#77706a", 1, 1]
			var e := TerrainNoise.hypot(x / 1.12, z)
			if e < 112:
				if (absf(x) < 36 and z > 28 and z < 96) or (absf(x) < 22 and z > -46 and z < 4 and (absf(x) > 15 or z < -37 or z > -3)):
					return [0, "#7d776f", 1, 1]
				return [0.28, "#4c6338", 0.8]
			var stadium: Dictionary = Data.GREAT[id].stadium
			if TerrainNoise.hypot((x - stadium.x) / 34, (z - stadium.z) / 41) < 1:
				return [0.16, "#4a6a3a", 0.9]
			if e > 200:
				return [0.8, "#46542e", 0.6]
		"M-05":
			return [0.75, "#3c4a2a", 0.7]
		"M-17":
			var r := TerrainNoise.hypot(x, z)
			if r < 60:
				return [0, "#5c5452", 1, 1]
			if r < 205:
				return [0.1, "#5e5650" if r < 110 else "#6a6456", 0.85, 1 if r < 130 else 0.4]
			return [0.7, "#55603c", 0.6]
		"T-07":
			var o := TerrainNoise.hypot(x - Data.POND[0], z - Data.POND[1])
			if o < 62:
				return [TerrainNoise.smooth(60, 34, o) * 0.9, "#5f7038", TerrainNoise.smooth(66, 34, o), TerrainNoise.smooth(34, 62, o)]
			return [0, "#c6a06a", 1, 1]
	return []


static func helix_t(d: Dictionary, dx: float, dz: float) -> float:
	return fposmod((atan2(dx, dz) - d.a0) / TAU, 1.0)


static func helix_h(d: Dictionary, t: float) -> float:
	return lerpf(d.h0, d.h1, clampf((t - 0.04) / 0.92, 0.0, 1.0))


static func deck_at(g: Dictionary, x: float, z: float) -> float:
	var h := -1e6
	for d: Dictionary in g.get("decks", []):
		var dx: float = x - d.x
		var dz: float = z - d.z
		match d.k:
			"box":
				var a: float = dx * d.c - dz * d.s
				var b: float = dx * d.s + dz * d.c
				if absf(a) <= d.hw and absf(b) <= d.hd:
					h = maxf(h, lerpf(d.h, d.h1, (b + d.hd) / (2 * d.hd)) if d.has("h1") else d.h)
			"disc":
				if dx * dx + dz * dz <= d.r * d.r:
					h = maxf(h, d.h)
			"pyr":
				var m := maxf(absf(dx), absf(dz))
				if m < d.b:
					h = maxf(h, d.h + d.H * (1 - m / d.b))
			"arc":
				var side: bool = bool(d.get("side", 0))
				var a := dz if side else dx
				var b := dx if side else dz
				if absf(a) <= d.hw and absf(b) <= d.hd:
					h = maxf(h, d.h + d.up * cos(b / d.hd * PI / 2) - 1.2 * TerrainNoise.smooth(d.hd - 2.2, d.hd, absf(b)))
			"helix":
				var r := TerrainNoise.hypot(dx, dz)
				if r > d.r - 0.2 and r <= d.r1:
					h = maxf(h, helix_h(d, helix_t(d, dx, dz)))
			"bowl":
				var e := TerrainNoise.hypot(dx / d.rx, dz / d.rz)
				var r := TerrainNoise.hypot(dx, dz)
				var k := r - r / (e if e else 1.0)
				if e > 1 and k < d.wide and not (dx < 0 and absf(dz) < 4):
					h = maxf(h, d.h + 0.6 + k / d.wide * d.up)
	return h


static func roof_at(g: Dictionary, x: float, z: float) -> float:
	for r: Array in g.rooms:
		if x > r[0] and x < r[2] and z > r[1] and z < r[3]:
			return g.floor + r[4]
	return 0.0
