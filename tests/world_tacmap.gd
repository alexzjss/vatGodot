extends SceneTree

const Terrain = preload("res://scripts/world/tacmap_terrain.gd")
const Map = preload("res://scenes/world/tacmap.tscn")
const Land = preload("res://scripts/world/land.gd")
const Globe = preload("res://scripts/world/globe.gd")
const Great = preload("res://scripts/world/great.gd")

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _terrain() -> void:
	var count := 0
	var wet := 0
	var dry := 0
	for rect: Rect2 in [Rect2(-48, -40, 32, 32), Rect2(1944, -2176, 32, 32),
			Rect2(44000, -17000, 400, 400), Rect2(3980, -800, 1400, 700)]:
		var tile := Terrain.sample_tile(rect, 8)
		_check(tile.vertices.size() == 81 and tile.indices.size() == 384, "Malha triangular da amostra")
		for i in tile.vertices.size():
			var p: Vector3 = tile.vertices[i]
			var y := Land.ground(p.x, p.z)
			var coast := Globe.inland(p.x, p.z) if Globe.outside(p.x, p.z) else 200.0
			_check(absf(tile.ground[i] - y) < 0.0001, "Altura amostrada coincide com Land.ground")
			_check(absf(tile.coast[i].x - coast) < 0.005, "Carta marítima usa a costa de Globe")
			_check(absf(p.y - maxf(0.0, y - Land.WATER)) < 0.0001, "Relevo visível; superfície do mar tem altura constante")
			if y < Land.WATER:
				wet += 1
			else:
				dry += 1
			count += 1
	_check(wet > 0 and dry > 0, "Amostras contêm mar e terra")
	print("RELEVO: %d amostras de terra e %d de água; alturas de Land e costa de Globe." % [dry, wet])
	_check(count == 324, "Todas as amostras foram verificadas")


