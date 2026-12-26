extends SceneTree

const Score := preload("res://scripts/audio/score.gd")
const ROOT := "res://assets/generated/"
const COMMIT := "0d488df27261ab7819b9e170372f1e2eaa8a766b"
const DATA_FILES := ["actors", "arenas", "chapters", "cronos", "duel", "moods", "roster", "scenes", "source", "story", "textures", "tuning"]
const REFERENCE := {
	"actors": "825e5361ed40e55ca167d96d82968f130acd14493a6869038667e02ea253f94c",
	"arenas": "b67606ac5815d1887accf9eede3b149b7c5fe1f2f747b508ab0ded37c009d32a",
	"chapters": "094c1a4183a5337c3fea622d20666a2d88b19d242afc4b390c219ccd6a4240c6",
	"cronos": "030e9ba20b4fb803619299299c345837ce1beecf71cfda43046381d9548e2227",
	"duel": "c73ba3bb5f79ca214449f275496bdc760bd6ade74818cd779bd53ecbf15d8916",
	"moods": "aa6e29ec7a5829c70c53d7da1174c4f313fb312c33cb0cdc0116a098070993aa",
	"roster": "ae6c7ddb18b24873e7e6dd30108fb9768552e30c2a37e689dbd0ed5c5990944e",
	"scenes": "10476c19195a53504795d64b77f3bf6b873f94375c158b6077b9376484b1f7ea",
	"source": "f9de05ff8722fc01ae893bea5c3757d929c5c49a5240237d6e476da7f74e5cc7",
	"story": "bd0af22a59c93c25333d5447167ab0acae3b9154f71919902dd03fa45b8c1cef",
	"textures": "d72d752f40bac9d1abcba5a3e4b62e8d734012fd8ae7e9b81ca529e9f25fcb92",
	"tuning": "869897e658ef88dd9cb8906bf7abe1a3937dc143f64346d84a29e89db1e885d3",
}
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var data := {}
	for name: String in DATA_FILES:
		data[name] = _read_json(name)
	_manifest(data.source)
	var arenas := _arena_catalog(data.arenas)
	_chapters(data.chapters, data.scenes, arenas)
	_rules(data.tuning)
	_duel(data.duel, data.cronos, arenas, data.arenas)
	print("Paridade: %d falha(s)." % _failures)
	quit.call_deferred(1 if _failures else 0)


func _read_json(name: String) -> Dictionary:
	var path := ROOT + "data/" + name + ".json"
	if not FileAccess.file_exists(path):
		_check(false, "JSON ausente: %s; reconverta os assets" % path)
		return {}
	var source := FileAccess.get_file_as_string(path)
	var parser := JSON.new()
	if parser.parse(source) != OK or not parser.data is Dictionary or parser.data.is_empty():
		_check(false, "JSON inválido ou vazio: %s (linha %s: %s)" % [path, parser.get_error_line(), parser.get_error_message()])
		return {}
	_check(source.sha256_text() == REFERENCE[name], "%s diverge do snapshot de referência (%s)" % [name, COMMIT.left(7)])
	return parser.data


func _manifest(source: Dictionary) -> void:
	_check(source.get("schema") == 1, "schema do manifesto")
	_check(source.get("commit") == COMMIT, "commit de referência no manifesto")
	var inventory := _array(source.get("assets"))
	var counts := _dict(source.get("counts"))
	var seen := {}
	var glb := 0
	_check(not inventory.is_empty(), "inventário de origem ausente ou vazio")
	for item: Variant in inventory:
		if not _nonempty_text(item):
			_check(false, "entrada inválida no inventário: %s" % item)
			continue
		var path: String = item
		_check(not path.is_absolute_path() and ".." not in path.split("/") and not seen.has(path), "caminho inválido ou duplicado: %s" % path)
		seen[path] = true
		_check(FileAccess.file_exists(ROOT + path), "asset ausente do inventário: %s" % path)
		if path.ends_with(".glb"):
			glb += 1
	_check(counts.get("glb") == glb and counts.get("copied") == inventory.size() - glb, "contagens GLB/cópias do manifesto")
	_check(counts.get("data") == DATA_FILES.size(), "contagem de JSONs do manifesto")
	var font_count := _count_fonts(ROOT + "fonts")
	_check(font_count > 0 and counts.get("fonts") == font_count, "contagem de fontes do manifesto")
	print("Referência: vatBattles %s; %d arquivos no manifesto." % [source.get("commit", "?"), inventory.size()])


func _count_fonts(path: String) -> int:
	var count := 0
	for file in DirAccess.get_files_at(path):
		if file.ends_with(".woff2"):
			count += 1
	for folder in DirAccess.get_directories_at(path):
		count += _count_fonts(path.path_join(folder))
	return count


