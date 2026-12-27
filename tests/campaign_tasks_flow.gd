extends SceneTree

const Registry := preload("res://scripts/tasks/task_registry.gd")
const Task := preload("res://scripts/tasks/task_base.gd")
const DT := 1.0 / 120.0

var failures := 0
var registry := Registry.new()


func _initialize() -> void:
	_opening()
	_meet()
	_night()
	_journeys()
	_norte()
	_norte_door()
	_assault()
	_flight()
	_charlie()
	_ritual()
	_tower_escape()
	_cinzeiro()
	_catalog()
	_waves()
	_castle_waves()
	_camp_survival()
	_duel_phases()
	print("Missões da campanha: %d falha(s)." % failures)
	quit(1 if failures else 0)


func _opening() -> void:
	var opening := registry.create_for_boss(&"nightslasher")
	opening.step(DT)
	_check(opening.objectives.opening.state == &"playing" and not opening.is_finished(), "Opening aguarda a cena")
	opening.scene_finished = true
	opening.step(DT)
	_check(opening.result == &"exit" and opening.next_leg.arena == &"dominoStreet", "Opening transita para a cidade")
	var replay := registry.create(&"Opening", {"walked": [&"pro_star"]})
	replay.step(DT)
	_check(replay.is_finished(), "Opening não repete a cena já vista")


func _camp_survival() -> void:
	var camp := registry.create(&"Camp", {"scope": &"campaign", "player": {"hp": 100.0, "energy": 42.0, "flask": 0}})
	_check(camp != null, "Camp de campanha resolve pelo escopo")
	if camp == null:
		return
	_check(not camp.add_cold_zone(Vector3.ZERO) and camp.objectives.waves.alive == 0, "Camp rejeita zona na introdução")
	_ticks(camp, 553)
	_check(camp.objectives.waves.alive == 3 and camp.objectives.waves.pending == 2, "Camp envia três soldados na introdução")
	camp.player.effects = [&"tsukuyomi"]
	var progress: float = camp.objectives.eclipse.progress
	_check(camp.add_cold_zone(camp.player.position), "Camp simula o gelo plantado")
	_ticks(camp, 480)
	_check(camp.objectives.eclipse.progress == progress and camp.player.hp < 100.0 and is_equal_approx(camp.hud.pace, .62),
		"o frio causa dano e Tsukuyomi pausa só o eclipse")
	camp.player.position = Vector3(0, 0, -6)
	_ticks(camp, 320)
	_check(camp.objectives.eclipse.cold < .3 and camp.hud.pace == 1.0, "fogueira acesa desfaz o congelamento")
	var defeated := registry.create_for_boss(&"camp", {"player": {"hp": 0.0}})
	defeated.step(DT)
	_check(defeated.result == &"defeat" and defeated.next_leg.is_empty(), "Camp não avança se o jogador cair")
	var survivor := registry.create_for_boss(&"camp", {"player": {"hp": 80.0, "max_hp": 100.0, "energy": 42.0, "flask": 0,
		"position": Vector3.ZERO}})
	_ticks(survivor, 553)
	for i in 20000:
		for member: Dictionary in survivor.squad.members:
			if member.state == &"hunt":
				survivor.strike(member.slot, 1.0, survivor.player.position)
		survivor.step(DT)
		survivor.drain_feedback()
		if survivor.is_finished():
			break
	_check(survivor.result == &"exit" and survivor.next_leg.get("boss") == &"hooded" and survivor.next_leg.tower == 1.0,
		"o eclipse conclui as três ondas com soldados vivos e preserva a torre")
	_check(survivor.transition.get("player", {}).get("flask", -1) == 0, "Camp não recarrega o frasco")


