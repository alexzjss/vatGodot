extends SceneTree

const Simulation := preload("res://scripts/combat/duel_state.gd")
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
	_check(duel.models.shinkai.anim.has_animation(&"heavy"), "clipe importado: Shinkai pesado")
	_check(duel.models.cronos.anim.has_animation(&"jab3"), "clipe importado: Cronos jab3")
	_check(is_equal_approx(duel.camera.fov, 50), "FOV da câmera")
	_check(duel.audio.level == -1, "trilha silenciosa durante a introdução")
	while duel.stage == &"intro":
		await physics_frame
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
	_check(is_equal_approx(before - fight.boss_hp, 56 * float(data.shinkai.power)), "golpe pesado")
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
	simultaneous.phase = data.tune.boss.phaseHp.size() - 1
	simultaneous.boss_hp = 1.0
	simultaneous.player_hp = 1.0
	simultaneous.queue_action(&"light")
	simultaneous.step(DT, Vector3.ZERO, false)
	simultaneous.player_age = simultaneous.moves.hits[0] / simultaneous.player_rate - DT / 2.0
	simultaneous._receive(attacks.jab3.hits[0])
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
	for i in range(110):
		await physics_frame
	_check(duel.stage == &"end" and session.last_result == &"defeat", "derrota encerra a sessão")
	_check(duel.audio.level == -1, "derrota silencia a trilha de combate")
	duel.hud.back.pressed.emit()
	_check(session.route == &"menu", "volta ao menu")
	session.start_duel()
	duel = main.active
	while duel.stage == &"intro":
		await physics_frame
	duel.fight._boss_damage(duel.fight.boss_hp, 0, false)
	_check(duel.audio.level == 2, "trilha acompanha a segunda fase")
	duel.fight._boss_damage(duel.fight.boss_hp, 0, false)
	_check(duel.audio.level == 3, "trilha acompanha a terceira fase")
	duel.fight._boss_damage(duel.fight.boss_hp, 0, false)
	_check(session.last_result == &"victory" and duel.audio.level == 4, "vitória inicia a trilha de encerramento")
	duel.hud.back.pressed.emit()
	_check(not duel.audio.is_inside_tree() and duel.audio.level == -1, "saída do duelo encerra o áudio")
	main.queue_free()
	await process_frame
	print("Duelo: %d falha(s)." % failures)
	quit.call_deferred(1 if failures else 0)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("OK: " + message)
	else:
		failures += 1
		push_error("Falhou: " + message)