func _arena_catalog(catalog: Dictionary) -> Dictionary:
	var entries := _array(catalog.get("arenas"))
	var moods := _dict(catalog.get("moods"))
	var arenas := {}
	_check(entries.size() == 129, "129 arenas no catálogo")
	_check(moods.has("padrao") and moods.has("sombrio"), "climas da referência")
	for mood_id: Variant in moods:
		var mood := _dict(moods[mood_id])
		for key in ["sat", "expo", "bloom", "gloss", "rim", "line", "glow"]:
			_check(_number(mood.get(key)), "%s: clima sem %s numérico" % [mood_id, key])
		var tint := _array(mood.get("tint"))
		_check(tint.size() == 3 and tint.all(_number), "%s: tint RGB" % mood_id)
		if mood.has("dust"):
			_check(_nonempty_text(mood.dust) and Color.html_is_valid(mood.dust), "%s: cor da poeira" % mood_id)
	for item: Variant in entries:
		var entry := _dict(item)
		var id: Variant = entry.get("id")
		if not _nonempty_text(id):
			_check(false, "arena sem ID")
			continue
		_check(not arenas.has(id), "arena duplicada: %s" % id)
		arenas[id] = entry
		_check(_nonempty_text(entry.get("name")), "%s: nome da arena" % id)
		_check(entry.get("passage") is bool, "%s: indicador de passagem" % id)
		_check(moods.has(entry.get("mood")), "%s: referência de clima" % id)
	return arenas


func _chapters(catalog: Dictionary, scenes: Dictionary, arenas: Dictionary) -> void:
	var acts := _array(catalog.get("acts"))
	var chapters := _array(catalog.get("chapters"))
	var encounters := _dict(catalog.get("encounters"))
	var act_ids := {}
	var used_acts := {}
	var seen := {}
	var totals := {"fight": 0, "wild": 0, "announced": 0}
	_check(acts.size() == 10 and chapters.size() == 71, "71 capítulos em 10 atos")
	for item: Variant in acts:
		var act := _dict(item)
		var id: Variant = act.get("id")
		if not _number(id) or id != int(id) or not int(id) in range(10):
			_check(false, "ID de ato inválido: %s" % id)
			continue
		_check(not act_ids.has(int(id)) and _nonempty_text(act.get("nome")), "ato duplicado ou sem nome: %s" % id)
		act_ids[int(id)] = true
	for item: Variant in chapters:
		var chapter := _dict(item)
		var id: Variant = chapter.get("id")
		if not _nonempty_text(id):
			_check(false, "capítulo sem ID")
			continue
		_check(not seen.has(id), "capítulo duplicado: %s" % id)
		seen[id] = true
		var act: Variant = chapter.get("ato")
		if _number(act) and act == int(act) and act_ids.has(int(act)):
			used_acts[int(act)] = true
		else:
			_check(false, "%s: ato inválido" % id)
		for key in ["cod", "nome", "texto"]:
			_check(_nonempty_text(chapter.get(key)), "%s: campo obrigatório %s" % [id, key])
		var encounter := _dict(encounters.get(id))
		var kind := "wild" if chapter.has("abre") else ("fight" if chapter.has("foe") else "announced")
		_check(encounter.get("kind") == kind, "%s: tipo de entrada" % id)
		totals[kind] += 1
		if kind == "fight":
			var boss: Variant = encounter.get("boss")
			var from := _dict(chapter.get("from"))
			if not _nonempty_text(boss):
				_check(false, "%s: chefe ausente" % id)
				continue
			if not from.has("hunt"):
				_check(boss == from.get("boss", chapter.get("foe")), "%s: ID do chefe" % id)
			_check(arenas.has(encounter.get("arena")), "%s: arena de entrada" % id)
			var has_theme := Score.THEMES.has(boss) or Score.ALIASES.has(boss)
			_check(encounter.has("theme") and encounter.get("theme") == (boss if has_theme else null), "%s: tema do chefe ou fallback padrão" % id)
		elif kind == "wild":
			_check(chapter.get("abre") == "wild" and encounter.get("arena") == "wild" and arenas.has("wild"), "%s: referência de mundo aberto" % id)
			_check(encounter.get("theme") == "wild" and Score.THEMES.has("wild"), "%s: tema de mundo aberto" % id)
		else:
			_check(not encounter.has("arena") and not encounter.has("theme"), "%s: anúncio sem encontro inventado" % id)
	_check(used_acts.size() == 10 and encounters.size() == seen.size(), "atos sem capítulo ou entradas extras")
	for id: Variant in scenes:
		_check(seen.has(id), "%s: cena sem capítulo" % id)
		var sections := _dict(scenes[id])
		_check(not sections.is_empty(), "%s: catálogo de cenas inválido" % id)
		for section: Variant in sections:
			_check(sections[section] is Array, "%s: seção de cena inválida" % id)
			for item: Variant in _array(sections[section]):
				var line := _dict(item)
				_check(_nonempty_text(line.get("texto")), "%s: linha de cena sem texto" % id)
				if line.has("onde"):
					_check(arenas.has(line.onde), "%s: cena aponta para arena %s" % [id, line.onde])
	print("Cobertura por catálogo: %d capítulos em %d atos (%d combates, %d mundo aberto, %d apenas anunciados na origem)." % [
		chapters.size(), acts.size(), totals.fight, totals.wild, totals.announced])