func _meet() -> void:
	var wolf := registry.create_for_boss(&"voidwolf", {"to": {"boss": &"redfury"}})
	_check(not wolf.fire_orb(Vector3(0, 1.2, -4)), "Meet não dispara antes da luta")
	_ticks(wolf, 270)
	_check(wolf.fire_orb(Vector3(0, 1.2, -4)), "Meet dispara a esfera do Lobo do Void")
	_ticks(wolf, 40)
	_check(wolf.get_state().orbs.size() == 3, "Meet divide a esfera em três")
	wolf.on_kill(&"voidwolf")
	_ticks(wolf, 390)
	_check(wolf.result == &"exit" and wolf.next_leg.walked, "Meet retoma o caminho depois do Lobo")
	var fury := registry.create_for_boss(&"redfury")
	_ticks(fury, 1240)
	_check(fury.get_state().hidden and _has(fury.drain_feedback(), &"queue_attack"), "Meet esconde Red Fury e enfileira o ataque")
	fury.on_kill(&"redfury")
	_ticks(fury, 390)
	_check(fury.result == &"exit" and fury.next_leg.is_empty(), "Meet termina sem transição quando falta o próximo trecho")


func _night() -> void:
	var night := registry.create_for_boss(&"nsblade", {"walked": [&"pro_night"]})
	night.throw_chain()
	_check(night.hud.cinematic and night.chain.is_empty(), "Night não ataca na introdução")
	_ticks(night, 110)
	_check(night.objectives.night.stage == &"fight", "Night abre a luta após a introdução curta")
	night.throw_chain()
	night.boss = {"state": &"attack", "attack": &"wolf"}
	night.morph(true)
	_ticks(night, 120)
	_check(night.wolf and night.chain.is_empty(), "Night conserva a forma de lobo e expira a corrente")
	night.boss.state = &"idle"
	night.on_phase(1)
	_ticks(night, 535)
	_check(not night.wolf and night.objectives.night.ally_removed, "Night remove Ekklai na segunda fase")
	night.on_kill(&"nsblade")
	_ticks(night, 1160)
	_check(night.result == &"exit" and _has(night.drain_feedback(), &"musashi_arrives"), "Night encerra após a chegada de Musashi")
	var resumed := registry.create(&"Night", {"at": 1})
	_check(not resumed.hud.cinematic and resumed.objectives.night.ally_removed, "Night retoma sem Ekklai")
	var arrival := registry.create(&"Night", {"walked": true})
	_ticks(arrival, 110)
	_check(arrival.hud.cinematic, "Night distingue estrada percorrida de cena já vista")


func _journeys() -> void:
	var journey := registry.create(&"Journey", {"to": {"boss": &"cronos"},
		"road": {"finds": [{"at": Vector3(0, 0, 10), "name": &"letter"}]}})
	journey.traveler = {"distance": 10.0}
	_ticks(journey, 420)
	journey.traveler.examine = true
	journey.step(DT)
	_check(journey.objectives.road.clues == 1 and journey.hud.has("clue"), "Journey encontra uma pista ao alcance")
	journey.traveler.distance = 0.0
	journey.step(DT)
	_check(not journey.hud.has("clue"), "Journey fecha pista fora do alcance")
	journey.traveler.distance = -48.0
	_ticks(journey, 190)
	_check(journey.result == &"exit" and journey.next_leg.walked, "Journey chega ao fim")
	var walk := registry.create(&"Walk", {"road": {"bell": 8}, "to": {"boss": &"voidwolf"}})
	walk.traveler = {"distance": 7.0, "charge": true}
	_ticks(walk, 210)
	_check(walk.result == &"exit" and walk.next_leg.walked and _has(walk.drain_feedback(), &"bell"),
		"Walk toca o sino, permite avançar e marca a estrada percorrida")


func _norte() -> void:
	var voo := registry.create_for_boss(&"norte", {"party": [&"shinkai", &"thomas", &"mikhail"]})
	_ticks(voo, 480)
	_check(is_equal_approx(voo.objectives.landing.progress, 0.5) and voo.riders.size() == 3,
		"Voo avança na rota com dois dragões e três montados")
	_ticks(voo, 620)
	_check(voo.drakes[0].position.is_equal_approx(Vector3(-4.6, 0, -1)) and voo.next_leg.task == &"Ruas",
		"Voo pousa e solicita a próxima missão")
	var streets := registry.create_for_boss(voo.next_leg.boss, voo.next_leg)
	_check(streets.live_count() == 3 and streets.objectives.waves.remaining == 8, "Ruas inicia com três dos oito capangas")
	_check(streets.strike(-1, 240.0, Vector3.ZERO) == 0.0, "Ruas rejeita alvo inexistente")
	var most := 0
	for i in 4200:
		streets.step(DT)
		most = maxi(most, streets.live_count())
		for member: Dictionary in streets.members:
			if member.state in [&"idle", &"enter", &"attack"]:
				streets.strike(member.slot, 240.0, Vector3.ZERO)
		if streets.is_finished():
			break
	_check(streets.result == &"exit" and most <= 3 and streets.next_leg.task == &"Porta"
		and streets.members.all(func(member: Dictionary) -> bool: return member.state == &"yield"),
		"Ruas nocauteia os oito capangas sem mortes e segue para a porta")


