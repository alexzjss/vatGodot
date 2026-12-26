extends SceneTree

const Data = preload("res://scripts/world/data.gd")
const Foes = preload("res://scripts/world/foes.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var session := root.get_node("Session")
	_check(session.route == &"title", "abertura")
	main.active.confirm.pressed.emit()
	_check(session.route == &"menu", "abertura → menu")
	main.active.world.pressed.emit()
	var world: Node = main.active
	_check(session.route == &"world" and world.task.zone == "land", "menu → mundo aberto")
	world.persistent = false
	var steps: int = world.steps
	_press_map_key()
	var chart: Control = world.tactical_map
	_check(is_instance_valid(chart) and chart.player_point == world.player.position, "M abre o mapa com o jogador")
	if not is_instance_valid(chart):
		quit(1)
		return
	await physics_frame
	await physics_frame
	_check(world.steps == steps, "mapa pausa a exploração")
	_press_map_key()
	_check(world.tactical_map == null, "M fecha o mapa")
	world.get_node("Interface/Margem/Texto/Mapa").pressed.emit()
	_check(is_instance_valid(world.tactical_map), "botão do HUD abre o mapa")
	if not is_instance_valid(world.tactical_map):
		quit(1)
		return
	world.tactical_map.close_requested.emit()
	_check(world.tactical_map == null, "Voltar no mapa retoma o mundo")

	var group: Dictionary = Foes.groups("land", Vector3.ZERO)[0]
	var at := Data.point(group.at)
	world._place(at, 0.73)
	world.task.state.flags.flow_test = 1
	world.task.switch_hero("thomas")
	var hero: String = world.task.hero
	var position: Vector3 = world.player.position
	var kills: int = world.task.state.kills
	world.task.encounter_step(position, false)
	await process_frame
	_check(session.route == &"combat" and session.encounter.get("encounter_id") == StringName(group.id)
		and session.encounter.get("enemies") == group.kinds, "encontro de campo encaminha IDs ao duelo")
	if session.route != &"combat" or main.active.fight == null:
		_check(false, "duelo instanciado")
		quit(1)
		return
	var duel: Node = main.active
	var results := []
	session.encounter_finished.connect(func(result: StringName) -> void: results.append(result))
	duel.fight.phase = duel.fight.tune.boss.phaseHp.size() - 1
	duel.fight._boss_damage(duel.fight.boss_hp + 1.0, 0.0, false)
	_check(duel.stage == &"end" and results == [&"victory"], "duelo entrega o resultado à sessão")
	duel.hud.back.pressed.emit()
	world = main.active
	_check(session.route == &"world" and session.world_state.is_empty() and session.encounter.is_empty(),
		"Voltar consome o snapshot e retorna ao mundo")
	_check(world.player.position == position and is_equal_approx(world.camera_yaw, 0.73)
		and world.task.hero == hero and world.task.state.flags.flow_test == 1, "posição, câmera, herói e progresso restaurados")
	_check(not world.task.field.battle and world.task.field.defeated.has(group.id)
		and world.task.state.kills == kills + group.kinds.size(), "vitória resolve o encontro e registra as baixas")
	print("Fluxo do mundo aberto: %d falha(s)." % failures)
	main.queue_free()
	await process_frame
	quit(failures)


func _press_map_key() -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_M
	key.pressed = true
	Input.parse_input_event(key)
	Input.flush_buffered_events()


func _check(ok: bool, label: String) -> void:
	if ok:
		print("OK: " + label)
	else:
		failures += 1
		push_error(label)