func _run() -> void:
	_terrain()
	var chart := Map.instantiate()
	if chart.get_script() == null:
		chart.free()
		_check(false, "Script da cena carrega")
		quit(1)
		return
	var terrain: Node3D = chart.get_node("View/Viewport/World/Terrain")
	terrain.subdivisions = 8
	terrain.tiles_per_frame = 8
	chart.set_mission("Rumo ao castelo", "Examine a estrada.")
	chart.set_markers(&"history", [{"id": "ato-1", "kind": "mission", "name": "O Mirante", "x": 10, "z": 60, "rank": 0}])
	chart.set_markers(&"world", [
		{"id": "fog-start", "kind": "camp", "name": "O Mirante", "x": 34, "z": 230, "rank": 0, "travel_id": "start"},
		{"id": "invalid", "kind": "none", "x": 0, "z": 0},
	])
	chart.set_region_labels(&"history", [{"x": 38, "z": 123, "text": "Rota da campanha"}])
	chart.set_routes([{}, {"points": PackedVector2Array([Vector2(10, 60), Vector2(34, 230)])}])
	chart.set_fog({"0,0": 1, "inválida": 1, "10000,10000": 1})
	root.add_child(chart)
	if terrain.volumes == null:
		chart.free()
		_check(false, "Cena cria terreno e monumentos")
		quit(1)
		return
	var source := Great.built()
	_check(terrain.volumes.get_child_count() == source.size() and source.size() == 29, "Todos os 29 volumes")
	for i in source.size():
		var volume: Dictionary = source[i]
		var instance: MeshInstance3D = terrain.volumes.get_child(i)
		_check(instance.mesh != null and absf(instance.position.x - float(volume.x)) < 0.005
			and absf(instance.position.z - float(volume.z)) < 0.005, "Volume construído na posição do original")
	print("MONUMENTOS: %d volumes de Great.built()." % source.size())
	var tabs := []
	var selections := []
	var trips := []
	chart.tab_changed.connect(func(id: StringName) -> void: tabs.append(id))
	chart.marker_selected.connect(func(id: StringName, _marker: Dictionary) -> void: selections.append(id))
	chart.fast_travel_requested.connect(func(id: StringName, at: Vector3) -> void: trips.append([id, at]))
	_check(chart.visible_marker_ids() == [&"ato-1", &"fog-start"], "Camadas simultâneas e dados inválidos descartados")
	chart._tab_bar.get_child(1).pressed.emit()
	_check(chart.tab == &"history" and chart.visible_marker_ids() == [&"ato-1"], "Aba da história")
	_check(chart.select_marker(&"ato-1") and not chart.request_travel(), "Missão sem viagem rápida")
	_check(chart.set_tab(&"world") and chart.visible_marker_ids() == [&"fog-start"], "Aba de exploração")
	_check(chart.selected == &"" and tabs == [&"history", &"world"], "Aba notifica e limpa a seleção de outra camada")
	_check(not chart.set_tab(&"inexistente"), "Aba inválida não altera o filtro")
	chart.set_filter(["mission"])
	_check(chart.visible_marker_ids().is_empty() and not chart.select_marker(&"fog-start"), "Filtro sem resultados")
	chart.set_filter([])
	_check(chart.select_marker(&"fog-start", true) and chart.request_travel(), "Acampamento selecionado e viagem pedida")
	_check(selections == [&"ato-1", &"fog-start"] and trips.size() == 1 and trips[0][0] == &"start", "Sinais trazem os IDs fornecidos")
	if trips.size() == 1:
		_check((trips[0][1] as Vector3).is_equal_approx(Vector3(34, Land.floor(34, 230), 230)), "Destino em metros")
	chart.set_markers(&"world", [])
	_check(chart.visible_marker_ids().is_empty() and not chart.request_travel(), "Remover camada limpa destino anterior")
	chart.set_fog(null)

	var player := Vector3(34, Land.ground(34, 230), 230)
	chart.look(Vector2(player.x, player.z), 1900)
	chart.set_player(player, 0.0)
	for _i in 14:
		await process_frame
	_check(chart.camera.current and terrain.ready_tiles == 32 and chart.player_screen.is_finite(), "Cena renderiza e projeta a seta")
	_check(chart.region_id == Land.region(player.x, player.z) and not chart.region_id.is_empty(), "Região calculada a partir do jogador")
	var before: Vector2 = chart.center
	var old_distance: float = chart.distance
	chart.pan(Vector2(35, -22))
	_check(chart.center.distance_to(before) > 1, "Pan move a câmera no mundo")
	chart.zoom(0.5)
	_check(is_equal_approx(chart.distance, old_distance * 0.5), "Zoom ajusta a distância orbital")
	chart.orbit(Vector2(0.41, -0.23))
	_check(absf(chart.yaw - 0.41) < 0.0001 and absf(chart.pitch - 0.82) < 0.0001, "Órbita altera yaw e pitch")
	var screen: Vector2 = chart.world_to_screen(player)
	var reconstructed: Variant = chart.screen_to_world(screen, player.y)
	_check(reconstructed is Vector3 and reconstructed.distance_to(player) < 0.015, "Projeção mundo → tela → altura conhecida")
	var hit: Variant = chart.screen_to_surface(screen)
	_check(hit is Vector3, "Raio atinge os triângulos do relevo exibido")
	if hit is Vector3:
		var error: float = chart.world_to_screen(hit).distance_to(screen)
		_check(error < 0.05, "Interseção em tela é reversível (desvio: %.5f px)" % error)
		_check(absf(hit.y - Land.WATER - terrain.chart_height(Vector2(hit.x, hit.z))) < 0.015, "Interseção coincide com a malha exibida")
	var heading: float = chart.player_heading
	chart.set_player(player, PI)
	await process_frame
	await process_frame
	_check(absf(absf(angle_difference(chart.player_heading, heading)) - PI) < 0.015, "Seta acompanha o rumo do jogador")
	chart.set_player(null)
	_check(chart.region_id.is_empty() and not chart.player_screen.is_finite(), "Sem jogador, limpa seta e região")
	chart.free()
	print("CENA: abas, filtros, camadas de história e exploração, pan, órbita, zoom, projeção, seta, região e sinal de viagem.")
	print("Mapa tático: %d falha(s)." % failures)
	quit(0 if failures == 0 else 1)