func _norte_door() -> void:
	var door := registry.create(&"Porta")
	_ticks(door, 100)
	_check(door.hud.prompt == &"knock" and not door.objectives.door.open, "Porta aguarda batidas")
	door.controls.light = true
	_ticks(door, 315)
	_check(door.objectives.door.denied, "Porta recusa uma sequência errada")
	_ticks(door, 220)
	for count in [7, 2]:
		for i in count:
			door.controls.light = true
			door.step(DT)
		_ticks(door, 105)
	_ticks(door, 365)
	_check(door.result == &"exit" and door.next_leg.arena == &"barVelas", "Porta aceita sete batidas e duas")
	var skipped := registry.create(&"Porta")
	skipped.controls.charge = true
	_ticks(skipped, 480)
	_check(skipped.result == &"exit", "Porta permite pular mantendo o comando")


func _assault() -> void:
	var assault := registry.create_for_boss(&"akademia")
	_check(assault.live_count() == 3 and assault.objectives.waves.remaining == 12, "Assault alista a primeira onda")
	var max_live := 0
	for i in 6000:
		assault.step(DT)
		max_live = maxi(max_live, assault.live_count())
		for member: Dictionary in assault.members:
			if member.state in [&"idle", &"enter", &"attack"]:
				assault.strike(member.slot, 401, Vector3.ZERO, true)
		if assault.is_finished():
			break
	_check(max_live == 3 and assault.phase == 1 and assault.objectives.waves.remaining == 0
		and assault.next_leg.boss == &"headmaster", "Assault elimina as três ondas e muda para a sala do diretor")
	var resumed := registry.create(&"Assault", {"wave": 1})
	_check(resumed.objectives.waves.remaining == 9 and resumed.live_count() == 0, "Assault retoma pelo checkpoint")


func _flight() -> void:
	var flight := registry.create(&"Flight", {"arena": &"gallery", "player": &"shinkai",
		"party": [&"shinkai", &"mikhail", &"thomas"], "down": [&"thomas"]})
	_check(flight.get_state().companions.map(func(a: Dictionary) -> StringName: return a.id) == [&"mikhail", &"kaiser"],
		"Flight leva Kaiser e companheiros ainda de pé")
	_ticks(flight, 725)
	var stones: Array = flight.get_state().stones
	_check(stones.size() == 1 and is_equal_approx(stones[0].radius, 1.4), "Flight agenda pedra com raio original")
	if not stones.is_empty():
		flight.player.position = stones[0].position
	_ticks(flight, 125)
	_check(_has(flight.drain_feedback(), &"stone_hit"), "Flight testa colisão da pedra no impacto")
	flight.player.position = Vector3(0, 0, -130)
	_ticks(flight, 1750)
	_check(flight.get_state().companions[1].waiting, "Kaiser para antes do portal")
	flight.player.position = Vector3(0, 0, -132)
	_ticks(flight, 900)
	_check(flight.get_state().companions[1].exited and not flight.is_finished(), "Kaiser atravessa depois dos companheiros")
	_ticks(flight, 240)
	_check(flight.result == &"exit" and _has(flight.drain_feedback(), &"salute"), "Flight conclui a despedida no portal")


