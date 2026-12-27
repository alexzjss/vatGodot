extends SceneTree

const Simulation := preload("res://scripts/combat/duel_state.gd")
const ProgressChecks := preload("res://tests/progress_checks.gd")
const GearChecks := preload("res://tests/gear_checks.gd")
const MenuChecks := preload("res://tests/menu_checks.gd")
const DT := 1.0 / 120.0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var session := root.get_node("Session")
	_check(session.route == &"title", "abertura")
	main.active.confirm.pressed.emit()
	_check(session.route == &"menu", "abertura → menu")
	main.active.confirm.pressed.emit()
	_check(session.route == &"combat", "menu → duelo")
	var duel: Node = main.active
	if duel.fight == null or duel.camera == null:
		_check(false, "duelo e GLB importados")
		quit.call_deferred(1)
		return
	var shinkai: Dictionary = duel.models.get("shinkai", {})
	var cronos: Dictionary = duel.models.get("cronos", {})
	if shinkai.is_empty() or cronos.is_empty():
		_check(false, "duelo carregou os modelos de Shinkai e Cronos")
		quit.call_deferred(1)
		return
	_check(shinkai.anim.has_animation(&"heavy"), "clipe importado: Shinkai pesado")
	_check(cronos.anim.has_animation(&"jab3"), "clipe importado: Cronos jab3")
	_check(duel.get_node("ArenaStage").arena_id == "courtyard", "arena do encontro carregada")
	for id in ["shinkai", "cronos"]:
		var model: Node3D = duel.models[id].node
		var body := model.find_child("body", true, false) as MeshInstance3D
		var shadow := model.get_node_or_null("ContactShadow") as MeshInstance3D
		_check(body != null and body.get_active_material(0) is ShaderMaterial
			and shadow != null and shadow.material_override is ShaderMaterial, "material cel e sombra: " + id)
	_check(is_equal_approx(duel.camera.fov, 50), "FOV da câmera")
	_check(duel.audio.level == -1, "trilha silenciosa durante a introdução")
	while duel.stage == &"intro":
		await physics_frame
	Input.action_press(&"pause_game")
	await physics_frame
	while not duel.paused:
		await physics_frame
	Input.action_release(&"pause_game")
	duel.hud.loadout_button.pressed.emit()
	_check(duel.hud._front.panel.mode == "view", "pausa abre ficha de consulta")
	duel.hud._front._go_back()
	duel.hud.resume.pressed.emit()
	_check(duel.audio.theme == "cronos" and duel.audio.level == 1, "duelo inicia o tema de Cronos")
	duel.audio.set_process(true)
	duel._pause()
	_check(duel.paused and not duel.audio.is_processing(), "pausa interrompe o processamento da trilha")
	duel.hud.resume_requested.emit()
	_check(not duel.paused and duel.audio.is_processing(), "continuar retoma o processamento da trilha")
	Input.action_press(&"move_forward")
	var initial: Vector3 = duel.fight.player_position
	for i in range(32):
		await physics_frame
	Input.action_release(&"move_forward")
	_check(duel.fight.player_position.distance_to(initial) > 0.4, "movimento via InputMap")
	duel.fight.player_position = Vector3(0, 0, 1.5)
	duel.fight.boss_position = Vector3.ZERO
	duel.fight.boss_wait = 5.0
	duel.fight.queue_action(&"light")
	var hero_trail := duel.get_node("VfxManager/Trail_shinkai") as VfxTrail
	var boss_trail := duel.get_node("VfxManager/Trail_cronos") as VfxTrail
	var hero_traced := false
	var sparks := false
	for i in range(90):
		await physics_frame
		hero_traced = hero_traced or hero_trail.visible
		sparks = sparks or not duel.vfx.find_children("Effect_light_hit_*", "", false, false).is_empty()
	_check(hero_traced and sparks, "Shinkai: trilha da arma e faíscas de contato")
	var data: Dictionary = session.read_data("data/tuning.json")
	var setup: Dictionary = session.read_data("data/duel.json")
	var attacks: Dictionary = session.read_data("data/cronos.json")
	var lunge := Simulation.new(data, setup, attacks)
	lunge.player_position = Vector3(0, 0, 5.5)
	lunge.boss_wait = 0.0
	lunge.step(DT, Vector3.ZERO, false)
	_check(lunge.boss_action == &"lunge", "Cronos escolhe a estocada à distância")
	for i in range(120):
		lunge.step(DT, Vector3.ZERO, false)
	_check(is_equal_approx(lunge.player_max - lunge.player_hp, attacks.lunge.hits[0].dmg * float(data.diff.dmg)), "estocada alcança Shinkai a 5,5 m")
	var retreat := Simulation.new(data, setup, attacks)
	retreat.player_position = Vector3(0, 0, 3.31)
	retreat.boss_wait = 0.0
	retreat.step(DT, Vector3.ZERO, false)
	var jab: Dictionary = attacks.jab3.hits[0]
	while retreat.boss_age * retreat.boss_rate < jab.t:
		retreat.step(DT, Vector3.BACK, false)
	_check(retreat._pending.is_empty() and retreat.player_position.distance_to(retreat.boss_position) < jab.s.r,
		"Cronos só entra no alcance ao terminar o passo de impacto")
	while retreat._pending.is_empty() and retreat.boss_age * retreat.boss_rate < jab.t + 0.07 * retreat.boss_rate:
		retreat.step(DT, Vector3.BACK, false)
	_check(not retreat._pending.is_empty(), "jab acerta em um passo posterior, ainda na janela ativa")
	for i in range(16):
		retreat.step(DT, Vector3.BACK, false)
	_check(is_equal_approx(retreat.player_max - retreat.player_hp, jab.dmg * float(data.diff.dmg)),
		"jab causa dano uma vez enquanto Shinkai recua")
	var fight := Simulation.new(data, setup, attacks)
	fight.player_position = Vector3(0, 0, 2.0)
	fight.boss_wait = 10.0
	fight.queue_action(&"light")
	for i in range(100):
		fight.step(DT, Vector3.ZERO, false)
	_check(is_equal_approx(fight.boss_max - fight.boss_hp, 15 * float(data.shinkai.power)), "primeiro golpe leve")
	var before := fight.boss_hp
	fight.queue_action(&"heavy")
	for i in range(140):
		fight.step(DT, Vector3.ZERO, false)
	var variety: float = 1.0 + data.tune.habit.fresh
	_check(is_equal_approx(before - fight.boss_hp, 56 * float(data.shinkai.power) * variety), "golpe pesado após leve recebe bônus de variedade")
	var parry := Simulation.new(data, setup, attacks)
	parry.player_position = Vector3(0, 0, 2.0)
	parry.posture = 90.0
	parry.boss_wait = 0.0
	parry.step(DT, Vector3.ZERO, false)
	var hit_at: float = attacks.jab3.hits[0].t / parry.boss_rate
	while parry.boss_age < hit_at - 0.09:
		parry.step(DT, Vector3.ZERO, false)
	parry.queue_action(&"parry")
	for i in range(20):
		parry.step(DT, Vector3.ZERO, false)
	_check(parry.player_hp == parry.player_max, "aparo perfeito preserva vida")
	_check(parry.boss_action == &"broken" and parry.posture == 100.0, "aparo perfeito quebra postura")
	var late := Simulation.new(data, setup, attacks)
	late.player_position = Vector3(0, 0, 2.0)
	late.boss_wait = 0.0
	for i in range(85):
		late.step(DT, Vector3.ZERO, false)
	_check(is_equal_approx(late.player_max - late.player_hp, 10 * float(data.diff.dmg)), "dano recebido usa DIFF")
	var simultaneous := Simulation.new(data, setup, attacks)
	simultaneous.player_position = Vector3(0, 0, 2.0)
	simultaneous.boss_wait = 10.0
	simultaneous.boss.reset(simultaneous.boss.final_phase())
	simultaneous.boss.set_state(&"kneel", &"die")
	simultaneous.boss.execution_ready = true
	simultaneous.player_hp = 1.0
	simultaneous.queue_action(&"light")
	simultaneous.step(DT, Vector3.ZERO, false)
	simultaneous.player_age = simultaneous.moves.hits[0] / simultaneous.player_rate - DT / 2.0
	simultaneous._receive_boss_hit(&"shinkai", attacks.jab3.hits[0])
	simultaneous._pending_until = simultaneous.clock + DT
	var outcomes: Array[StringName] = []
	simultaneous.finished.connect(func(outcome: StringName) -> void: outcomes.append(outcome))
	simultaneous.step(DT, Vector3.ZERO, false)
	_check(outcomes == [&"victory"] and simultaneous.result == &"victory" and simultaneous.player_hp == 1.0,
		"vitória encerra a luta antes de processar dano pendente")
	duel.fight.player_hp = 1
	duel.fight.player_position = Vector3(0, 0, 1.3)
	duel.fight.boss_position = Vector3.ZERO
	duel.fight.boss_yaw = 0
	duel.fight._start_boss_attack(&"jab3")
	var boss_traced := false
	for i in range(110):
		await physics_frame
		boss_traced = boss_traced or boss_trail.visible
	_check(boss_traced, "Cronos: trilha do membro em movimento")
	_check(duel.stage == &"end" and session.last_result == &"defeat", "derrota encerra a sessão")
	_check(is_instance_valid(duel.hud.defeat) and duel.hud.defeat.retry_button.has_focus(), "derrota abre escolhas com tentar novamente em foco")
	duel.hud.defeat.equip_button.pressed.emit()
	_check(duel.hud._front.panel.mode == "normal", "derrota abre equipamento editável")
	duel.hud._front._go_back()
	_check(duel.audio.level == -1, "derrota silencia a trilha de combate")
	duel.hud.back.pressed.emit()
	_check(session.route == &"menu", "volta ao menu")
	main.active.confirm.pressed.emit()
	var defeated: Node = main.active
	defeated._finish(&"defeat")
	defeated.hud.defeat.retry_button.pressed.emit()
	_check(main.active != defeated and session.route == &"combat" and session.last_result == &"", "tentar novamente reinicia o mesmo encontro")
	main.active.hud.back.pressed.emit()
	_task_encounter(session, main)
	session.start_duel()
	duel = main.active
	while duel.stage == &"intro":
		await physics_frame
	duel.fight.boss._begin_phase()
	duel.fight.boss.age = 3.2
	duel.fight.boss._step_phase(3.2)
	_check(duel.audio.level == 2, "trilha acompanha a segunda fase")
	duel.fight.boss._begin_phase()
	duel.fight.boss.age = 3.2
	duel.fight.boss._step_phase(3.2)
	_check(duel.audio.level == 3, "trilha acompanha a terceira fase")
	duel.fight.boss._kneel()
	duel.fight.boss.begin_execution()
	duel.fight.boss.end_execution()
	_check(session.last_result == &"victory" and duel.audio.level == 4, "vitória inicia a trilha de encerramento")
	duel.hud.back.pressed.emit()
	_check(not duel.audio.is_inside_tree() and duel.audio.level == -1, "saída do duelo encerra o áudio")
	for button: Button in main.active._menu_buttons:
		if button.get_meta(&"label") == "Treino":
			button.pressed.emit()
			break
	_check(main.active.screen == &"chars", "Treino abre a seleção de personagem")
	main.active.panel.hero_id = "thomas"
	main.active._pick_stage()
	main.active.confirm.pressed.emit()
	if main.active.screen == &"loading":
		main.active._opts.done.call()
	_check(session.route == &"combat" and session.encounter.boss == &"dummy"
		and session.encounter.mode == &"training" and session.encounter.party == [&"thomas"],
		"Treino abre luta com o boneco e o herói selecionado")
	if session.route == &"combat" and main.active.fight != null:
		_check(main.active.models.get("cronos", {}).has("rig") and main.active.models.get("thomas", {}).has("rig"),
			"Treino carrega os modelos procedurais de Thomas e do boneco")
		var dummy = main.active.fight.boss
		var anchor: Vector3 = dummy.position
		dummy.damage(dummy.max_hp * 2.0, 1000.0)
		for i in 720:
			dummy.tick({"position": anchor + Vector3.FORWARD})
		_check(dummy.hp == dummy.max_hp and dummy.position == anchor and dummy.current_attack.is_empty(),
			"boneco não sai do lugar, não revida e recupera a vida no treino")
	main.queue_free()
	await process_frame
	print("Duelo: %d falha(s)." % failures)
	var duel_failures := failures
	ProgressChecks.run(_check)
	print("Persistência e controles: %d falha(s)." % (failures - duel_failures))
	var progress_failures := failures
	GearChecks.run(_check)
	print("Equipamento e ícones: %d falha(s)." % (failures - progress_failures))
	var gear_failures := failures
	MenuChecks.run(root, _check)
	print("Menus: %d falha(s)." % (failures - gear_failures))
	quit.call_deferred(1 if failures else 0)


