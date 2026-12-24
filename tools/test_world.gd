extends SceneTree
# menu -> open world -> walk -> encounter -> win/lose/flee -> back -> save and load.
# godot --headless --path . --fixed-fps 60 --script tools/test_world.gd

var failed := 0

func _initialize() -> void:
	_run()

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _check(what: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		failed += 1

func _find(type: Variant) -> Node:
	for c in current_scene.get_children():
		if is_instance_of(c, type) and not c.is_queued_for_deletion():
			return c
	return null

func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)

func _tap(code: Key, frames := 4) -> void:
	_key(code, true)
	await _wait(frames)
	_key(code, false)
	await _wait(2)

## every square of two metres a walker can get to from the first camp
func _reachable(w: World) -> Dictionary:
	var start: Array = w.data.camps.start.at
	var first := Vector2i(roundi(start[0] / 2.0), roundi(start[1] / 2.0))
	var seen := {first: true}
	var queue: Array[Vector2i] = [first]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		var a := Vector3(c.x * 2.0, 0, c.y * 2.0)
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := c + d
			if seen.has(n):
				continue
			var b := Vector3(n.x * 2.0, 0, n.y * 2.0)
			if w.land.can_step(a, b) and not w.land.inside(b.x, b.z, w.land.height(b.x, b.z), 0.1):
				seen[n] = true
				queue.append(n)
	return seen

func _near_reachable(seen: Dictionary, x: float, z: float, r: float) -> bool:
	for i in range(floori((x - r) / 2.0), ceili((x + r) / 2.0) + 1):
		for j in range(floori((z - r) / 2.0), ceili((z + r) / 2.0) + 1):
			if seen.has(Vector2i(i, j)) and Vector2(i * 2.0 - x, j * 2.0 - z).length() <= r:
				return true
	return false

func _finish(result_frames := 80) -> void:
	await _wait(result_frames)
	await _tap(KEY_ENTER)
	await _wait(10)

