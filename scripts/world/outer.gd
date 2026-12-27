extends "res://scripts/world/outer_data.gd"

const TerrainNoise = preload("res://scripts/world/noise.gd")
const Land = preload("res://scripts/world/land.gd")
const Globe = preload("res://scripts/world/globe.gd")
const Great = preload("res://scripts/world/great_ground.gd")
const SPAN = Land.CHUNK * Land.STEP
const GRID = 96
const SIGHT = 1150
const BED = Color("#4a5a50")
const SAND = Color("#b4a476")
const PAVED = Color("#746a5e")


static func earth(x: float, z: float, h: float) -> Dictionary:
	var land := Globe.land_of(x, z)
	var n := TerrainNoise.fbm(x * 0.02 + 3, z * 0.02)
	var t := TerrainNoise.smooth(0.42, 0.62, n)
	var color: Color
	var density: float
	if not land.is_empty():
		density = Globe.Lands.blend(x, z, func(terrain: Dictionary, _id: String) -> float: return terrain.skin[2])
		var channels: Array[float] = []
		for i in 3:
			channels.append(Globe.Lands.blend(x, z, func(terrain: Dictionary, _id: String) -> float:
				return lerpf(Color(terrain.skin[0]).srgb_to_linear()[i], Color(terrain.skin[1]).srgb_to_linear()[i], t)))
		color = Color(channels[0], channels[1], channels[2])
	else:
		var skin: Array = SKIN.get(Globe.nation_at(x, z), SKIN.natureza)
		color = Color(skin[0]).srgb_to_linear().lerp(Color(skin[1]).srgb_to_linear(), t)
		density = skin[2]
	var g := Globe.great_at(x, z)
	var own := [] if g.is_empty() else Great.skin(g.cod, x - g.x, z - g.z)
	var rim := 0.0
	if not own.is_empty():
		rim = TerrainNoise.smooth(1, 0.88, TerrainNoise.hypot(x - g.x, z - g.z) / g.great.R)
		color = color.lerp(Color(own[1]).srgb_to_linear(), own[2] * rim)
	color = color.lerp(SAND.srgb_to_linear(), TerrainNoise.smooth(Land.WATER + 2.6, Land.WATER + 0.6, h))
	color = color.lerp(BED.srgb_to_linear(), TerrainNoise.smooth(Land.WATER, Land.WATER - 1.5, h))
	var p := Globe.spot_at(x, z, 70)
	var cob := 0.0
	var k := density * (0.35 + 0.65 * TerrainNoise.smooth(0.34, 0.55, n * 0.7 + TerrainNoise.vn(x * 0.09, z * 0.09) * 0.3)) * TerrainNoise.smooth(Land.WATER + 0.8, Land.WATER + 2.5, h)
	if not own.is_empty():
		k += (own[0] * TerrainNoise.smooth(Land.WATER + 0.4, Land.WATER + 1.6, h) - k) * rim
	if not p.is_empty():
		var d := TerrainNoise.hypot(x - p.x, z - p.z)
		if not p.has("great") and p.kind in ["town", "castle", "arena", "port"]:
			cob = TerrainNoise.smooth(62, 36, d)
			color = color.lerp(PAVED.srgb_to_linear(), cob)
			k *= 1 - cob
		var skin: Array = p.get("story", {}).get("skin", [])
		if not skin.is_empty():
			var f := TerrainNoise.smooth(skin[2] + 12, skin[2] - 8, d + (n - 0.5) * 26)
			color = color.lerp(Color(skin[1]).srgb_to_linear(), f * 0.9)
			k = lerpf(k, skin[0], f)
	var sand := maxf(own[3] * rim if own.size() > 3 else 0.0, maxf(TerrainNoise.smooth(Land.WATER + 2.4, Land.WATER + 0.8, h), cob * 2))
	var bed := 0.0 if land.is_empty() else Globe.Lands.blend(x, z, func(_t: Dictionary, id: String) -> float:
		return BEDS.get(id, 0.0))
	return {"color": color, "density": k, "sand": sand, "bed": bed}


static func grass_density(x: float, z: float) -> float:
	if not Globe.outside(x, z):
		return 0.0
	var h := Land.ground(x, z)
	var r := Land.road(x, z)
	var slope := absf(Land.ground(x + 2, z) - h) + absf(Land.ground(x, z + 2) - h)
	return earth(x, z, h).density * TerrainNoise.smooth(2.2, 1.2, slope) * TerrainNoise.smooth(0.2, 2.6, r.d - r.w) * TerrainNoise.smooth(0.62, 0.3, Land.cold(x, z))


static func snow(x: float, z: float, height: float) -> float:
	return 0.0 if height < Land.WATER else maxf(Land.cold(x, z), TerrainNoise.smooth(70, 100, height) * (1 - Globe.heat(x, z)))