func _rules(data: Dictionary) -> void:
	var tune := _dict(data.get("tune"))
	var diff := _dict(data.get("diff"))
	var hard := _dict(tune.get("hard"))
	var parry := _dict(tune.get("parry"))
	_check(tune.get("tells") is bool and tune.get("tells") == false, "avisos de ataque desativados")
	_check(diff == {"dmg": 1.25, "win": 0.86, "slip": 0.94, "wit": 1.15}, "DIFF único da origem")
	_check(parry.get("perfect") == 0.128 and diff.get("win") == 0.86, "janela de aparo perfeito: 0,11008 s após DIFF")
	_check(hard.get("gap") == 0.65 and hard.get("rate") == 1.1 and hard.get("team") == 0.3, "ritmo soulslike e retorno entre adversários")
	_check(_dict(hard.get("flask")) == {"n": 1.0, "heal": 0.35, "time": 1.4, "at": 1.05, "pace": 2.0}, "frasco soulslike")
	_check(_dict(hard.get("ally")) == {"dmg": 0.2, "bond": 0.28, "post": 0.2, "hurt": 1.0, "hurtBond": 0.67, "far": 6.5, "rest": [0.8, 1.8]}, "aliados soulslike")
	_check(_dict(tune.get("rise")).get("hp") == 0.3 and _dict(tune.get("lock")).get("time") == 6, "regras de levantar e trava de lâminas")
	for key in ["moves", "rules", "shinkai"]:
		_check(not _dict(data.get(key)).is_empty(), "tuning sem %s" % key)


func _duel(setup: Dictionary, cronos: Dictionary, arenas: Dictionary, catalog: Dictionary) -> void:
	var fighters := _dict(setup.get("fighters"))
	_check(setup.get("radius") == 15, "raio do Pátio em ruínas")
	var courtyard := _dict(arenas.get("courtyard"))
	_check(courtyard.get("mood") == "sombrio" and setup.get("mood") == _dict(catalog.get("moods")).get("sombrio", {}), "Pátio em ruínas usa o clima sombrio")
	for known: String in ["courtyard", "shinkai", "cronos"]:
		_check(ResourceLoader.exists(ROOT + "duel/" + known + ".glb", "PackedScene"), "recurso jogável ausente: %s" % known)
	for fighter: String in ["shinkai", "cronos"]:
		var entry := _dict(fighters.get(fighter))
		_check(_number(entry.get("scale")) and entry.scale > 0, "%s: escala do duelo" % fighter)
		var durations := _dict(entry.get("durations"))
		var expected := ["idle", "run", "intro", "heavy", "dodgeB"] if fighter == "shinkai" else ["idle", "run", "intro", "jab3", "flurry"]
		for clip: String in expected:
			_check(_number(durations.get(clip)) and durations[clip] > 0, "%s: clipe %s" % [fighter, clip])
	for id in cronos:
		var attack := _dict(cronos[id])
		_check(attack.get("hits") is Array and _array(attack.get("range")).size() == 2 and _array(attack.get("w")).size() == 3, "ataque Cronos inválido: %s" % id)
	var session := root.get_node("Session")
	session.start_duel()
	_check(session.route == &"combat" and session.encounter == {
		"mode": &"duel", "party": [&"shinkai"], "boss": &"cronos", "arena": &"courtyard",
	}, "descritor do duelo jogável")
	session.show_menu()
	print("Cenário exercitado ponta a ponta por duel_flow: duel / [shinkai] / cronos / courtyard.")
	print("Cobertura de dados: %d arenas cadastradas; a cobertura de runtime é verificada nas suítes de arte, campanha e mundo." % arenas.size())


func _number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value))


func _nonempty_text(value: Variant) -> bool:
	return value is String and not value.strip_edges().is_empty()


func _dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}


func _array(value: Variant) -> Array:
	return value if value is Array else []


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures += 1
		push_error("Paridade: " + label)
