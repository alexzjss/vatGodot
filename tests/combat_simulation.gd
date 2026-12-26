extends SceneTree

const Player := preload("res://scripts/combat/actors/player_state.gd")
const Duel := preload("res://scripts/combat/actors/duel_mechanics.gd")
const Trio := preload("res://scripts/combat/actors/trio_state.gd")
const Ultimate := preload("res://scripts/combat/actors/ultimates.gd")
const Roster := preload("res://scripts/combat/actors/roster.gd")
const DT := 1.0 / 120.0

var roster := Roster.new()
var failures := 0


func _initialize() -> void:
	for id in roster.playable_ids():
		var actor := Player.new(id, roster)
		_check(actor.valid and actor.hp == actor.max_hp, "ficha jogável: %s" % id)
		var boss := _boss()
		_press(actor, &"light", boss)
		_run(actor, 0.4, boss)
		_check(boss.hp < boss.maxHp, "golpe leve: %s" % id)
	var invalid := Player.new(&"unknown", roster)
	invalid.step()
	_check(not invalid.valid and invalid.receive({}) == &"none", "herói desconhecido")
	_player()
	_duel_and_form()
	_ultimates()
	_trio()
	_trio_swap_during_ally_attack()
	_trio_ally_guard_break()
	print("Simulação de combate: %d falha(s)." % failures)
	quit(1 if failures else 0)


func _player() -> void:
	var actor := Player.new(&"shinkai", roster)
	var boss := _boss()
	var actions := []
	actor.event.connect(func(kind, data): if kind == &"action": actions.append(data.clip))
	for i in range(4):
		_press(actor, &"light", boss)
		_run(actor, actor.hero.cancel[i] / actor.hero.rate + 0.07, boss)
	_check(actions.slice(0, 4) == [&"l1", &"l2", &"l3", &"l4"], "sequência das quatro leves")
	_press(actor, &"heavy", boss)
	_check(actor.clip == &"finale", "pesado após a quarta leve")
	actor = Player.new(&"shinkai", roster)
	_press(actor, &"light", boss)
	_run(actor, 0.45, boss)
	_press(actor, &"light", boss)
	_run(actor, actor.hero.cancel[1] / actor.hero.rate + 0.22, boss)
	_press(actor, &"light", boss)
	_check(actor.clip == &"delay", "terceira leve atrasada")
	actor = Player.new(&"thomas", roster)
	var charge := []
	actor.event.connect(func(kind, data): if kind == &"heavy_charge": charge.append(data.level))
	_press(actor, &"heavy", boss)
	_run(actor, 1.35, boss, {"heavy": true})
	var hp: float = boss.hp
	_run(actor, 0.8, boss)
	_check(not charge.is_empty() and boss.hp < hp, "ataque pesado carregado causa dano ao soltar")
	actor = Player.new(&"shinkai", roster)
	var stamina := actor.stamina
	_check(actor.start_dodge(Vector3.RIGHT) and actor.iframe(), "esquiva começa com i-frames")
	_check(actor.receive({"kind": &"r", "dmg": 10.0}) == &"dodge", "esquiva de ataque inaparavel")
	_run(actor, 0.6, boss)
	_check(actor.position.x > 2.0 and actor.stamina < stamina and not actor.iframe(), "deslocamento e custo de esquiva")
	_run(actor, 3.0, boss)
	_check(is_equal_approx(actor.stamina, stamina), "regeneração da estamina")
	var start := actor.position
	for i in range(120):
		actor.step(DT, Vector3.FORWARD)
	_check(actor.position.distance_to(start) > 5.0, "corrida se desloca em metros")
	actor.start_parry()
	var window := actor.perfect_window()
	var expected: float = roster.tuning.TUNE.parry.perfect * actor.attrs.window * roster.tuning.DIFF.win
	_check(is_equal_approx(window, expected), "janela de aparo escalada")
	actor.start_parry()
	_check(is_equal_approx(actor.perfect_window(), window * roster.tuning.TUNE.parry.spamScale), "penalidade de spam")
	actor.step(DT, Vector3.ZERO, {}, boss)
	boss.posture = 90.0
	_check(actor.receive({"kind": &"p", "fin": true, "dmg": 20.0}) == &"perfect" and actor.riposte > 0.0 and boss.st == &"broken", "aparo perfeito abre riposta e quebra postura")
	actor = Player.new(&"thomas", roster, {}, 1)
	var vials := []
	actor.flask_started.connect(func(id): vials.append(id))
	actor.hp *= 0.4
	var original := actor.hp
	_check(actor.start_drink() and vials == [&"thomas"], "dose emite sinal ao começar")
	actor.receive({"kind": &"r", "dmg": 8.0})
	_run(actor, 1.5, boss)
	_check(actor.hp < original and actor.flasks == 1, "atingido perde dose sem cura")
	original = actor.hp
	_check(actor.start_drink(), "segunda dose da melhoria")
	_run(actor, 1.5, boss)
	_check(is_equal_approx(actor.hp, original + actor.max_hp * 0.35), "frasco recupera 35%")
	actor.next_opponent()
	_check(actor.flasks == 0 and not actor.start_drink(), "frasco vazio não recarrega")
	actor.aura = 100.0
	_check(actor.cast_skill(&"esquivaD") and not actor.cast_skill(&"indra"), "habilidade própria e rejeição de habilidade alheia")
	actor.fall_ill(99)
	actor.hp = 5.1
	_run(actor, 8.2, boss)
	_check(actor.sick == 4 and is_equal_approx(actor.hp, 5.0), "Doença com limite, recuperação e piso")


