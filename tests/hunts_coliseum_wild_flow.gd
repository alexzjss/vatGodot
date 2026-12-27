extends SceneTree

const Registry := preload("res://scripts/tasks/task_registry.gd")
const Task := preload("res://scripts/tasks/task_base.gd")
const DT := Task.STEP

var _registry := Registry.new()
var _failures := 0


func _initialize() -> void:
	_hunts()
	_coliseum()
	_frontier()
	_wild()
	print("Caçadas, Coliseu, Fronteira e Mundo Aberto: %d falha(s)." % _failures)
	quit(int(_failures > 0))


func _hunts() -> void:
	var camp := _registry.create(&"Camp", {"scope": &"hunts"})
	var campaign_camp := _registry.create_for_boss(&"camp")
	_check(camp != null and campaign_camp != null and camp.get_script() != campaign_camp.get_script(),
		"Camp seleciona a variante da caçada sem substituir a campanha")
	_check(not camp.interact(&"contract", &"storm") and not camp.interact(&"contract", &"missing"), "acampamento bloqueia tempestade e contratos inválidos")
	_check(camp.interact(&"contract", &"piasa") and camp.interact(&"contract", &"piasa"), "mural lê e aceita contrato")
	_ticks(camp, 1.51)
	var piasa := _registry.create_for_boss(camp.next_leg.boss, camp.next_leg)
	_check(piasa.interact(&"examine") and not piasa.interact(&"lined_shot"), "Piasa exige duas hastes")
	piasa.interact(&"rod", &"", 0)
	piasa.interact(&"rod", &"", 1)
	_check(piasa.interact(&"lined_shot") and piasa.objectives.hunt.hp == 4300, "tiro alinhado derruba Piasa")
	piasa.on_damage(&"piasa", 4000.0)
	_ticks(piasa, 5.61)
	_check(piasa.result == &"exit" and &"piasa" in piasa.progress.done, "Piasa encerra o contrato")

	var forest := _registry.create_for_boss(&"wendigo")
	forest.interact(&"trace", &"", 0)
	_check(not forest.interact(&"trace", &"", 0), "o mesmo rastro não conta duas vezes")
	forest.interact(&"trace", &"", 1)
	_ticks(forest, 2.41)
	_check(forest.interact(&"rift") and forest.interact(&"nest"), "Hudson cruza o Reino Sombrio")
	_ticks(forest, 13.01)
	_check(forest.objectives.hunt.targets.size() == 1, "Wendigo chama filhote")
	forest.player.position = forest.boss_position
	forest.player.hp = 100.0
	_ticks(forest, 6.0)
	_check(_has(forest.drain_feedback(), &"minion_pounce") and forest.player.hp < 100.0, "filhote coordenado avança e atinge o jogador")
	forest.on_kill(&"wendigo")
	for i in 4:
		forest.interact(&"salt", &"", i)
	_check(forest.interact(&"seal"), "ritual de sal libera o selo")
	_ticks(forest, 7.61)
	var river := _registry.create_for_boss(forest.next_leg.boss, forest.next_leg)
	_ticks(river, 11.42)
	_check(_has(river.drain_feedback(), &"horse_charge"), "o Cavaleiro auxilia no rio")
	_check(not river.interact(&"horse"), "o Cavaleiro não repete a investida em andamento")
	_ticks(river, 1.25)
	_check(_has(river.drain_feedback(), &"horse_hit") and river.objectives.hunt.hp < 6200.0,
		"a investida atravessa o rio e causa dano à serpente")
	for i in 3:
		river.interact(&"post", &"", i)
	_ticks(river, 8.51)
	_check(&"hudson" in river.progress.spared, "destruir os postes liberta a serpente")

	var mine := _registry.create_for_boss(&"thunder")
	for i in 3:
		_check(mine.interact(&"shoo"), "enxotar Squonk")
		_ticks(mine, 1.41)
	mine.on_kill(&"thunder")
	_check(mine.objectives.hunt.hp == 2800.0 and not mine.is_finished(), "o pássaro não morre")
	_check(mine.interact(&"take_egg") and mine.interact(&"return_egg"), "devolver o ovo")
	_ticks(mine, 7.61)
	_check(&"mine" in mine.progress.spared, "mina encerrada sem matar o pássaro")

	var snow := _registry.create_for_boss(&"primordial")
	snow.interact(&"examine")
	_ticks(snow, 14.01)
	_check(_has(snow.drain_feedback(), &"rider_wave"), "a neve traz a cavalaria")
	snow.on_damage(&"primordial", 100.0)
	_check(snow.objectives.hunt.hp == 6365.0, "couro reduz o dano")
	snow.interact(&"frost", &"stone")
	snow.on_damage(&"primordial", 100.0)
	_check(snow.objectives.hunt.hp == 6175.0, "o frio abre o peito")

	var swamp := _registry.create_for_boss(&"frogman", {"player": {"hp": 100.0, "position": Vector3.ZERO}})
	swamp.interact(&"examine")
	_check(not swamp.shock_water() and swamp.player.hp == 100.0, "o deque protege da eletricidade")
	swamp.player.position = Vector3(0, 0, -7)
	swamp.step(DT)
	_check(swamp.shock_water() and swamp.player.hp < 100.0 and is_equal_approx(swamp.hud.pace, .72),
		"água diminui a marcha e conduz eletricidade")
	for i in 3:
		swamp.on_damage(&"cocoon_0", 1.0)
	_check(not swamp.objectives.hunt.targets.has(&"cocoon_0"), "três golpes abrem um casulo")
	swamp.on_kill(&"frogman")
	_ticks(swamp, 6.41)
	_check(&"swamp" in swamp.progress.done, "o fim do combate liberta os demais casulos")

	var storm := _registry.create_for_boss(&"raven")
	_ticks(storm, 6.21)
	storm.on_damage(&"raven", 6000.0)
	_check(storm.objectives.hunt.state == &"sky" and not storm.interact(&"parry"), "metade da vida inicia voo, sem aparo adiantado")
	_ticks(storm, 10.71)
	for i in 3:
		_ticks(storm, 1.2)
		_check(storm.interact(&"parry"), "aparar mergulho aéreo")
		_ticks(storm, .95)
		_check(storm.interact(&"heavy"), "golpear o olho aberto")
		if i < 2:
			_ticks(storm, 4.01)
	_ticks(storm, 8.82)
	_check(storm.result == &"win" and &"storm" in storm.progress.done, "três golpes encerram a tempestade")
	var aerial := _registry.create_for_boss(&"raven", {"player": {"hp": 100.0}})
	_ticks(aerial, 6.21)
	aerial.on_damage(&"raven", 6000.0)
	aerial.player.flight_light = true
	_ticks(aerial, 14.5)
	var flight_events := aerial.drain_feedback()
	_check(_has(flight_events, &"air_lightning") and _has(flight_events, &"golden_lightning")
		and aerial.player.hp < 100.0 and aerial.objectives.hunt.flight_mount.state == &"aloft",
		"raios aéreos atingem a montaria e ela pode revidar")
	var lost := _registry.create_for_boss(&"raven", {"player": {"hp": 0.0}})
	lost.step(DT)
	_check(lost.result == &"defeat", "jogador derrotado na caçada")


