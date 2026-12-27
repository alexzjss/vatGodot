extends SceneTree

const Task := preload("res://scripts/tasks/task_base.gd")
const Registry := preload("res://scripts/tasks/task_registry.gd")
const Shift := preload("res://scripts/tasks/encounter_shift.gd")
const Squad := preload("res://scripts/tasks/squad_controller.gd")
const Vehicle := preload("res://scripts/tasks/mount_vehicle.gd")
const Dragon := preload("res://scripts/tasks/dragon_controller.gd")
const DT := 1.0 / 120.0

var failures := 0


func _initialize() -> void:
	_tasks()
	_flight()
	_squad()
	_shift()
	_vehicle()
	_dragon()
	print("Missões: %d falha(s)." % failures)
	quit(1 if failures else 0)


func _tasks() -> void:
	var registry := Registry.new()
	var entries: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/bosses.json"))
	_check(registry.knows(&"Brink") and registry.create_for_boss(&"depths") != null, "referência com adaptador de campanha")
	_check(registry.register(&"Probe", func() -> Task: return Task.new())
		and registry.register_for_boss(&"depths", func() -> Task: return Task.new())
		and registry.create(&"Probe").id == &"Probe", "registro de fábrica")
	_check(not registry.register(&"Flight", func() -> Task: return Task.new()) and registry.create(&"flight") == null, "duplicata e caixa do ID")
	var task := registry.create_for_boss(&"depths", {"at": 1})
	_check(task != null and task.id == &"Brink" and task.phase == 1, "criação usando bosses.json")
	_check(registry.create(entries.trovao.task).id == &"Flight" and registry.create(&"Flight").id == &"Flight", "criação por nome e metadado")
	registry.register_for_boss(&"redgiant", func() -> Task: return Squad.new())
	registry.register_for_boss(&"fallen", func() -> Task: return Dragon.new())
	_check(registry.create_for_boss(&"redgiant") is Squad and registry.create_for_boss(&"fallen") is Dragon
		and registry.create(&"Stand") == null, "chefes com nome de task repetido podem ter fábricas diferentes")
	task.step(0.1)
	_check(task.elapsed == 0.0 and task.drain_feedback().is_empty(), "não avança fora de 120 Hz")
	task.step(DT)
	task.set_objective(&"pace", {"score": 2})
	var snapshot := task.get_state()
	snapshot.objectives.pace.score = 99
	task.on_damage(&"cronos", 2.0)
	task.on_kill(&"cronos")
	task.on_phase(2)
	task.finish(&"victory")
	task.finish(&"defeat")
	task.step(DT)
	_check(task.is_finished() and task.result == &"victory" and task.elapsed == DT and task.objectives.pace.score == 2, "ciclo e snapshot da missão")
	var events := task.drain_feedback()
	_check(events.map(func(e: Dictionary) -> StringName: return e.kind) == [&"damage", &"kill", &"phase", &"finished"]
		and task.drain_feedback().is_empty(), "fila de feedback FIFO")
	task.setup()
	_check(not task.is_finished() and task.objectives.is_empty(), "reinício de missão")


func _flight() -> void:
	var task := Registry.new().create_for_boss(&"agouro", {"arena": &"gallery", "task": &"Flight"})
	_check(task.get_state().position == Vector3.ZERO, "fuga começa no início da galeria")
	task.player = {"position": Vector3(0, 0, -25)}
	task.step(DT)
	_check(task.get_state().falling, "buraco sem salto causa queda")
	task.player = {}
	for i in 104:
		task.step(DT)
	_check(task.get_state().position.z < -26.7 and not task.get_state().falling, "queda reposiciona após recuperação")
	task.player = {"position": Vector3(0, 0, -132)}
	task.step(DT)
	for i in 1130:
		task.step(DT)
	_check(task.result == &"exit", "portal encerra a fuga")


func _squad() -> void:
	var squad := Squad.new()
	var unit := {"id": &"soldier", "hp": 20.0, "from": Vector3(0, 0, 2.6), "shield": true, "tune": {"block": 0.12}}
	squad.setup({"pool": 1, "waves": [[unit, unit], [unit]], "moves": [{"id": &"ram", "w": 1, "from": 2.6}]})
	_check(squad.spawn({}) == -1 and squad.live_count() == 0, "spawn inválido")
	for i in 20:
		squad.step(DT)
	_check(squad.wave == 0 and squad.live_count() == 1 and squad.pending.size() == 1, "primeira onda respeita capacidade")
	_check(is_equal_approx(squad.strike(0, 10.0, Vector3(0, 0, 5)), 1.2), "escudo reduz golpe frontal")
	for i in 200:
		squad.step(DT)
		if squad.members[0].state == &"attack":
			break
	_check(squad.token == 0 and squad.members[0].state == &"attack", "token autoriza ataque coordenado")
	squad.attack_finished(0)
	_check(squad.token == -1 and squad.rest > 0.0, "recuperação devolve token")
	for count in 3:
		_check(squad.live_count() == 1 and squad.wave == (0 if count < 2 else 1), "reforço/onda %d" % count)
		squad.strike(0, 21.0, Vector3.ZERO, true)
		for i in 650:
			squad.step(DT)
			if squad.is_finished() or squad.live_count() == 1:
				break
	var kills := squad.drain_feedback().filter(func(e: Dictionary) -> bool: return e.kind == &"kill")
	_check(squad.is_finished() and squad.result == &"victory" and kills.size() == 3, "onda final aguarda a última eliminação")
	squad.setup({"waves": [[{}]]})
	squad.step(DT)
	squad.step(DT)
	_check(squad.is_finished() and squad.live_count() == 0, "onda inválida não trava a fila")


