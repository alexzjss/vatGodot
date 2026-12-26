extends SceneTree

const Board := preload("res://scripts/story/board.gd")
const Dialogue := preload("res://scripts/story/dialogue.gd")
const Catalog := preload("res://scripts/story/catalog.gd")
const Flow := preload("res://scripts/story/flow.gd")
var failures := 0
var captures: Array[Dictionary] = []
var arrivals: Array[Dictionary] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var session: Node = root.get_node("Session")
	var flow: Flow = main.story.flow
	var catalog := flow.catalog
	flow.save_path = "user://teste-campanha-%d.cfg" % Time.get_ticks_usec()
	flow.won.clear()
	flow.ranks.clear()
	_check(catalog.acts.size() == 10 and catalog.chapters.size() == 71 and catalog.index.size() == 71, "10 atos e 71 capítulos únicos")
	_check(catalog.scenes.size() == 50, "50 capítulos com cenas")
	var lines := 0
	var planned := 0
	for c: Dictionary in catalog.chapters:
		if catalog.playable(c):
			_check(ResourceLoader.exists("res://assets/generated/" + catalog.icon(c)), "ícone: " + c.id)
		else:
			planned += 1
			var pieces := catalog.pieces(c, [])
			_check(pieces.size() == 1 and pieces[0].kind == &"soon", "em produção: " + c.id)
		for when in catalog.scenes.get(c.id, {}):
			var directed := catalog.directed(c, when)
			lines += directed.size()
			for line: Dictionary in directed:
				_check(not line.get("texto", "").is_empty() and catalog.meta.arenas.has(line.where), "fala em palco válido: " + c.id)
	_check(lines == 379 and planned == 21, "379 falas; 21 capítulos em produção")
	var hunt := catalog.encounter(catalog.chapter(&"piasa"), [&"shinkai"])
	_check(hunt.chapter_boss == &"hunts" and hunt.from.hunt == "piasa" and hunt.boss == &"piasa" and hunt.arena == &"cliffs", "rota original de caçada")
	var door := catalog.chapter(&"door")
	_check(catalog.pieces(door, []).back().locked and not catalog.pieces(door, [&"door"]).back().locked, "cena final abre após vitória")
	var custom := Catalog.new({"chapters": [{"id": "x", "foe": "omega"}]}, {"x": {"antes": [
		{"com": "shinkai | orion", "onde": "campo", "texto": "1"},
		{"quem": "thomas", "texto": "2"}, {"quem": "Dante, ao rádio", "texto": "3"},
	]}}, catalog.meta)
	var run := custom.directed(custom.chapter(&"x"), &"antes")
	_check(run[0].where == run[2].where and run[1].left.has(&"thomas") and not run[2].left.has(&"thomas") and run[2].right.size() == 1,
		"continuidade de elenco e arena, inclusão temporária do locutor, voz sem modelo")
	session.show_menu()
	session.show_story()
	var board: Board = main.active
	board.show_act(8)
	var branches: Array[Dictionary] = board.nodes.filter(func(p: Dictionary) -> bool: return p.chapter.get("from", {}).has("hunt") and p.kind == &"fight")
	_check(branches.size() == 6 and branches[0].at.y < branches[3].at.y, "quadro de atos bifurca as seis caçadas")
	board.show_act(9, 1)
	await process_frame
	var left := InputEventAction.new()
	left.action = &"ui_left"
	left.pressed = true
	board.nodes.front().control.gui_input.emit(left)
	await process_frame
	await process_frame
	var last: Button = board.nodes.back().control
	var visible_path := board._scroll.get_global_rect()
	var piece := last.get_global_rect()
	_check(board.act == 8 and root.gui_get_focus_owner() == last, "esquerda no início do ato 9 foca a última peça do ato 8")
	_check(board._scroll.get_h_scroll_bar().max_value > visible_path.size.x
		and piece.position.x >= visible_path.position.x - 1.0 and piece.end.x <= visible_path.end.x + 1.0,
		"a última peça focada fica visível após a rolagem (peça: %s; quadro: %s)" % [piece, visible_path])

	main.story.encounter_factory = func(request: Dictionary) -> Node:
		captures.append(request)
		return (load("res://scenes/combat/duel.tscn") as PackedScene).instantiate()
	main.story.world_factory = func(destination: Dictionary) -> Node:
		arrivals.append(destination)
		return Node.new()
	_check(flow.replay(&"tutorial", &"antes"), "rever cena de abertura")
	var view: Dialogue = main.story._modal
	_check(view.index == 0 and view.stage.arena_id == &"campo" and view.stage.arena != null, "palco 3D da missão")
	_check(view.stage.on.size() == 2 and view.stage.on[0].at.x < 0 and view.stage.on[1].at.x > 0, "Kaizer à esquerda, Orion à direita")
	view.advance()
	_check(view.stage.speaker == view.stage.figures[&"orion"] and view.index == 1, "avanço troca o locutor 3D")
	var held := InputEventKey.new()
	held.keycode = KEY_ENTER
	held.pressed = true
	view._input(held)
	view.hold_step(.89)
	_check(not view.ended and view.index == 2, "segurar menos de 900 ms não pula")
	view.hold_step(.01)
	_check(view.ended and not flow.waiting_for_scene and session.route == &"story" and captures.is_empty(), "segurar 900 ms termina revisão sem entrar em combate")
	await process_frame

	_check(flow.start_chapter(&"tutorial"), "escolher capítulo inteiro")
	_check(not flow.confirm_party([&"shinkai"]) and not flow.confirm_party([&"kaizerluz", &"kaizerluz"]), "elenco e ordem válidos")
	main.story._picked.assign([&"kaizerluz"])
	main.story._accept_party()
	_check(flow.waiting_for_scene and captures.is_empty(), "abertura entre seleção e batalha")
	view = main.story._modal
	for i in view.lines.size():
		view.advance()
	_check(session.route == &"combat" and captures.size() == 1 and captures[0].boss == &"orion" and captures[0].party == [&"kaizerluz"], "abertura completa entrega encontro a Session")
	_check(main.active.models.has("kaizerluz") and main.active.models.get("cronos", {}).get("asset") == "orion"
		and main.active.arena_view.arena_id == String(captures[0].arena), "duelo carrega herói, chefe e arena da campanha")
	var duel: Node = main.active
	duel._physics_process(2.5)
	duel.fight.boss.wait = 60.0
	for i in 180:
		duel._update_view(0.0, 1.0 / 120.0)
	for slot in ["kaizerluz", "cronos"]:
		var fighter: Dictionary = duel.models.get(slot, {})
		_check(fighter.has("rig") and not fighter.get("clips", {}).is_empty(), "rig e clipes procedurais: " + slot)
		if not fighter.has("rig"):
			continue
		_check(fighter.animator.current.hang > 0.95, "braços soltos em repouso: " + slot)
	duel.fight.queue_action(&"light")
	duel.fight.step(1.0 / 120.0, Vector3.ZERO, false)
	var orion_attack := StringName(duel.fight.boss.entry.attacks.keys()[0])
	duel.fight.boss.start_attack(orion_attack)
	duel._update_view(0.0, 1.0 / 120.0)
	for slot in ["kaizerluz", "cronos"]:
		var fighter: Dictionary = duel.models.get(slot, {})
		var attack := &"l1" if slot == "kaizerluz" else orion_attack
		_check(fighter.has("rig") and fighter.action == attack and not fighter.animator.animation.is_empty(),
			"clipe de ataque aplicado ao lutador: " + slot)
	session.finish_encounter(&"defeat")
	_check(not flow.won.has(&"tutorial") and flow.retry() and captures.size() == 2 and not flow.waiting_for_scene, "derrota não salva; repetição sem abertura")
	session.finish_encounter(&"victory")
	_check(flow.won.has(&"tutorial") and flow.onwards(), "vitória registra tutorial e oferece próximo capítulo")
	_check(session.route == &"world" and arrivals.back().chapter == &"pro-shinkai" and arrivals.back().places == [&"N-27"], "destino da história vai ao mapa por id")
	_check(not flow.arrive(&"door"), "não inicia outro capítulo na chegada")
	session.arrive_story_destination(&"pro-shinkai")
	main.story._picked.assign([&"shinkai"])
	main.story._accept_party()
	_check(captures.back().chapter == &"pro-shinkai" and captures.back().return_to_world, "chegada abre o encontro e guarda o retorno ao mundo")
	flow.set_encounter_rank(2)
	session.finish_encounter(&"victory")
	_check(flow.won.has(&"pro-shinkai") and flow.waiting_for_scene and flow.ranks[&"pro-shinkai"] == 2, "vitória registra nota e abre cena final")
	view = main.story._modal
	view.skip()
	_check(flow.onwards() and arrivals.back().chapter == &"door", "cena final devolve ao mundo e aponta próxima missão")
	flow.won.clear()
	flow.ranks.clear()
	flow.restore()
	_check(flow.won.has(&"tutorial") and flow.won.has(&"pro-shinkai") and flow.ranks[&"pro-shinkai"] == 2, "save reabre progresso e melhor nota")
	_check(flow.start_chapter(&"natureza") and flow.waiting_for_scene, "capítulo de exploração toca a abertura")
	view = main.story._modal
	view.skip()
	_check(session.route == &"world" and session.world_destination.chapter == &"natureza" and session.world_destination.places.size() == 20, "transição sem combate para Costa da Natureza")
	_check(flow.start_chapter(&"sol", true), "selecionar direto a batalha do Sol")
	main.story._picked.assign([StringName(catalog.chapter(&"sol").get("heroes", Catalog.HEROES)[0])])
	main.story._accept_party()
	var resumed := [false]
	_check(flow.play_encounter_scene(&"aula", func() -> void: resumed[0] = true), "missão do Sol pode chamar as falas da aula")
	view = main.story._modal
	if view != null:
		view.skip()
	_check(resumed[0] and session.route == &"combat", "a cena da aula retoma o mesmo encontro")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(flow.save_path))
	if failures == 0:
		print("Campanha: OK (10 atos, 71 capítulos, 379 falas; palco, caçadas, batalha, mundo e progresso).")
	quit.call_deferred(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
