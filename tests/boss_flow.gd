extends SceneTree

const Catalog := preload("res://scripts/combat/bosses/boss_catalog.gd")
const Boss := preload("res://scripts/combat/bosses/boss_controller.gd")

var failures := 0
var hits := 0
var total := 0.0


func _initialize() -> void:
	var catalog := Catalog.new()
	_check(not catalog.load_data("res://missing") and not catalog.error.is_empty(), "catálogo ausente")
	if not catalog.load_data():
		push_error(catalog.error)
		quit(1)
		return
	_check(catalog.boss(&"missing").is_empty() and catalog.phase(&"cronos", -1).is_empty()
		and catalog.attack(&"cronos", &"missing").is_empty(), "IDs e fases desconhecidos")
	var attacks := 0
	for id in catalog.ids():
		var entry := catalog.boss(id)
		attacks += entry.attacks.size()
		for phase in entry.phases.size():
			var resolved := catalog.phase(id, phase)
			_check(resolved.max_hp > 0 and resolved.rate > 0, "fase %s/%s" % [id, phase])
	_check(catalog.ids().size() == 156 and attacks == 778, "156 chefes/inimigos; 778 ataques")
	_check(catalog.tuning().TUNE.tells == false and catalog.attack(&"cronos", &"jab3").hits[0].dmg == 10, "dados originais")

	var boss := Boss.new()
	_check(not boss.setup(catalog, &"missing") and boss.setup(catalog, &"cronos"), "configuração por ID")
	boss.mode = &"training"
	boss.receive_hit = _receive
	var hero := {"id": &"shinkai", "hp": 100.0, "max_hp": 100.0, "state": &"move", "position": Vector3(0, 0, 2)}
	boss.tick(hero)
	_check(not boss.start_attack(&"missing") and boss.start_attack(&"jab3"), "início de golpe")
	for i in 70:
		boss.tick(hero)
	_check(hits == 1 and total == 10.0, "golpe de Cronos atinge por geometria")
	boss.posture = 99.0
	boss.damage(1.0, 20.0)
	_check(boss.state == &"broken" and boss.execution_ready, "quebra de postura")
	boss.reset(0)
	for i in 4:
		boss.react(&"light", Vector3.FORWARD)
	_check(boss.state == &"burst", "explosão após quatro golpes leves consecutivos")

	boss.reset()
	boss.mode = &"duel"
	boss.mind.prey = &"mikhail"
	var ally := {"id": &"mikhail", "hp": 10.0, "max_hp": 100.0, "position": Vector3(1, 0, 2)}
	var drink := hero.merged({"state": &"drink"}, true)
	boss.tick(drink, [ally])
	_check(boss.target.id == hero.id and boss.mind.prey == hero.id, "frasco tem prioridade sobre aliado")
	boss.mind.recent.assign([&"jab3"])
	_check(boss.mind.answer(boss, ["jab3", "kick2"]) and boss.mind.wanted == &"kick2", "resposta evita repetir o último ataque")
	_check(not boss.mind.answer(boss, ["missing"]), "IA ignora golpe inexistente")

	boss.reset(2)
	boss.wait = 10.0
	boss.tick(hero)
	boss.damage(1800.0, 0.0)
	boss.tick(hero)
	_check(boss.attack_id == &"rewind" and boss.hour.turned, "Cronos inicia rewind do histórico")
	var before := boss.hp
	for i in 115:
		boss.tick(hero)
	_check(boss.hp > before, "rewind restaura vida")
	boss.damage(40.0, 0.0, {"heavy": true})
	_check(boss.state == &"recoil" and is_equal_approx(boss.hp, before - 40.0), "pesado cancela vida restaurada")

	boss.reset(2)
	boss.mode = &"duel"
	boss.damage(boss.hp + 1.0, 0.0)
	boss.tick(hero)
	_check(boss.last_stand.pending and boss.cinematic and boss.invulnerable, "último fôlego impede derrota")
	for i in 1240:
		boss.tick(hero)
	_check(boss.last_stand.used and boss.state == &"broken" and not boss.invulnerable, "último fôlego termina com guarda aberta")
	_special_attacks(catalog)
	print("Chefes: %d falha(s)." % failures)
	quit(1 if failures else 0)


func _special_attacks(catalog: Catalog) -> void:
	var boss := Boss.new()
	_check(boss.drain_feedback().is_empty(), "fila de efeitos inicia vazia")
	var hero := {"id": &"shinkai", "hp": 100.0, "position": Vector3(0, 0, 5)}
	boss.setup(catalog, &"camp")
	boss.tick(hero)
	boss.start_attack(&"plant")
	for i in 35:
		boss.tick(hero)
	hero.position = Vector3(7, 0, 5)
	for i in 90:
		boss.tick(hero)
	var zones := boss.drain_feedback().filter(func(event: Dictionary) -> bool: return event.kind == &"cold_zone")
	_check(zones.size() == 1 and zones[0].data.position == Vector3(0, 0, 5), "plant fixa a zona na primeira cue")
	boss.reset()
	boss.tick(hero)
	boss.start_attack(&"plant")
	for i in 35:
		boss.tick(hero)
	boss.cut_attack()
	boss.set_state(&"idle")
	for i in 80:
		boss.tick(hero)
	_check(boss.drain_feedback().all(func(event: Dictionary) -> bool: return event.kind != &"cold_zone"), "plant interrompido não cria gelo")

	boss.setup(catalog, &"sirius")
	boss.mode = &"training"
	boss.receive_hit = func(_actor: StringName, _hit: Dictionary) -> StringName: return &"perfect"
	hero.position = Vector3(0, 0, 5)
	boss.tick(hero)
	boss.start_attack(&"gaze")
	var hp := boss.hp
	for i in 140:
		boss.tick(hero)
	var events := boss.drain_feedback()
	_check(events.any(func(event: Dictionary) -> bool: return event.kind == &"projectile_reflected")
		and events.any(func(event: Dictionary) -> bool: return event.kind == &"boss_override" and event.data.method == &"struckDown")
		and boss.hp == hp - 260.0 and boss.state == &"recoil", "projetil devolvido aciona own.struckDown e interrompe Sirius")


func _receive(_id: StringName, hit: Dictionary) -> StringName:
	hits += 1
	total += hit.dmg
	return &"hit"


func _check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("Falhou: " + label)