func _coliseum() -> void:
	var bout := _registry.create(&"Bout", {"player": {"hp": 60.0, "max_hp": 100.0, "flask": 0}})
	for i in 7:
		_check(bout.objectives.bout.round == i + 1 and not bout.objectives.bout.final, "ordem das sete rodadas")
		_ticks(bout, 3.11)
		bout.on_kill(bout.objectives.bout.opponent)
		_ticks(bout, 5.41)
		_check(bout.transition.player.hp == 60.0 and bout.transition.player.flask == 0, "shift não recarrega vida nem frasco")
		bout = _registry.create_for_boss(bout.next_leg.boss, bout.transition)
	_check(bout.objectives.bout.final, "Azrael entra depois das sete rodadas")
	_ticks(bout, 7.61)
	bout.on_kill(&"colazrael")
	_check(not bout.strike_seal(), "selo não aceita golpe antes do tempo")
	_ticks(bout, 9.51)
	_check(bout.strike_seal(), "selo aceita golpe na janela")
	_ticks(bout, 8.41)
	_check(bout.result == &"win", "torneio concluído")
	var practice := _registry.create_for_boss(&"colray", {"mode": &"duel",
		"player": {"kit": {"weapon": &"axe", "skills": [&"disparo", &"wind"], "acc": [&"rifle"]}}})
	_check(practice.player.kit == {"weapon": &"bare", "skills": [null, &"wind"], "acc": [null]},
		"armas, disparo e acessórios proibidos ficam fora do ringue")
	practice.on_kill(&"colray")
	_ticks(practice, 5.41)
	_check(practice.result == &"win" and practice.next_leg.is_empty(), "duelo não avança chave")


