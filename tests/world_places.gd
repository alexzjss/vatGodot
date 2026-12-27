extends SceneTree

const Sites = preload("res://scripts/world/sites.gd")
const Dungeons = preload("res://scripts/world/dungeons.gd")
const Rooms = preload("res://scripts/world/rooms.gd")
const Great = preload("res://scripts/world/great.gd")
const Structures = preload("res://scripts/world/structures.gd")
const Land = preload("res://scripts/world/land.gd")
const Globe = preload("res://scripts/world/globe.gd")

var _errors := 0


func _expect(condition: bool, what: String) -> void:
	if not condition:
		_errors += 1
		printerr(what)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var counts: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tests/world_places_cases.json"))
	if not counts is Dictionary:
		printerr("Amostras de locais do vatBattles ausentes.")
		quit(1)
		return
	_expect(Sites.SITES.size() == counts.sites, "contagem de sites")
	_expect(Sites.of_kind("crow").size() == counts.crows, "contagem de corvos de ferro")
	_expect(Sites.by_id("r_crow55")[0] == "crow" and Sites.by_id("").is_empty() and Sites.of_kind("").is_empty(), "índice de sites")
	var coverage := Sites.coverage()
	_expect(coverage.cells == 65012 and coverage.far == 0 and coverage.duplicate_ids.is_empty(), "cobertura: %s" % str(coverage))
	_expect(Sites.coverage(0).is_empty(), "raio de cobertura inválido")
	_expect(Dungeons.DUNGEONS.size() == 5 and Dungeons.LAND_ENTRANCES.size() == 5, "cinco masmorras e entradas")
	var totals := [0, 0, 0, 0]
	for id: String in counts.dungeons:
		var data: Dictionary = Dungeons.DUNGEONS[id]
		var riddles: int = data.sites.filter(func(s: Array) -> bool: return s[0] != "prize").size()
		var foes := 0
		for wave: Array in data.foes:
			foes += wave[2].size()
		var expected: Array = counts.dungeons[id]
		var actual := [data.rooms.size(), data.doors.size(), riddles, foes, Dungeons.SOLIDS[id].size()]
		for i in actual.size():
			_expect(actual[i] == expected[i], "dados de %s índice %d: %s / %s" % [id, i, actual[i], expected[i]])
			if i < totals.size():
				totals[i] += actual[i]
		var dungeon := Structures.zone(id)
		root.add_child(dungeon)
		var center := Vector3(data.start.x, 0, data.start.z)
		_expect(Dungeons.inside(id, center.x, center.z), "início fora de " + id)
		_expect(not Dungeons.inside(id, 200, 200), "área externa dentro de " + id)
		var confined := Dungeons.keep(id, Vector3(100, 100, 100))
		_expect(Dungeons.inside(id, confined.x, confined.z) and confined.y < data.H, "limite de câmera de " + id)
		var gates: Array = dungeon.get_meta("doors")
		var first: StaticBody3D = gates[0]
		_expect(first.visible and not Dungeons.door_open(data.doors[0], []), "porta sem resolver em " + id)
		Dungeons.update_doors(dungeon, data.doors[0].needs)
		_expect(not first.visible, "porta resolvida em " + id)
		dungeon.free()
	_expect(is_equal_approx(Dungeons.height("d_well", 0, -150), -Dungeons.POOL.float), "água funda do poço")
	_expect(is_equal_approx(Dungeons.height("d_well", 0, -150, Dungeons.POOL.deep), -Dungeons.POOL.deep), "fundo do poço")
	_expect(Dungeons.height("d_well", 0, -142) == 0 and Dungeons.height("", 0, 0) == 0, "altura fora da água")
	_expect(Rooms.ROOMS.size() == counts.rooms, "contagem de interiores")
	for id: String in Rooms.ROOMS:
		var room := Structures.zone(id)
		root.add_child(room)
		_expect(room.get_child_count() > 3, "interior não instanciado: " + id)
		_expect(Rooms.camera_hold(id, Vector3(0, 99, 0)).y < Rooms.ROOMS[id].top, "teto de " + id)
		room.free()
	_expect(Rooms.ROOMS["in-gym"].door == null and Rooms.ROOMS["in-gym"].up[0] == "in-bar", "porta interna do bar")
	_expect(Rooms.hold("in-templo", Vector3(50, 0, 1)).is_equal_approx(Vector3(9.8, 0, 1)), "limite retangular")
	var empty_world := Structures.build([])
	_expect(Structures.zone("in-ausente") == null and empty_world.get_child_count() == 0, "zona e seleção inexistentes")
	empty_world.free()

	var volumes := Great.map_volumes()
	root.add_child(volumes)
	_expect(volumes.get_child_count() == counts.built, "contagem do built()")
	var projected := Great.built()
	for i in projected.size():
		_expect(absf(projected[i].y - Great.BUILT[i].y) < 0.00001, "relevo de volume %d" % i)
	volumes.free()
	for id in ["M-04", "M-05", "M-17", "T-07", "domino", "giza", "forja", "infinity"]:
		var monument := Great.build(id)
		root.add_child(monument)
		_expect(monument.get_child_count() > 5, "monumento vazio " + id)
		monument.free()
	for i in Great.DOMINO_HEIGHTS.size():
		_expect(is_equal_approx(Great.domino_height(-i), Great.DOMINO_HEIGHTS[i]), "altura do túnel de Domino em %d" % i)

	var cell := Structures.chunk_at(0, 424)
	var open_world := Structures.build([cell, cell])
	root.add_child(open_world)
	_expect(open_world.has_node("RiosELagos") and open_world.has_node("Ceu"), "água e céu no terreno")
	open_world.free()
	var terrain := Structures.chunk(cell, false)
	root.add_child(terrain)
	await physics_frame
	await physics_frame
	_raycast_ground(0.71, 423.63)
	_raycast_ground(3.36, 429.45)
	terrain.free()
	var egypt := Globe.place_of("T-07")
	var exterior := Structures.chunk(Structures.chunk_at(egypt.x, egypt.z), false)
	root.add_child(exterior)
	await physics_frame
	await physics_frame
	_raycast_ground(egypt.x + 3.1, egypt.z + 0.4)
	exterior.free()
	if _errors == 0:
		print("LOCAIS OK: %d sites, %d corvos de ferro; 5 masmorras (%d salas, %d portas, %d enigmas, %d inimigos); %d interiores; %d volumes built()." %
			[counts.sites, counts.crows, totals[0], totals[1], totals[2], totals[3], counts.rooms, counts.built])
		print("COBERTURA OK: %d células caminháveis; %d além de 40 m." % [coverage.cells, coverage.far])
		print("CENA OK: malha e colisão de terreno, água, céu, masmorras, interiores e monumentos.")
	else:
		printerr("Locais: %d falha(s)." % _errors)
	quit(0 if _errors == 0 else 1)


func _raycast_ground(x: float, z: float) -> void:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(x, 700, z), Vector3(x, -700, z))
	var hit := root.world_3d.direct_space_state.intersect_ray(ray)
	_expect(not hit.is_empty() and hit.collider.name == "Chao" and absf(hit.position.y - Land.ground(x, z)) < 0.004,
		"colisão deve seguir Land.ground() em (%s, %s): %s" % [x, z, hit])
