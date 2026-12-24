extends SceneTree
# progresso, equipamento, árvore, atributos, todas as habilidades, supremos e ferramentas, combos e telas.
# godot --headless --path . --fixed-fps 60 --script tools/test_progress.gd

const PATH := "user://progresso_teste.json"
var failed := 0
var game: Game

func _initialize() -> void:
	_run()

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _check(what: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		failed += 1

func _wipe() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	Progress.path = PATH
	Progress.forget()

func _save_rules() -> void:
	_wipe()
	_check("começa no nível 1 com o equipamento do jogo web", Progress.level() == 1 and Progress.equipped("shinkai", "weapon") == "katana" and Progress.equipped("thomas", "skills", 0) == "chute")
	_check("item bloqueado não se equipa", not Progress.equip("shinkai", "weapon", 0, "noite") and Progress.equipped("shinkai", "weapon") == "katana")
	_check("item de outro herói não se equipa", not Progress.equip("shinkai", "skills", 0, "hound"))
	_check("começa com dois espaços e 1 ponto", Progress.slots("mikhail") == 2 and Progress.data().pts == 1)
	_check("nó com pré-requisito fica fechado", not Progress.learn("mikhail", "bounce"))
	var news: Array = []
	for i in 14:
		var r := Progress.reward("cronos", 6000.0, true, 30)
		news.append_array(r.new)
	_check("vitórias sobem de nível (%d) e liberam itens (%d)" % [Progress.level(), news.size()], Progress.level() >= 6 and news.size() > 8)
	var souls: int = Progress.data().souls
	_check("atributo se compra com almas", Progress.raise("shinkai", "vigor") and Progress.data().souls < souls)
	_check("árvore abre o terceiro espaço", Progress.learn("mikhail", "art3") and Progress.slots("mikhail") == 3)
	_check("troca de espaços ao equipar o que já está em outro", Progress.equip("mikhail", "skills", 0, "dandelion") and Progress.equipped("mikhail", "skills", 1) == "hound")
	Progress.equip("thomas", "weapon", 0, "saqueadora")
	Progress.forget()
	_check("o progresso volta do arquivo", Progress.equipped("thomas", "weapon") == "saqueadora" and Progress.knows("mikhail", "art3") and Progress.attr("shinkai", "vigor") == 1 and Progress.level() >= 6)
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string("{\"xp\": \"lixo\", \"heroes\": {\"shinkai\": {\"weapon\": \"nada\"}}}")
	f.close()
	Progress.forget()
	_check("arquivo estragado não quebra", Progress.level() == 1 and Progress.equipped("shinkai", "weapon") == "katana")

## everything unlocked and every node known
func _rich() -> void:
	_wipe()
	var D := Progress.data()
	D.xp = 100000
	D.pts = 99
	for id: String in Catalog.HEROES:
		for n: String in Catalog.nodes(id):
			Progress.hero(id).tree.append(n)

func _new_game(hero: int) -> void:
	if game:
		game.queue_free()
		await _wait(2)
	Game.setup = {"queue": ["cronos"], "index": 0, "arena": "courtyard", "hero": hero, "mode": "duel", "menu": false}
	game = Game.new()
	root.add_child(game)
	await _wait(220)

## the foe stands still and whole, two metres ahead of the hero in play; the others wait far away
func _set_up() -> Hero:
	var me := game.heroes[game.active]
	var B := game.boss
	game.field.clear()
	game.hazards.clear()
	B.hp = B.max_hp
	B.posture = 0.0
	B.phase = 0
	B.wait = 999.0
	B.juggle_cd = 0.0
	B.air_v = 0.0
	B.position = Vector3(0, 0, -1.0)
	B.rest()
	B.wait = 999.0
	for i in 3:
		var h := game.heroes[i]
		h.hp = h.max_hp
		h.energy = 100.0
		h.kit.cools.clear()
		h.kit.spent.clear()
		h.kit.buffs.clear()
		h.kit.stored = 0
		h.kit.cur = {}
		h.driven = false
		h.think = 999.0
		h.wish = Vector3.ZERO
		h.buffer = ""
		h.position = Vector3(0, 0, 1.2) if h == me else Vector3(i * 4.0 - 4.0, 0, 8.0)
		h.yaw = PI
		h.set_state("idle")
	me.driven = true
	return me

func _play(frames: int) -> void:
	for i in frames:
		game.boss.wait = 999.0
		for h in game.heroes:
			if h != game.heroes[game.active]:
				h.think = 999.0
				h.wish = Vector3.ZERO
		await process_frame

func _every_skill() -> void:
	var harmless := ["indra", "manto", "cintila", "incons", "clareza", "dandelion", "absorve", "dente", "tsukuyomi", "passo", "esquivaD"]
	for hi in 3:
		var id: String = Catalog.HEROES[hi]
		await _new_game(hi)
		for k: String in Catalog.choices(id, "skills"):
			var me := _set_up()
			Progress.hero(id).skills = [k, "", ""]
			var before := game.boss.hp
			me.press("skill")
			await _play(3)
			var started := me.st == "skill" and me.kit.key == k
			await _play(200)
			var dealt := before - game.boss.hp
			var good := started and (dealt > 0.0 or k in harmless) and me.st in ["idle", "move", "air"]
			_check("%s %s (dano %d)" % [id, k, dealt], good)
		for k: String in Catalog.choices(id, "ult"):
			var me := _set_up()
			me.kit.ult = k
			var before := game.boss.hp
			me.press("ult")
			await _play(220)
			_check("%s supremo %s (dano %d)" % [id, k, before - game.boss.hp], before - game.boss.hp > 300.0)
		for k: String in Catalog.choices(id, "acc"):
			if not Catalog.ACCS[k].get("tool", false):
				continue
			var me := _set_up()
			Progress.hero(id).acc = [k, "", ""]
			me.press("tool")
			await _play(3)
			var started := me.st == "skill" and me.kit.key == k
			await _play(90)
			_check("%s ferramenta %s" % [id, k], started)

func _weapons() -> void:
	for id: String in Catalog.HEROES:
		for k: String in Catalog.choices(id, "weapon"):
			Progress.hero(id).weapon = k
			var h := Hero.new()
			root.add_child(h)
			var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/fighters.json"))
			h.build(id, Color.WHITE, game, data[id])
			if h.kit.weapon_id != k or h.stats.light.size() != 4:
				_check("%s arma %s" % [id, k], false)
			h.queue_free()
		Progress.hero(id).weapon = Catalog.START[id].weapon
	_check("todas as armas montam", true)

func _combos() -> void:
	Progress.hero("shinkai").skills = ["circle", "passo", ""]
	await _new_game(0)
	var me := _set_up()
	me.press("light")
	await _play(12)
	me.press("skill")
	await _play(3)
	_check("golpe que acerta cancela em habilidade", me.st == "skill" and me.kit.key == "circle")
	for i in 120:
		if game.boss.airborne():
			break
		await _play(1)
	_check("Círculo de Raijin lança o chefe", game.boss.airborne())
	me.press("heavy")
	for i in 60:
		if me.st == "air":
			break
		await _play(1)
	_check("pesado persegue o chefe no ar", me.st == "air" and me.position.y > 0.4)
	for i in 4:
		await _play(14)
		me.press("light")
	await _play(16)
	_check("combo aéreo passa de 4 golpes (%d)" % me.combo, me.combo >= 4)
	me.press("dodge")
	await _play(3)
	_check("esquiva no ar reposiciona e recomeça", me.st == "air" and me.combo == 0 and game.log_events.get("air_dash", 0) == 1)
	await _play(14)
	me.press("heavy")
	var high := false
	for i in 90:
		await _play(1)
		if me.kit.bounced and game.boss.position.y > 0.5:
			high = true
	_check("a queda faz o chefe quicar", high)
	me = _set_up()
	var B := game.boss
	B.atk = "jab3"
	me.kit.buffs["incons"] = 5.0
	var hp := me.hp
	game.boss_hits(me, {"kind": "r", "dmg": 10.0})
	_check("Inconsciência não deixa interromper", me.hp < hp and me.st == "idle")
	me = _set_up()
	me.hp = 1.0
	me.kit.stood = false
	game.boss_hits(me, {"kind": "r", "dmg": 40.0})
	_check("Última Resistência segura um golpe fatal", me.alive() and me.hp == 1.0)
	me = _set_up()
	game.boss.take(game.boss.max_hp * 2.0, true, "light")
	await _wait(60)
	_check("vitória paga a recompensa e salva (%s)" % [game.field.reward.get("xp", 0)], game.over == "win" and game.field.reward.get("xp", 0) > 0 and FileAccess.get_file_as_string(PATH).contains("cronos"))

func _screens() -> void:
	game.queue_free()
	await _wait(2)
	Engine.time_scale = 1.0
	_wipe()
	Progress.data().xp = 3000
	var menu := Menu.new()
	root.add_child(menu)
	await _wait(5)
	var press := func(begins: String) -> bool:
		for c in menu.box.get_children():
			if c is Button and (c as Button).text.begins_with(begins) and not c.disabled:
				c.pressed.emit()
				return true
		return false
	_check("menu abre a equipe", press.call("Equipe"))
	_check("abre equipamento", press.call("Equipamento"))
	await _wait(2)
	_check("abre a lista de armas", press.call("Arma"))
	_check("escolhe a Rapieira", press.call("Rapieira") and Progress.equipped(Catalog.HEROES[menu.hero], "weapon") == "rapier")
	press.call("Voltar")
	_check("abre a árvore", press.call("Árvore"))
	await _wait(3)
	var web: Control = menu.box.get_children().filter(func(c): return c is Screens.Web)[0]
	var might: Array = web.get_children().filter(func(b): return b.text.begins_with("Mão Pesada"))
	might[0].pressed.emit()
	_check("aprende um nó pela tela", Progress.knows(Catalog.HEROES[menu.hero], "might"))
	await _wait(3)
	press.call("Voltar")
	_check("abre atributos", press.call("Atributos"))
	menu.queue_free()

func _run() -> void:
	Progress.path = PATH
	_save_rules()
	_rich()
	await _every_skill()
	_weapons()
	await _combos()
	await _screens()
	_wipe()
	print("falhas: ", failed)
	quit(failed)