func _frontier() -> void:
	var judge := _registry.create(&"Judgement", {"scope": &"frontier", "player": {"hp": 100.0}})
	var engine := _registry.create_for_boss(&"engine")
	_check(engine != null and engine.id == &"Judgement" and engine.get_script() != judge.get_script(), "Judgement da Fronteira não substitui engine")
	judge.on_phase(1)
	_check(judge.fall_from_bridge(Vector3.LEFT) and judge.player.hp < 100 and _has(judge.drain_feedback(), &"bridge_collapse"), "ponte cai e reposiciona com dano")
	var hp: float = judge.player.hp
	judge.on_boss_effect(&"judge_echo", {"boss": &"engine"})
	_ticks(judge, 1.4)
	_check(judge.player.hp == hp and not _has(judge.drain_feedback(), &"judge_echo_spawned"), "outro chefe não invoca eco")
	judge.on_boss_effect(&"judge_echo", {"boss": &"rhadamanthus", "mirror": true})
	_ticks(judge, 1.4)
	_check(judge.player.hp < hp and _has(judge.drain_feedback(), &"judge_echo_spawned"), "veredito devolve o golpe do herói")
	judge.on_kill(&"rhadamanthus")
	_ticks(judge, 10.02)
	var gate := _registry.create_for_boss(judge.next_leg.boss, {"leg": judge.next_leg})
	_ticks(gate, 2.21)
	gate.on_kill(&"headsman")
	_check(gate.objectives.frontier.remaining == 1 and gate.next_leg.is_empty(), "portão não abre após apenas uma baixa")
	gate.on_kill(&"royal")
	_ticks(gate, 6.41)
	var audience := _registry.create_for_boss(gate.next_leg.boss, {"leg": gate.next_leg})
	_ticks(audience, 3.01)
	audience.on_phase(2)
	_check(audience.objectives.frontier.phase == 2, "Sirius avança de fase")
	audience.player.hp = 100.0
	audience.on_boss_effect(&"sirius_throw", {"boss": &"sirius"})
	_check(audience.hud.cinematic and not audience.climb_input(&"heavy"), "arremesso trava o duelo até a escalada")
	_ticks(audience, 1.36)
	_ticks(audience, .71)
	_ticks(audience, 1.05)
	_check(not audience.climb_input(&"light"), "entrada incorreta desliza da saliência")
	for action in [&"heavy", &"light", &"dodge", &"heavy", &"parry"]:
		_ticks(audience, .36)
		_ticks(audience, 1.06)
		_check(audience.climb_input(action), "entrada de escalada: %s" % action)
		if action != &"dodge":
			_ticks(audience, .43)
	_check(not audience.hud.cinematic and audience.player.altitude == 0.0 and audience.player.hp < 100.0, "retorna pela janela")
	audience.on_kill(&"sirius")
	_ticks(audience, 19.02)
	_check(audience.result == &"win" and _has(audience.drain_feedback(), &"redeemed"), "a audiência termina com Sirius livre")


func _wild() -> void:
	var land := _registry.create(&"Land")
	land.step(DT)
	_check(land.groups.is_empty() and not land.enter_encounter(&"missing"), "Land sem posição não ativa grupos")
	var catalog: Dictionary = land.load_data(land.PATH)
	var group: Dictionary = catalog.groups[0]
	var at := Vector3(float(group.at[0]), 0.0, float(group.at[2]))
	var roam := _registry.create(&"Land", {"zone": group.zone, "player": {"position": at}})
	roam.step(DT)
	_check(roam.groups.has(group.id) and roam.groups[group.id].state == &"fight", "Land encontra grupo pela posição")
	for member in roam.groups[group.id].members.keys():
		roam.on_kill(member)
	_check(group.id in roam.defeated and _has(roam.drain_feedback(), &"reward"), "Land marca grupo limpo e entrega recompensas")
	var cleared := _registry.create(&"Land", {"zone": group.zone, "player": {"position": at}, "cleared_chapters": [&"pecado"]})
	cleared.step(DT)
	_check(not cleared.groups.has(group.id), "Land remove o grupo Oni depois do capítulo Pecado")
	var night := _registry.create(&"Land")
	var far := Vector3(5000, 0, 5000)
	_check(not night.update_world({"position": far}), "Land rejeita posição sem região")
	_check(night.update_world({"position": far, "region": &"snow", "night": true,
		"ground_probe": func(point: Vector3) -> Vector3: return point}), "Land aceita posição e região externas")
	night.step(DT)
	_check(night.groups.size() == 1 and night.groups.values()[0].get("loose", false), "região nevada gera emboscada noturna")
	night.update_world({"position": far * 2, "region": &"snow"})
	_ticks(night, .26)
	_check(night.groups.is_empty(), "emboscada temporária some após afastamento")
	for target in [&"sata", &"mamonwild"]:
		var encounter := _registry.create_for_boss(target)
		encounter.on_kill(target)
		_check(encounter.next_leg.is_empty(), "não conclui durante a introdução")
		_ticks(encounter, 10.02)
		encounter.on_kill(target)
		_ticks(encounter, 10.52)
		_check(encounter.next_leg.task == &"Land" and encounter.next_leg.won == target
			and _has(encounter.drain_feedback(), &"reward"), "chefe Wild retorna com recompensa")
	var defeat := _registry.create(&"Square", {"scope": &"wild", "player": {"hp": 0.0}})
	_ticks(defeat, 3.42)
	_check(defeat.next_leg.get("lost") == true, "derrota de Square volta ao mundo")


func _ticks(task: Task, seconds: float) -> void:
	for i in ceili(seconds / DT):
		task.step(DT)


func _has(events: Array, kind: StringName) -> bool:
	return events.any(func(event: Dictionary) -> bool: return event.kind == kind)


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures += 1
		push_error("Falhou: " + label)