func _shift() -> void:
	var shift := Shift.new()
	var current := {"boss": &"cronos", "arena": &"courtyard",
		"player": {"hp": 42.0, "max_hp": 100.0, "energy": 63.0, "flask": 0},
		"allies": [{"id": &"mikhail", "hp": 0.0, "max_hp": 120.0, "fell": true},
			{"id": &"thomas", "hp": 0.0, "max_hp": 100.0, "fell": true, "story_removed": true}],
		"down": [&"mikhail", &"thomas"], "mark": &"start", "hazards": [&"old"]}
	var same := shift.shift(current, {"arena": &"tower", "last": true})
	_check(same.allies[0].hp == 0.0 and same.mark == &"start", "troca só de arena mantém caídos e checkpoint")
	var next := shift.shift(current, {"boss": &"trovao", "arena": &"tower", "drop": true, "at": 1})
	_check(next.player.hp == 42.0 and next.player.energy == 63.0 and next.player.flask == 0, "vida, energia e frasco atravessam trecho")
	_check(next.allies[0].hp == 36.0 and next.allies[1].hp == 0.0 and next.down == [&"thomas"], "só aliado elegível volta com 30%")
	_check(next.cinematic and next.player.altitude == 13.0 and next.hazards.is_empty() and current.hazards.size() == 1, "entrada com queda e estado isolado")
	_check(shift.shift(current, {}).is_empty(), "transição inválida")


func _vehicle() -> void:
	var ride := Vehicle.new()
	ride.setup({"stamina": 20.0, "sprint_drain": 5.0})
	ride.controls = {"wish": Vector3.BACK}
	ride.step(DT)
	_check(ride.position == Vector3.ZERO and ride.mount(&"shinkai") and not ride.mount(&"mikhail"), "controle precisa de cavaleiro")
	ride.controls.sprint = true
	for i in 120:
		ride.step(DT)
	_check(is_equal_approx(ride.speed, 15.5 * (1.0 - exp(-1.5))) and is_equal_approx(ride.stamina, 15.0), "galope e estamina a 120 Hz")
	ride.controls = {"wish": Vector3.RIGHT, "jump": true}
	ride.step(DT)
	_check(is_equal_approx(ride.yaw, 2.7 * 0.7 * DT) and ride.altitude > 0.0, "curva em velocidade e salto")
	ride.setup({"mode": &"escort", "route": [Vector3(0, 0, 4)], "walk": 2.1})
	for i in 600:
		ride.step(DT)
	_check(ride.result == &"victory", "escolta conclui rota")


func _dragon() -> void:
	var dragon := Dragon.new()
	dragon.setup()
	_check(dragon.part(&"missing") == null and not dragon.dive(Vector3.ZERO, 0.0, -1.0), "parte/mergulho inválidos")
	dragon.takeoff(Vector3(0, 10, 0))
	dragon.pilot = Vector2(1, 0)
	for i in 220:
		dragon.step(DT)
	_check(dragon.position == Vector3(8.5, 10, 0) and dragon.part(&"head") != dragon.part(&"tail"), "voo, limite e partes")
	_check(dragon.dive(Vector3.ZERO, 0.0, 0.5), "início de mergulho")
	for i in 200:
		dragon.step(DT)
	_check(dragon.state == &"aloft" and dragon.drain_feedback().any(func(e: Dictionary) -> bool: return e.kind == &"dive_pass"), "mergulho retorna ao voo")
	var actor := {"id": &"shinkai", "position": Vector3.ZERO}
	_check(dragon.breathe(actor, {"inhale": 0.5}) and not dragon.breathe(actor, {}), "sopro não sobrepõe outro")
	for i in 100:
		dragon.step(DT)
	_check(dragon.drain_feedback().any(func(e: Dictionary) -> bool: return e.kind == &"breath_hit" and e.data.damage == 12.0), "sopro acerta após inspirar")
	dragon.ground(Vector3.ZERO)
	for i in 120:
		dragon.step(DT)
	_check(dragon.state == &"felled" and is_equal_approx(dragon.position.y, 0.62), "fase terrestre")
	_check(dragon.call_mount(&"shinkai", actor), "chamada da montaria")
	for i in 100:
		dragon.step(DT)
	_check(dragon.state == &"mount" and dragon.mount_progress == 1.0, "sela concluída a 120 Hz")


func _check(condition: bool, label: String) -> void:
	if condition:
		print("OK: " + label)
	else:
		failures += 1
		push_error("Falhou: " + label)
