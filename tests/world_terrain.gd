extends SceneTree

const Land = preload("res://scripts/world/land.gd")
const Lands = preload("res://scripts/world/lands.gd")
const Globe = preload("res://scripts/world/globe.gd")
const Ambience = preload("res://scripts/world/ambience.gd")
const Clear = preload("res://scripts/world/clear.gd")
const Zones = preload("res://scripts/world/zones.gd")
const Regions = preload("res://scripts/world/regions.gd")
const South = preload("res://scripts/world/south.gd")
const Chapters = preload("res://scripts/world/chapterspots.gd")
const Vistas = preload("res://scripts/world/vistas.gd")
const Outer = preload("res://scripts/world/outer.gd")

var _errors := 0


func _expect(ok: bool, label: String) -> void:
	if not ok:
		printerr(label)
		_errors += 1


func _close(a: float, b: float, label: String) -> void:
	_expect(absf(a - b) <= 0.00001, "%s: %.12f != %.12f" % [label, a, b])


func _initialize() -> void:
	var cases: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tests/world_terrain_cases.json"))
	if not cases is Array or cases.is_empty():
		printerr("Amostras do vatBattles ausentes")
		quit(1)
		return
	var midpoints := {}
	for id in Lands.TERRAS:
		for point: Array in Lands.TERRAS[id].at:
			midpoints[Vector2(point[0], point[1])] = id
	var compared_lands := {}
	var blends := 0
	for row: Array in cases:
		var x: float = row[0]
		var z: float = row[1]
		var point := "(%s, %s)" % [x, z]
		_close(Land.ground(x, z), row[2], "chão " + point)
		_expect(Land.region(x, z) == row[3], "região " + point + ": " + Land.region(x, z) + " != " + row[3])
		_close(Land.floor(x, z), row[4], "piso " + point)
		_close(Land.wet(x, z), row[5], "água " + point)
		_close(Land.wood(x, z), row[6], "mata " + point)
		_close(Land.cold(x, z), row[7], "frio " + point)
		var climate := Ambience.climate(x, z, 0.74)
		_expect(climate.land == row[8], "terra do clima " + point)
		for i in 3:
			_close(climate.hue[i], row[9][i], "cor do clima " + point)
		_close(climate.mist, row[10], "neblina " + point)
		_close(climate.sat, row[11], "saturação " + point)
		_close(climate.line, row[12], "traço " + point)
		_close(climate.aurora, row[13], "aurora " + point)
		_expect(Land.covered(x, z) == row[14], "passagem coberta " + point)
		var midpoint := Vector2(x, z)
		if midpoints.has(midpoint):
			compared_lands[midpoints[midpoint]] = true
			var l := Lands.land_at(x, z)
			_close(Lands.blend(x, z, func(_t: Dictionary, _id: String) -> float: return 1.0), 1.0, "pesos " + point)
			if l.n > 1:
				blends += 1
	_expect(compared_lands.size() == 18 and blends > 0, "amostragem das 18 TERRAS e divisas")
	_expect(Land.normal(0, 0).y > 0.0, "normal do terreno")
	_expect(not Clear.cleared(48000, 16000), "oceano não é clareira")
	for p: Array in Clear.POINTS:
		_expect(Clear.cleared(p[2], p[3]), "clareira " + p[1])
	_expect(is_nan(Zones.height("desconhecida", 0, 0)), "zona desconhecida")
	_close(Zones.height("plaza", 0, 0), Land.ground(250, -230), "origem da praça")
	_close(Zones.height("hollow", 0, 118), -6.0, "ilha do Vazio")
	_close(Zones.height("hollow", 999, 999), -300.0, "fora das ilhas")
	_expect(Zones.crypt_points().size() == 151 and Zones.hold("tunnel", Vector3(0, 0, 10)).z <= 3.60001, "limites do túnel")
	_expect(Chapters.at_bunker("door") and not Chapters.at_bunker("ausente") and Chapters.CHAPTER_SPOTS.has("pro-shinkai"), "marcas de capítulos")
	_expect(Regions.SPOTS.camps.size() == 9 and South.barriers().size() == 21, "acampamentos e barreiras")
	_expect(South.water_surface().vertices.size() == 120 and Vistas.VISTAS.size() == 9, "água e marcos distantes")
	_expect(Outer.grass_density(0, 0) == 0.0 and is_finite(Outer.earth(650, -2980, 15).density), "camadas externas")
	var chunk := Land.piece(4, 0)
	_expect(chunk.size() == 4225, "vértices do trecho")
	_close(chunk[1], Land.ground(468, -560), "mesma altura no trecho e na consulta")
	if _errors == 0:
		print("WORLD OK: %d pontos do vatBattles, %d TERRAS (%d amostras em divisas), zonas e dados auxiliares." % [cases.size(), compared_lands.size(), blends])
	quit(0 if _errors == 0 else 1)