func _charlie() -> void:
	var flight := registry.create_for_boss(&"trovao")
	_check(flight.objectives.charlie.progress == 1.0 and not flight.mount(), "Flight do Trovão começa no solo e não permite montar")
	flight.boss = {"ridden": true, "mounted": true, "mount": 1.0}
	flight.on_damage(&"trovao", 1050.0)
	flight.step(DT)
	_check(flight.stage == &"felled", "Flight derruba Charlie após esgotar as asas")
	_ticks(flight, 670)
	_check(flight.stage == &"wing" and is_equal_approx(flight.wing_hp, 1050.0 * 1.25 * 0.55), "Flight recupera Charlie se ninguém montar")
	flight.on_damage(&"trovao", 1050.0)
	flight.step(DT)
	_check(flight.mount(), "Flight permite montar em Charlie abatido")
	_ticks(flight, 400)
	_check(flight.stage == &"ride" and flight.arena_y == -58.0, "Flight entra no duelo aéreo")
	_ticks(flight, 3200)
	_check(flight.stage == &"wing" and flight.arena_y == 0.0, "Flight retorna à torre após o duelo aéreo")


func _ritual() -> void:
	var ritual := registry.create(&"Ritual")
	_ticks(ritual, 360)
	_check(ritual.objectives.ritual.state == &"free" and ritual.progress > 0.0, "Ritual acelera sem pressão")
	ritual.boss = {"state": &"attack", "age": 1.0, "channel": Vector2(0.7, 4.6)}
	_ticks(ritual, 120)
	ritual.on_damage(&"omega", 3.0, {"heavy": true})
	_check(ritual.boss.state == &"recoil" and _has(ritual.drain_feedback(), &"chant_interrupted"), "Ritual interrompe cântico")
	ritual.on_phase(1)
	ritual.fall()
	_check(ritual.next_leg.task == &"Below" and ritual.next_leg.phase == 1, "Ritual preserva fase ao cair no salão")
	var below := registry.create(&"Below", ritual.next_leg)
	_check(below.phase == 1 and below.boss.hp == ritual.next_leg.hp, "Below inicia na fase e vida preservadas")
	var previous: float = below.progress
	_ticks(below, 400)
	_check(below.progress > previous, "Below mantém o ritual sem interferência")
	previous = below.progress
	below.on_damage(&"ritual", 700)
	_check(below.progress == previous, "Below não reduz o ritual ao acertar Ômega longe do círculo")
	var duo := registry.create_for_boss(&"ritual")
	duo.step(DT)
	duo.on_damage(&"salazar", 1300)
	_check(duo.salazar_hp == 1.0 and _has(duo.drain_feedback(), &"salazar_down"), "Duo derruba Salazar")
	_ticks(duo, 1442)
	_check(duo.salazar_hp == 650.0, "Duo recupera Salazar após doze segundos")


func _tower_escape() -> void:
	var reaping := registry.create_for_boss(&"azazel", {"weak": true})
	_check(reaping.id == &"Reaping" and reaping.boss.hp == 6880.0 and reaping.hud.cinematic,
		"Reaping aplica a vida reduzida e começa em cena")
	reaping.on_kill(&"azazel")
	_check(reaping.stage == &"intro", "Reaping ignora vitória prematura")
	_ticks(reaping, 841)
	_check(reaping.stage == &"fight" and reaping.objectives.noise.state == &"quiet", "Reaping começa o combate em silêncio")
	reaping.boss.state = &"attack"
	reaping.boss.listen = true
	reaping.player.velocity = Vector3(2, 0, 0)
	_ticks(reaping, 24)
	_check(reaping.objectives.noise.state == &"heard" and _has(reaping.drain_feedback(), &"noise"),
		"Reaping acusa corrida durante ataque que escuta")
	reaping.player.clear()
	_ticks(reaping, 120)
	_check(reaping.objectives.noise.state == &"quiet", "Reaping volta ao silêncio quando o jogador para")
	reaping.on_kill(&"omega")
	_check(reaping.stage == &"fight", "Reaping ignora a derrota de outro chefe")
	reaping.on_kill(&"azazel")
	_ticks(reaping, 889)
	_check(reaping.result == &"exit" and reaping.next_leg.task == &"Escape"
		and _has(reaping.drain_feedback(), &"tower_collapse"), "Reaping derruba a torre e abre a escadaria")

	var lost := registry.create(&"Escape", {"hp": 17.5})
	_ticks(lost, 440)
	_check(lost.result == &"defeat" and lost.hp == 0.0 and lost.next_leg.is_empty()
		and _has(lost.drain_feedback(), &"collapse_hit"), "Escape derrota o jogador parado alcançado pelo sangue")

	var fallen := registry.create(&"Escape", {"hp": 1000.0})
	for i in 850:
		fallen.player.velocity = Vector3(cos(fallen.angle), 0, -sin(fallen.angle)) * 9.0
		fallen.step(DT)
	var fall_events: Array = fallen.drain_feedback()
	_check(_has(fall_events, &"fall") and _has(fall_events, &"pit_hit"), "Escape pune vão atravessado sem salto")

	var escape := registry.create_for_boss(reaping.next_leg.boss, reaping.next_leg)
	escape.player.invulnerable = true
	escape.player.state = &"dodge"
	for i in 4000:
		escape.player.velocity = Vector3(cos(escape.angle), 0, -sin(escape.angle)) * 9.0
		escape.step(DT)
		if escape.is_finished():
			break
	var events: Array = escape.drain_feedback()
	_check(escape.result == &"exit" and escape.next_leg.task == &"Refuge"
		and _has(events, &"stone_impact") and _has(events, &"bar_rises") and not _has(events, &"fall"),
		"Escape atravessa os vãos, simula perigos e leva ao refúgio")
	var refuge := registry.create_for_boss(escape.next_leg.boss, escape.next_leg)
	_check(refuge.position.z == -26.0 and refuge.next_leg.is_empty(), "Refuge começa no portal sem próximo trecho")
	_ticks(refuge, 889)
	_check(refuge.result == &"exit" and refuge.position.z == -11.0 and refuge.hud.vault == 1.0
		and _has(refuge.drain_feedback(), &"vault_slam"), "Refuge fecha o cofre e encerra o capítulo")