func _duel_and_form() -> void:
	var duel := Duel.new(roster)
	_check(not duel.start_lock({}), "trava rejeita ataque ausente")
	for i in range(721):
		duel.step(DT)
	_check(duel.start_lock({"id": "cronos", "st": &"attack", "at": 0.3, "hits": [{"t": 0.4, "kind": &"p"}]}), "trava de lâminas")
	for i in range(900):
		duel.step(DT)
	_check(duel.mode == &"", "trava termina sem comandos")
	_check(duel.start_clash(&"cronos"), "choque de poderes")
	for i in range(12):
		duel.step(DT, [&"light", &"heavy", &"skill"])
	_check(duel.mode == &"", "comandos resolvem choque")
	_check(duel.start_rise(&"cronos") and not duel.start_rise(&"cronos"), "Levante-se é único")
	var actor := Player.new(&"shinkai", roster)
	var boss := _boss()
	_check(not actor.start_grapple({}) and actor.start_grapple({"time": 2.0, "dmg": 12.0}), "agarrão inicia apenas com duração válida")
	for i in range(30):
		for key in Duel.BUTTONS:
			actor.queue_action(key)
		actor.step(DT, Vector3.ZERO, {}, boss)
		if actor.state != &"choked":
			break
	_check(actor.state != &"choked" and actor.hp == actor.max_hp, "agarrão vencido sem dano")
	for id in [&"shinkai", &"mikhail"]:
		actor = Player.new(id, roster)
		_check(not actor.start_forma(), "forma exige aura ou pouca vida")
		actor.aura = 100.0
		_check(actor.start_forma() and actor.aura == 0.0 and actor.iframe(), "forma consome aura e protege")
		_check(not actor.forma.forma_look().is_empty() and not actor.forma.forma_cam(Vector3.ZERO, 0.0, Vector3.UP, Vector3.RIGHT).is_empty(), "dados de câmera e aparência")
		_run(actor, 5.7, boss)
		_check(not actor.forma.active().is_empty() and actor.forma.damage_multiplier() == 1.2, "forma ativa após o close")
		_run(actor, 18.0, boss)
		_check(actor.forma.active().is_empty(), "forma tem duração finita")


func _ultimates() -> void:
	var scenes := {&"solcruz": &"kaizerluz", &"thousand": &"shinkai", &"doentio": &"thomas", &"wakaze": &"mikhail", &"trio": &"shinkai"}
	for scene in scenes:
		var runner := Ultimate.new(roster)
		var hits := []
		var effects := []
		runner.event.connect(func(kind, data):
			if kind == &"ultimate_hit":
				hits.append(data)
			if kind == &"ultimate_effect":
				effects.append(data))
		_check(not runner.start(scenes[scene], scene, 99.0, true, 2.0), "supremo rejeita aura insuficiente: %s" % scene)
		_check(runner.start(scenes[scene], scene, 100.0, true, 2.0, {"team_ready": true}) and runner.darkened, "supremo escurece arena: %s" % scene)
		for i in range(32):
			runner.step(DT)
		runner.step(DT, [&"dodge"])
		_check(is_equal_approx(runner.time, -0.001), "pulo do close: %s" % scene)
		for i in range(1100):
			runner.step(DT)
		_check(not hits.is_empty() and hits.back().final and not effects.is_empty() and not runner.active and not runner.darkened, "golpes, efeitos e fim: %s" % scene)