func _task_encounter(session: Node, main: Node) -> void:
	_check(not session.start_duel({"boss": &"missing"}) and not session.start_duel({"task": &"missing"})
		and session.route == &"menu", "descritores inválidos não abrem duelo")
	if not session.start_duel({"boss": &"bruce", "arena": &"dome", "mode": &"castle", "task": &"Duelist"}):
		_check(false, "Session abre Bruce com Duelist")
		return
	var duel: Node = main.active
	duel.set_physics_process(false)
	_check(duel.fight.boss.id == &"bruce" and duel.task != null and duel.task.id == &"Duelist"
		and duel.models.get("cronos", {}).get("asset") == &"bruce" and duel.arena_view.arena_id == "dome", "Bruce e Duelist carregam modelo e arena próprios")
	var events: Array[Dictionary] = []
	duel.encounter_feedback.connect(func(source: StringName, event: StringName, data: Dictionary) -> void:
		events.append({"source": source, "kind": event, "data": data}))
	duel.stage = &"fight"
	var fight: Simulation = duel.fight
	var no_actions: Array[StringName] = []
	fight.hitstop = DT
	duel._step_encounter(DT, Vector3.ZERO, Vector2.ZERO, no_actions, false, false)
	_check(fight.clock == 0.0 and duel.task.elapsed == 0.0, "hitstop congela duelo e missão")
	fight.boss.damage(10.0, 0.0)
	fight.boss.dispatch(&"playable_probe", {})
	duel._step_encounter(DT, Vector3.ZERO, Vector2.ZERO, no_actions, false, false)
	_check(duel.task.elapsed == DT and events.any(func(event: Dictionary) -> bool:
		return event.source == &"boss" and event.kind == &"playable_probe" and event.data.boss == &"bruce")
		and events.any(func(event: Dictionary) -> bool:
		return event.source == &"task" and event.kind == &"damage" and event.data.target == &"bruce"),
		"fila de chefe e missão chega à cena no mesmo passo de combate")
	fight.player_hp = 67.0
	fight.aura = 38.0
	fight.stamina = 52.0
	fight.flask = 0
	_check(not session.shift_encounter({"boss": &"missing", "arena": &"crypt"}, {"player": fight.player_snapshot()})
		and session.encounter.boss == &"bruce", "troca inválida preserva o encontro")
	fight.boss.last_stand.used = true
	fight.boss.damage(fight.boss.hp + 1.0, 0.0)
	if fight.boss.state == &"kneel" and fight.boss.begin_execution():
		fight.boss.end_execution()
	for i in 800:
		duel._step_encounter(DT, Vector3.ZERO, Vector2.ZERO, no_actions, false, false)
		if duel.fight != fight:
			break
	_check(main.active == duel and session.route == &"combat" and session.last_result == &""
		and session.encounter.boss == &"alkor" and session.encounter.arena == &"crypt"
		and duel.fight.boss.id == &"alkor" and duel.task != null and duel.task.id == &"Crypt",
		"vitória da missão troca Bruce por Alkor na mesma cena")
	_check(duel.fight.player_hp == 67.0 and duel.fight.aura == 38.0 and duel.fight.stamina == 52.0 and duel.fight.flask == 0,
		"troca preserva vida, energia, stamina e frasco")


func _check(condition: bool, message: String) -> void:
	if condition:
		print("OK: " + message)
	else:
		failures += 1
		push_error("Falhou: " + message)