func _cinzeiro() -> void:
	var ashes := registry.create_for_boss(&"cinzeiro")
	_ticks(ashes, 5000)
	_check(ashes.result == &"exit" and ashes.next_leg.task == &"Conves"
		and _has(ashes.drain_feedback(), &"outfit"), "Cinzas veste as armaduras e avança para o navio")
	var deck := registry.create_for_boss(ashes.next_leg.boss, ashes.next_leg)
	deck.charge = true
	_ticks(deck, 220)
	_check(not deck.is_finished() and deck.hud.skip == 0.0, "Convés exige soltar o comando herdado antes de pular")
	deck.charge = false
	deck.step(DT)
	deck.charge = true
	_ticks(deck, 205)
	_check(deck.result == &"exit" and deck.next_leg.boss == &"trovao2", "Convés avança para a caverna")
	var duel := registry.create_for_boss(&"trovao2", {"walked": [&"cinzeiro_caverna"]})
	_check(not duel.summon(), "Duelo não invoca a besta durante a entrada")
	_ticks(duel, 380)
	duel.boss = {"state": &"attack", "attack": &"flauta", "age": 0.61}
	duel.step(DT)
	_check(duel.stage == &"emerge", "Duelo invoca a besta com a flauta")
	duel.on_damage(&"trovao2", 129)
	duel.on_damage(&"trovao2", 1)
	_check(duel.stage == &"sink" and _has(duel.drain_feedback(), &"flute_interrupted"), "Duelo corta a flauta com 130 de dano")
	duel.boss = {}
	_ticks(duel, 300)
	duel.boss = {"state": &"attack", "attack": &"flauta", "age": 0.61}
	_ticks(duel, 770)
	_check(duel.stage == &"beam" and _has(duel.drain_feedback(), &"beam_hit"), "Duelo testa o raio rastreador em janela ativa")
	duel.on_kill(&"trovao2")
	_check(duel.result == &"exit" and duel.objectives.beast.stage == &"off", "Duelo encerra após a luta")