func _trio() -> void:
	var trio := Trio.new(&"shinkai", roster)
	var actor := trio.active()
	var thomas: Player = trio.heroes[&"thomas"]
	var boss := _boss()
	boss.st = &"idle"
	actor.hp = actor.max_hp * 0.4
	thomas.hp = thomas.max_hp * 0.8
	_check(trio.drink() and trio.choose(boss) == actor.id and not trio.swap(thomas.id), "o frasco atrai o chefe e bloqueia troca")
	for i in range(180):
		trio.step(DT, Vector3.ZERO, {}, boss)
	_check(is_equal_approx(actor.hp / actor.max_hp, 0.75) and is_equal_approx(thomas.hp / thomas.max_hp, 0.8), "cura só quem bebe")
	_check(trio.swap(thomas.id) and trio.active() == thomas and not trio.drink(), "troca mantém estado e dose compartilhada")
	var ally := actor
	var hp := ally.hp
	_check(trio.receive(ally.id, {"dmg": 8.0}) == &"hit" and is_equal_approx(ally.hp, hp - 10.0), "aliado recebe dano cheio com DIFF")
	ally.inv = 0.0
	trio.receive(ally.id, {"dmg": 999.0})
	_check(not trio.swap(ally.id, true) and ally.hp == 0.0, "aliado caído não levanta na luta")
	trio.next_opponent()
	_check(ally.hp == roundf(ally.max_hp * 0.3) and trio.flasks == 0, "caído retorna a 30% só entre adversários")
	var hits := []
	trio.event.connect(func(kind, data): if kind == &"ally_hit": hits.append(data))
	for i in range(960):
		trio.step(DT, Vector3.ZERO, {}, boss)
	_check(not hits.is_empty() and hits.all(func(hit): return hit.damage < 20.0 and hit.posture < 4.0), "aliados usam escala de dano e postura soulslike")
	var guest := Trio.new(&"kaizerluz", roster)
	_check(guest.heroes.size() == 1 and not guest.swap(&"shinkai"), "Kaizerluz não integra o trio")


func _trio_swap_during_ally_attack() -> void:
	var trio := Trio.new(&"shinkai", roster)
	var boss := _boss()
	for i in range(600):
		trio.step(DT, Vector3.ZERO, {}, boss)
		if trio.striker != &"" and trio.heroes[trio.striker].state == &"attack":
			break
	var attacker: Player = trio.heroes.get(trio.striker)
	if attacker == null or attacker.state != &"attack":
		_check(false, "aliado entra em ataque antes da troca")
		return
	var waiting := &"mikhail" if attacker.id == &"thomas" else &"thomas"
	_check(trio.heroes[waiting].state == &"move" and trio.swap(waiting), "troca para o aliado que espera durante o ataque")
	_check(trio.striker == &"" and attacker.state == &"move" and attacker.clip == &"", "troca libera o aliado que atacava")
	var hits := []
	trio.event.connect(func(kind, data): if kind == &"ally_hit": hits.append(data.id))
	for i in range(1440):
		trio.step(DT, Vector3.ZERO, {}, boss)
	_check(attacker.id in hits, "aliado volta a acertar golpes depois da troca")


func _trio_ally_guard_break() -> void:
	var trio := Trio.new(&"shinkai", roster, [&"thomas"])
	var boss := _boss()
	var hits := []
	var breaks := []
	trio.event.connect(func(kind, data):
		if kind == &"ally_hit":
			hits.append(data)
		elif kind == &"guard_broken":
			breaks.append(data.id))
	for i in range(1440):
		trio.step(DT, Vector3.ZERO, {}, boss)
		if not hits.is_empty():
			break
	_check(hits.size() == 1 and boss.get("posture", 0.0) > 0.0 and boss.st == &"idle" and breaks.is_empty(), "golpe de aliado abaixo de 100 não quebra a guarda")
	boss.posture = 99.999
	for i in range(1440):
		trio.step(DT, Vector3.ZERO, {}, boss)
		if hits.size() >= 3:
			break
	_check(hits.size() >= 3 and boss.posture == 100.0 and boss.st == &"broken" and breaks == [boss.id], "golpes de aliado quebram a guarda uma vez ao atingir 100")
	var delegated := _boss()
	var calls := []
	delegated.posture = 99.999
	delegated.damage = func(_damage, _posture, hit): calls.append(hit.ally)
	for i in range(1440):
		trio.step(DT, Vector3.ZERO, {}, delegated)
		if not calls.is_empty():
			break
	_check(calls == [&"thomas"] and delegated.st == &"idle" and delegated.posture == 99.999 and breaks == [boss.id], "callback do chefe mantém controle sobre a quebra de guarda")


func _boss() -> Dictionary:
	return {"id": &"cronos", "pos": Vector3(0.0, 0.0, 2.0), "hp": 5000.0, "maxHp": 5000.0, "hittable": true, "st": &"idle"}


func _press(actor: Player, action: StringName, boss: Dictionary) -> void:
	actor.queue_action(action)
	actor.step(DT, Vector3.ZERO, {}, boss)


func _run(actor: Player, seconds: float, boss: Dictionary, held: Dictionary = {}) -> void:
	for i in range(ceili(seconds / DT)):
		actor.step(DT, Vector3.ZERO, held, boss)


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("Falhou: " + label)
