extends SceneTree

const Tuning := preload("res://scripts/combat/actors/tuning.gd")
const Roster := preload("res://scripts/combat/actors/roster.gd")

var failures := 0


func _initialize() -> void:
	_check_roster(Roster.new())
	_check_traits(Tuning.new())
	_check_injection()
	print("Elenco de combate: %d falha(s)." % failures)
	quit(1 if failures else 0)


func _check_roster(roster: Roster) -> void:
	var ids := [&"shinkai", &"thomas", &"mikhail", &"kaizerluz"]
	_check(roster.playable_ids() == ids, "os quatro jogáveis na ordem original")
	_check(roster.team_ids() == ids.slice(0, 3), "o trio não inclui o convidado")
	for id in ids:
		var hero := roster.get_hero(id)
		if hero.is_empty():
			_check(false, "ficha ausente: %s" % id)
			continue
		_check(hero.has_all(["attr", "points", "palette", "focus", "light", "tune", "guest"]), "ficha mesclada: %s" % id)
		for moves in roster.tuning.MOVES:
			_check(not roster.arts_of(id, moves).is_empty(), "artes: %s / %s" % [id, moves])
		_check(roster.arts_of(id) == roster.arts_of(id, hero.moves), "movimentos padrão: %s" % id)
	_check(roster.is_guest(&"kaizerluz") and not roster.is_guest(&"shinkai"), "convidado")
	_check(roster.portrait_path(&"shinkai", &"dourada").ends_with("/shinkai/icon-form.webp"), "retrato dourado")
	_check(roster.portrait_path(&"mikhail", &"prateada").ends_with("/mikhail/icon-form.webp"), "retrato prateado")
	_check(roster.portrait_path(&"thomas", &"dourada").ends_with("/thomas/icon.webp"), "retrato sem forma alternativa")
	_check(roster.portrait_path(&"kaizerluz") == roster.face_path(&"kaizerluz"), "retrato do convidado")
	_check(roster.art_path(&"thomas").ends_with("/thomas/splash.webp") and roster.focus_of(&"thomas") == [0.49, 0.29], "arte e foco")
	_check(roster.skills_of(&"mikhail").has_all(["alice", "hound", "genjutsu"]), "skills de forma, legado e assinatura")
	_check(roster.forms_of(&"thomas").is_empty() and roster.forms_of(&"shinkai").has("dourada"), "formas por personagem")
	_check(roster.signature_of(&"shinkai").has("raijin") and not roster.signature_of(&"shinkai").has("socoaura"), "assinaturas por personagem")
	_check(roster.get_hero(&"unknown").is_empty() and roster.skills_of(&"unknown").is_empty() and roster.focus_of(&"unknown") == [0.5, 0.3], "fallback de ID")
	_check(roster.arts_of(&"shinkai", &"unknown").is_empty(), "movimentos desconhecidos")
	var trio: Dictionary = roster.SCENES.get("trio", {})
	_check(trio.get("dur") == 8.8 and trio.get("tap") == [6.86, 7.18] and trio.get("actors") == ["thomas", "mikhail"], "metadados da cena de trio")
	var events: Array = trio.get("ev", [])
	_check(not events.is_empty() and events[0].size() == 1 and events[0][0] == 0.0, "tempos de eventos continuam sem callbacks")


func _check_traits(tuning: Tuning) -> void:
	_check(tuning.FAR == 28.0 and tuning.DIFF.get("dmg") == 1.25 and tuning.ATTRS.get("control") == "Controle", "constantes da origem")
	var bars := tuning.weapon_stats(&"shinkai", {"moves": "katana"})
	_check(bars == {"damage": 29, "speed": 71, "reach": 43, "guard": 38, "charged": 26}, "barras da katana")
	var actor := {"H": {"trait": "katana"}, "time": 5.0, "openedAt": 2.0}
	_check(tuning.trait_blow(actor, {}, {}).dmg == 1.4 and actor.openedAt == -99, "Iaijutsu consome a abertura")
	_check(tuning.trait_blow(actor, {}, {}).dmg == 1.0, "abertura consumida não se repete")
	actor.H["trait"] = "drill"
	actor.g = {"combo": {"n": 20}}
	_check(is_equal_approx(tuning.trait_blow(actor, {}, {}).post, 1.48), "limite de Trituração")
	actor.H["trait"] = "osso"
	actor.hp = 99.5
	actor.maxHp = 100.0
	tuning.trait_landed(actor, {}, {})
	_check(actor.hp == 100.0, "Tutano cura sem exceder a vida máxima")

	var hazards: Array[Dictionary] = []
	var ticks: Array = []
	var boss := {"hittable": true, "damage": func(dmg, post, flags): ticks.append([dmg, post, flags])}
	actor.H["trait"] = "cacadora"
	actor.g = {"boss": boss, "addHaz": func(hazard: Dictionary): hazards.append(hazard)}
	tuning.trait_landed(actor, boss, {"heavy": false})
	_check(hazards.is_empty(), "Ferrugem não ativa em golpe leve")
	tuning.trait_landed(actor, boss, {"heavy": true})
	tuning.trait_landed(actor, boss, {"heavy": true})
	_check(hazards.size() == 1 and boss.get("bleeding") == true, "Ferrugem não acumula")
	if not hazards.is_empty():
		var hazard := hazards.pop_back() as Dictionary
		_check(hazard.step.call(0.25) and ticks.is_empty(), "Ferrugem aguarda o primeiro intervalo")
		for i in range(6):
			_check(hazard.step.call(0.25 if i == 0 else 0.5) == (i < 5), "passo de Ferrugem: %d" % i)
		_check(ticks.size() == 6 and ticks[0] == [5.0, 0, {"quiet": 1}] and not boss.bleeding, "Ferrugem causa seis danos e encerra")
		tuning.trait_landed(actor, boss, {"heavy": true})
		var renewed := hazards.pop_back() as Dictionary
		renewed.end.call()
		_check(not boss.bleeding, "remoção do perigo encerra a Ferrugem")


func _check_injection() -> void:
	var empty := Tuning.new({}, {})
	_check(empty.TUNE.is_empty() and empty.weapon_stats(&"shinkai", {}).is_empty(), "tabelas vazias sem depender de assets")
	_check(Tuning.attr_of({"control": null}) == Tuning.attr_of() and Tuning.attr_of().power == 1.0, "atributos ausentes são neutros")
	_check(empty.trait_blow({"H": {"trait": "unknown"}}, {}, {}) == {"dmg": 1.0, "post": 1.0}, "traço desconhecido é neutro")
	var data := {"moves": {"katana": {"rate": 1.0, "range": 3.0, "light": [12], "cancel": [0.3], "heavy": [35]}}}
	var roster := Roster.new({
		"heroes": ["shinkai"], "fighters": {"shinkai": {"moves": "katana", "tune": {"range": 3.5}, "points": {"strength": 5}}},
		"stats": {"reach": ["Alcance", 2.0, 4.0], "damage": ["Dano", 12, 20]},
	}, data)
	var hero := roster.get_hero(&"shinkai")
	_check(hero.get("range") == 3.5 and is_equal_approx(hero.get("attr", {}).get("power", 0), 1.16), "ajuste do herói sobre o estilo")
	_check(roster.tuning.weapon_stats(&"shinkai", {"moves": "katana"}).get("reach") == 75, "barras usam ajuste do herói")
	var bars := roster.tuning.weapon_stats(&"shinkai", {"moves": "katana", "tune": {"range": 4.5}}, 2)
	_check(bars == {"reach": 100, "damage": 24}, "arma sobrepõe herói e forja afeta dano")


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error("Falhou: " + message)