func _catalog() -> void:
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/tasks.json"))
	var bosses: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/bosses.json"))
	var missing: Array[String] = []
	var campaign_ids := {}
	var total := 0
	for key in bosses:
		var id := registry.task_id(bosses[key].get("task"))
		if id == &"":
			continue
		var definition: Dictionary = source.bosses.get(key, {})
		_check(registry.task_id(definition.get("id")) == id and not definition.get("source", "").is_empty(),
			"origem de catálogo: %s/%s" % [key, id])
		if definition.get("scope") not in ["root", "ato1", "ato2", "ato3"]:
			continue
		total += 1
		var task := registry.create_for_boss(StringName(key))
		if task == null:
			missing.append(key)
			continue
		_check(task is Task and task.id == id, "resolução de campanha: %s/%s" % [key, id])
		task.step(DT)
		_check(task.elapsed == DT and task.result != &"invalid", "tick de campanha: %s/%s" % [key, id])
		campaign_ids[id] = true
	_check(not campaign_ids.is_empty(), "catálogo de campanha contém implementações reais")
	print("Cobertura da campanha: %d/%d chefes; %d IDs executáveis; %d chefes sem adaptador." %
		[total - missing.size(), total, campaign_ids.size(), missing.size()])
	if "--require-full-campaign" in OS.get_cmdline_user_args():
		_check(missing.is_empty(), "chefes da campanha sem adaptador: %s" % ", ".join(missing))


func _waves() -> void:
	var party := {"hp": 73.0, "max_hp": 110.0, "energy": 31.0, "flask": 0}
	var horde := registry.create_for_boss(&"pecado", {"player": party})
	_check(horde != null and horde.id == &"Horda" and registry.create(&"Horda").id == &"Horda",
		"Horda é resolvida pelo chefe e pelo nome")
	_check(horde.objectives.waves.alive == 3 and horde.objectives.waves.pending == 7
		and horde.squad.members[0].hp == 260.0, "Horda inicia com três de dez onis e vida original")
	_check(horde.strike(-1, 500.0, Vector3.ZERO) == 0.0, "Horda rejeita slot fora da formação")
	_clear_waves(horde, 3600)
	_check(horde.result == &"exit" and horde.next_leg.boss == &"possuido"
		and horde.next_leg.arena == &"mansaoYae" and horde.next_leg.to.arena == &"bibliotecaYae",
		"Horda solicita os trechos da mansão após eliminar os onis")
	_check(horde.transition.player.hp == 73.0 and horde.transition.player.energy == 31.0
		and horde.transition.player.flask == 0, "shift da Horda preserva vida, energia e frasco")

	_check(registry.create_for_boss(&"mamonwild") != null
		and registry.create_for_boss(&"mamonwild").get_script() != registry.create_for_boss(&"square").get_script(),
		"Square de campanha não substitui variante Wild")
	var square := registry.create(&"Square")
	_check(square.objectives.civilians.total == 6 and square.objectives.waves.pending == 5,
		"Square inicia com seis civis e oito guardas")
	var hunter := -1
	for i in 1800:
		square.step(DT)
		for event: Dictionary in square.drain_feedback():
			if event.kind == &"civilian_targeted":
				hunter = event.data.slot
		if hunter >= 0:
			break
	_check(hunter >= 0 and square.strike(hunter, 1.0, Vector3.ZERO) > 0.0
		and _has(square.drain_feedback(), &"civilian_released"), "golpe interrompe a caça ao civil")
	_clear_waves(square, 4200)
	_check(square.result == &"exit" and square.objectives.civilians.safe == 6 and square.next_leg.boss == &"one"
		and square.next_leg.lost == [false, false, false, false, false, false], "Square salva os civis e segue para The One")
	var lost := registry.create_for_boss(&"square")
	_ticks(lost, 21000)
	_check(lost.result == &"defeat" and lost.objectives.civilians.lost == 6 and lost.next_leg.is_empty(),
		"Square perde se todos os civis forem derrubados")
	var defeat := registry.create(&"Horda", {"player": {"hp": 0.0}})
	defeat.step(DT)
	_check(defeat.result == &"defeat" and defeat.next_leg.is_empty(), "Horda não transita com jogador derrotado")