func _run() -> void:
	WorldSave.path = "user://world_test.json"
	DirAccess.remove_absolute(WorldSave.path)
	change_scene_to_file("res://main.tscn")
	await _wait(20)
	var menu: Menu = _find(Menu)
	var button: Button = null
	for b in menu.box.get_children():
		if b.text == "Mundo aberto":
			button = b
	_check("menu tem Mundo aberto", button != null)
	button.pressed.emit()
	await _wait(30)
	var w: World = _find(World)
	_check("entra no mundo", w != null and _find(Menu) == null)
	_check("três heróis (%d) e mapa carregado" % w.party.size(), w.party.size() == 3 and w.map != null)
	_check("chefes do mundo colocados (%d)" % w.great.size(), w.great.size() == 6 and w.great.all(func(x): return x.foe.begins_with("w_") or x.foe in ["sata", "mamonwild"]))

	var seen := _reachable(w)
	var lost := []
	for id: String in w.data.camps:
		var c: Array = w.data.camps[id].at
		if not _near_reachable(seen, c[0], c[1], 3.0):
			lost.append("camp:" + id)
	for b: Dictionary in w.great:
		if not _near_reachable(seen, b.at.x, b.at.z, 5.0):
			lost.append("boss:" + b.id)
	for m: Dictionary in w.marks:
		if m.kind != "camp" and not _near_reachable(seen, m.at.x, m.at.z, m.reach - 0.1):
			lost.append(m.kind + ":" + m.id)
	for g: Dictionary in w.foes.groups:
		if not _near_reachable(seen, g.home.x, g.home.z, 8.0):
			lost.append("group:" + g.id)
	_check("tudo alcançável a pé (%d quadrados; fora: %s)" % [seen.size(), lost], lost.is_empty())

	var from := w.at
	_key(KEY_W, true)
	await _wait(90)
	_key(KEY_W, false)
	_check("W anda (%.1f m)" % w.at.distance_to(from), w.at.distance_to(from) > 5.0)
	_check("fica no chão", absf(w.at.y - w.land.height(w.at.x, w.at.z)) < 0.05)
	_check("os outros seguem", w.party[1].position.distance_to(w.at) < 8.0 and w.party[2].position.distance_to(w.at) < 10.0)
	await _tap(KEY_TAB)
	_check("Tab troca o da frente", w.state.leader == 1 and w.at == w.party[1].position)
	await _tap(KEY_M)
	_check("M abre o mapa", w.map.is_full())
	from = w.at
	_key(KEY_W, true)
	await _wait(20)
	_key(KEY_W, false)
	_check("parado com o mapa aberto", w.at == from)
	await _tap(KEY_ESCAPE)
	_check("Esc fecha o mapa", not w.map.is_full())
	await _tap(KEY_ESCAPE)
	_check("Esc abre a pausa", w.menu_box != null)
	await _tap(KEY_ESCAPE)
	_check("Esc fecha a pausa", w.menu_box == null)

	# a band: walk into it
	var g: Dictionary = w.foes.groups.filter(func(x): return x.id == "st1")[0]
	w.teleport(g.home + Vector3(0, 0, 10), 0.0)
	w.grace = 0.0
	for i in 600:
		if _find(WorldTrip) != null:
			break
		await process_frame
	var trip: WorldTrip = _find(WorldTrip)
	_check("o bando alcança e a luta começa", trip != null and not w.is_inside_tree())
	await _wait(30)
	_check("luta contra o bando (%s, %d de vida)" % [trip.game.boss.title, trip.game.boss.max_hp], trip.game.boss.title.begins_with("SOMBRA") and trip.game.boss.get_meta("id") == "w_wraith" and trip.game.boss.max_hp < 3000.0)
	_check("mapa escondido na luta", not w.map.is_visible_in_tree())
	trip.game.over = "win"
	await _finish()
	_check("volta ao mundo", w.is_inside_tree() and _find(Game) == null and _find(WorldTrip) == null)
	_check("bando vencido fica salvo", "st1" in w.state.cleared and "st1" in WorldSave.read().cleared and int(w.state.souls) > 0)
	_check("câmera do mundo volta", w.cam.current and Engine.time_scale == 1.0)

	# the real end of a fight, not a forced one
	var b: Dictionary = w.great.filter(func(x): return x.id == "keeper")[0]
	w.teleport(b.at + Vector3(0, 0, 4), 0.0)
	w.grace = 30.0
	await _wait(5)
	_check("chefe oferece o desafio", w.near.get("kind", "") == "boss")
	await _tap(KEY_E)
	await _wait(80)
	trip = _find(WorldTrip)
	_check("desafio começa a luta", trip != null and trip.game.boss.title == "O COVEIRO")
	await _wait(200)
	trip.game.boss.hp = 0.1
	trip.game.boss.set_state("die", "die")
	await _finish(400)
	_check("chefe vencido", w.is_inside_tree() and "keeper" in w.state.bosses and b.node == null)

	# losing sends the party to the fire; fleeing leaves it where it was
	w.ambush(w.foes.spec(w.foes.groups[1]))
	await _wait(80)
	trip = _find(WorldTrip)
	trip.game.over = "lose"
	await _finish()
	var c: Array = w.data.camps.start.at
	_check("derrota volta ao acampamento", w.is_inside_tree() and Vector2(w.at.x - c[0], w.at.z - c[1]).length() < 1.0)
	w.ambush(w.foes.spec(w.foes.groups[1]))
	await _wait(80)
	trip = _find(WorldTrip)
	await _wait(100)
	await _tap(KEY_ESCAPE)
	_check("pausa na luta", trip.game.paused)
	await _tap(KEY_M)
	await _wait(10)
	_check("fugir volta ao mundo sem vencer", w.is_inside_tree() and w.foes.groups[1].id not in w.state.cleared and Engine.time_scale == 1.0)

	# pick up and rest
	var loot: Dictionary = w.marks.filter(func(m): return m.id == "s2")[0]
	w.teleport(loot.at, 0.0)
	w.grace = 30.0
	await _wait(5)
	await _tap(KEY_E)
	_check("pega o achado", "s2" in w.state.loot and int(w.state.mats.get("steel", 0)) == 2)
	var camp: Array = w.data.camps.farm.at
	w.teleport(Vector3(camp[0], 0, camp[1]) , 0.0)
	await _wait(5)
	w.rest("farm")
	await _wait(3)
	_check("descansar salva e repõe os bandos", w.menu_box != null and "st1" not in w.state.cleared and "keeper" in w.state.bosses)
	w.close_menu()
	var left := w.at
	var souls := int(w.state.souls)
	w.leave()
	await _wait(20)
	_check("salvar e voltar ao menu", _find(Menu) != null and _find(World) == null)
	var again := World.new()
	current_scene.add_child(again)
	await _wait(10)
	_check("carrega onde parou", again.at.distance_to(left) < 0.2 and int(again.state.souls) == souls and again.state.camp == "farm")
	_check("o que foi vencido continua vencido", again.great.filter(func(x): return x.id == "keeper")[0].node == null and again.marks.filter(func(m): return m.id == "s2").is_empty())
	DirAccess.remove_absolute(WorldSave.path)
	print("falhas: ", failed)
	quit(failed)