func _castle_waves() -> void:
	var ward := registry.create_for_boss(&"castle")
	_check(ward.id == &"Ward" and ward.squad.live_count() == 3, "Ward põe três guardas na primeira ala")
	ward.strike(0, 500.0, Vector3.ZERO, true)
	ward.step(DT)
	_check(ward.phase == 0, "Ward não chama a escada com dois guardas de pé")
	ward.strike(1, 500.0, Vector3.ZERO, true)
	_ticks(ward, 184)
	_check(ward.phase == 1 and ward.objectives.waves.pending == 2, "Ward chama reforços da escada a partir de um guarda")
	_clear_waves(ward, 3600)
	_check(ward.result == &"exit" and ward.next_leg.boss == &"claw", "Ward segue para a última cela")

	var muster := registry.create(&"Muster", {"leg": {"arena": &"dome"}})
	_check(muster.squad.live_count() == 2 and muster.hud.cinematic
		and muster.strike(0, 500.0, Vector3.ZERO, true) == 0.0, "Muster tem dois guardas e protege a entrada")
	_ticks(muster, 481)
	_check(not muster.hud.cinematic and is_equal_approx(muster.player.position.z, 4.5),
		"Muster entra no salão antes de liberar o combate")
	_clear_waves(muster, 3600)
	_check(muster.result == &"exit" and muster.next_leg.boss == &"bruce", "Muster abre o duelo de Bruce")
	var next := registry.create_for_boss(muster.next_leg.boss, muster.next_leg)
	_check(next.hud.cinematic, "descritor de Muster aciona a entrada de Duelist")


func _duel_phases() -> void:
	var bruce := registry.create_for_boss(&"bruce", {"mode": &"castle", "leg": {"arena": &"dome"}})
	bruce.on_kill(&"bruce")
	_check(bruce.objectives.duel.state == &"intro", "Duelist ignora vitória antes do combate")
	_ticks(bruce, 469)
	bruce.on_phase(1)
	_ticks(bruce, 361)
	_check(bruce.objectives.duel.phase == 1 and _has(bruce.drain_feedback(), &"army_step"), "Duelist muda fase e emite passos")
	bruce.on_kill(&"bruce")
	_ticks(bruce, 781)
	_check(bruce.result == &"exit" and bruce.next_leg.boss == &"alkor", "Duelist abre as portas da cripta")
	var practice := registry.create(&"Duelist")
	practice.on_kill(&"bruce")
	_ticks(practice, 781)
	_check(practice.result == &"exit" and practice.next_leg.is_empty(), "Duelist fora da campanha não muda de arena")

	for actor: StringName in [&"thomas", &"shinkai", &"mikhail"]:
		var target := StringName("sick_" + String(actor))
		var turned := registry.create_for_boss(target, {"team": [actor]})
		_check(turned.id == &"Turned" and _has(turned.drain_feedback(), &"story_opponent"),
			"Turned retira %s da equipe enquanto é adversário" % actor)
		_ticks(turned, 193)
		turned.boss.attack = &"cough"
		turned.step(DT)
		_check(_has(turned.drain_feedback(), &"dialogue"), "Turned reconhece a tosse de %s" % actor)
		turned.on_kill(target)
		_ticks(turned, 1321)
		_check(turned.result == &"exit" and turned.hud.sickness == 0.0
			and turned.next_leg.is_empty(), "Turned encerra a possessão de %s" % actor)
	_check(registry.create(&"Turned") == null, "Turned exige seleção explícita do adversário")

	var contempt := registry.create(&"Contempt")
	_check(contempt.boss.hidden, "Contempt inicia sem Mamon visível")
	_ticks(contempt, 1370)
	_check(not contempt.boss.hidden and contempt.objectives.duel.state == &"fight", "Contempt dá início ao duelo")
	contempt.on_kill(&"mamon")
	_check(contempt.boss.hidden, "Contempt não mata Mamon, que desaparece")
	_ticks(contempt, 1381)
	_check(contempt.result == &"exit" and contempt.next_leg.is_empty(), "Contempt encerra sem novo adversário")


func _clear_waves(task: Task, ticks: int) -> void:
	for i in ticks:
		task.step(DT)
		for member: Dictionary in task.squad.members:
			if member.state in [&"idle", &"enter", &"attack", &"hunt", &"crumple"]:
				task.strike(member.slot, 500.0, Vector3.ZERO, true)
		if task.is_finished():
			return


func _ticks(task: RefCounted, count: int) -> void:
	for i in count:
		task.step(DT)


func _has(events: Array, kind: StringName) -> bool:
	return events.any(func(event: Dictionary) -> bool: return event.kind == kind)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("OK: " + label)
	else:
		failures += 1
		push_error("Falhou: " + label)
