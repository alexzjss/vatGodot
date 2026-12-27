extends SceneTree

const Task = preload("res://scripts/world/task.gd")
const Secrets = preload("res://scripts/world/secrets.gd")
const Save = preload("res://scripts/world/save.gd")
const Data = preload("res://scripts/world/data.gd")
const Progress = preload("res://scripts/world/progress.gd")
const Brew = preload("res://scripts/world/brew.gd")
const Dungeons = preload("res://scripts/world/dungeons.gd")
const Sites = preload("res://scripts/world/sites.gd")
const Life = preload("res://scripts/world/life.gd")
const Travel = preload("res://scripts/world/travel.gd")
const Land = preload("res://scripts/world/land.gd")
const Wild = preload("res://scenes/world/wild.tscn")
const SLOT = "user://world-gameplay-headless.json"

var failures := 0
var exercised := {}
var task := Task.new(SLOT, null, false)


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, text: String) -> void:
	if not ok:
		failures += 1
		push_error(text)


func _act(s: Dictionary, hero: String, key: String, i: int = -1, offset := Vector3.ZERO) -> bool:
	for action: Dictionary in task.secrets.choices(s, hero, true):
		if action.key == key and action.index == i:
			return task.secrets.interact(action, hero, action.at + offset, true)
	return false


func _hit(s: Dictionary, hero: String, tool: String, at: Vector3) -> bool:
	var center := task.secrets._at(s) + at
	return task.secrets.touch(hero, tool, center, center + Vector3(0, 0.03, 0), true)


func _solve(s: Dictionary) -> bool:
	var secrets := task.secrets
	var p := secrets._at(s)
	match s.kind:
		"mill":
			_check(not _act(s, "thomas", "solve") and not secrets.examine(s.id).is_empty(), "Examinar não resolve")
			_act(s, "mikhail", "solve")
		"yard", "chain", "tomb":
			_act(s, "thomas", "solve")
		"fires":
			_act(s, "thomas", "torch")
			for i in 3:
				_act(s, "shinkai", "fire", i)
		"stones":
			_act(s, "shinkai", "listen")
			for i in s.o.get("song", Secrets.SONG):
				_act(s, "shinkai", "sequence", i)
		"rock", "pebble", "mouth":
			_hit(s, "mikhail", "picareta", Vector3.UP * (1.6 if s.kind == "mouth" else 0.8))
		"mast", "liftpower":
			_hit(s, "shinkai", "raio", Vector3.UP * 3.6)
		"eye":
			_hit(s, "mikhail", "rifle", Vector3(-0.55, 4.8, 0))
		"salt":
			_hit(s, "thomas", "sal", Vector3.ZERO)
			_act(s, "thomas", "salt_dig")
			_check(secrets.has(s.id + "2"), "A trilha de sal separa revelar de cavar")
		"levers":
			for i in 3:
				_act(s, Save.TEAM[i], "timer", i)
		"cache", "dig", "cairn":
			_act(s, "thomas", "collect")
		"statues", "vanes":
			for i in secrets._count(s):
				_act(s, "mikhail", "turn", i)
				for _n in 3:
					if secrets._memory(s).turns[i] == 0:
						break
					secrets.time += 0.81
					_act(s, "mikhail", "turn", i)
		"blocks":
			for step in [Vector3.LEFT, Vector3.LEFT, Vector3.LEFT, Vector3.BACK]:
				_act(s, "shinkai", "push", -1, step)
		"tombs":
			for i in 5:
				_act(s, "thomas", "sequence", Secrets.GRAVES.find(i))
		"light":
			for at: Vector2 in Secrets.WISP:
				secrets.step(1, p + Vector3(at.x, 0, at.y), {}, false)
		"bells":
			for i in 3:
				var at: Vector3 = secrets._part(s, i) + Vector3.UP * [4, 6, 5][i]
				secrets.touch("mikhail", "rifle", at, at + Vector3.UP * 0.03, true)
		"conductor":
			_check(not _act(s, "shinkai", "charge"), "Bobina sem hastes não solta o baú")
			for i in 3:
				_act(s, "thomas", "rod", i)
			_act(s, "shinkai", "charge")
		"hang":
			_hit(s, "mikhail", "rifle", Vector3.UP * 5.2)
		"night":
			secrets.step(0.1, p, {"night": 0.8}, false)
			_act(s, "shinkai", "prize")
		"rain":
			secrets.step(4, p, {"rain": 0.8}, false)
		"dial":
			secrets.step(0.1, p, {"time": 0.74}, false)
		"race":
			_act(s, "shinkai", "race")
			secrets.time += 4.3
			_check(not _act(s, "shinkai", "prize"), "Corrida expira em 4,2 s")
			_act(s, "shinkai", "race")
			_act(s, "shinkai", "prize")
		"shed":
			if s.o.get("ghost", false):
				_hit(s, "thomas", "sal", Vector3(0, 1.3, 2.6))
			else:
				_hit(s, "mikhail", "picareta", Vector3(0, 1.3, 2.6))
		"web", "prize":
			_act(s, "shinkai", "prize")
		"jar":
			_hit(s, "mikhail", "rifle", Vector3.UP * 3)
		"crow":
			if s.o.h < 2:
				_act(s, "mikhail", "collect")
			else:
				_hit(s, "mikhail", "rifle", Vector3.UP * (s.o.h + 0.35))
		"pit":
			var bridge := Vector3(-7, 0, -152)
			_check(secrets.step(0.1, bridge, {}, false) != bridge, "Sem lampião, a ponte não sustenta")
			secrets.lamp.step("thomas", task.state.items, bridge)
			var crossed := secrets.step(0.1, bridge, {}, false) == bridge
			_check(crossed, "Lampião revela e sustenta o caminho")
			exercised[s.kind] = crossed
			return crossed
		"ghostlever":
			secrets.lamp.home()
			_check(not _act(s, "thomas", "ghost"), "Alavanca invisível não pode ser puxada")
			secrets.lamp.step("thomas", task.state.items, p)
			_check(_act(s, "thomas", "ghost") and s.id in secrets.completed() and not secrets.has(s.id), "Porta espectral abre temporariamente")
			secrets.step(0.1, Vector3(p.x, 0, s.o.gate - 2), {}, false)
		"sluice":
			var plate := Vector3(-5, 0, Dungeons.POOL.z0 - 2.6)
			_check(task.switch_hero("mikhail"), "Trocar para o dono das botas")
			_check(task.use_tool("botas", plate, plate, func(_a: Vector3, _b: Vector3) -> bool: return true, false), "Calçar botas")
			secrets.step(0.1, plate, {}, task.travel.iron)
			task.use_tool("botas", plate, plate, func(_a: Vector3, _b: Vector3) -> bool: return true, false)
		"relay":
			_check(task.switch_hero("shinkai"), "Trocar para o dono do carretel")
			var coil := Vector3(-6, 0, -144.5)
			var far := Vector3(-6, 0, -155.5)
			var clear := func(_a: Vector3, _b: Vector3) -> bool: return true
			_check(task.use_tool("carretel", coil, coil, clear, false), "Primeira estaca")
			_check(not task.use_tool("carretel", far, far, func(_a: Vector3, _b: Vector3) -> bool: return false, false), "O fio não atravessa pedra")
			for at in [Vector3(4, 0, -150), far]:
				_check(task.use_tool("carretel", at, at, clear, false), "Estacas ligadas")
			_act(s, "shinkai", "charge")
		_:
			return false
	var solved := secrets.has(s.id)
	exercised[s.kind] = solved
	if solved:
		_act(s, "shinkai", "open")
	return solved


func _secrets() -> void:
	var signaled := []
	task.secrets.solved.connect(func(id: String, _at: Vector3) -> void: signaled.append(id))
	var covered := {}
	for s: Dictionary in task.secrets.zones.land:
		covered[s.kind] = s
	var secrets := task.secrets
	_check(task.enter("d_bunker", task.entrance("d_bunker")).is_empty(), "O bunker requer olhar o corte")
	_check(task.enter("d_well", task.entrance("d_well")).is_empty(), "Shinkai não desce o poço")
	Progress.give(task.state, {"tool": "pa", "note": covered.cache.o.get("note", "cache")})
	_check(_solve(covered.yard), "Tranca do pátio")
	_check(secrets.has("archote"), "Baú do pátio entrega o archote")
	for kind in covered:
		if kind in ["yard", "crow"]:
			continue
		_check(_solve(covered[kind]), "Resolver " + kind)
	for row: Array in Sites.of_kind("crow"):
		var previous: int = task.state.flags.get("x_crows", 0)
		_check(_solve(secrets.by_id[row[1]]), "Corvo " + row[1])
		_check(task.state.flags.x_crows == previous + 1, "Contagem do corvo " + row[1])
		_check(not secrets.touch("thomas", "rifle", Vector3.ZERO, Vector3.ZERO, true), "Ferramenta do outro herói")
	_check(task.state.flags.get("x_crows", 0) == 155, "Todos os corvos da origem")
	_check(signaled.size() >= 155, "Resolução emite sinal para cena")


func _dungeons() -> void:
	task.state.flags.cut = 1
	for id: String in Dungeons.DUNGEONS:
		if id == "d_well":
			task.switch_hero("mikhail")
		var data: Dictionary = Dungeons.DUNGEONS[id]
		var entered := task.enter(id, task.entrance(id))
		_check(not entered.is_empty() and task.zone == id and entered.get("at") == Data.point(data.start), id + ": entrada")
		if not data.doors.is_empty():
			_check(not Dungeons.door_open(data.doors[-1], task.secrets.completed()), id + ": começa fechada")
		for part: Dictionary in task.secrets.zones[id]:
			_check(_solve(part), id + ": " + part.id)
		for door: Dictionary in data.doors:
			_check(Dungeons.door_open(door, task.secrets.completed()), id + ": abre a porta")
		_check(not task.leave(Data.point(data.out)).is_empty() and task.zone == "land", id + ": saída")
	_check(exercised.size() == Secrets.KINDS.size() and exercised.values().all(func(done: bool) -> bool: return done),
		"Todos os KINDS: %s" % str(exercised))
	_check(["lampiao", "botas", "carretel"].all(task.state.items.has), "Itens das masmorras")
	var lamp := task.secrets.lamp
	lamp.step("thomas", task.state.items, Vector3.ZERO)
	_check(lamp.on and lamp.lit(Vector3(6, 0, 0)) and lamp.use("thomas", task.state.items, Vector3.ZERO),
		"Lampião aceso no cinto, revela e pode ser pousado")
	lamp.step("mikhail", task.state.items, Vector3(14, 0, 0))
	_check(lamp.on and lamp.lit(Vector3.ZERO) and not lamp.use("thomas", task.state.items, Vector3(4, 0, 0)),
		"Lampião fica no chão até recolher de perto")


func _infinity_entry() -> void:
	var exploration := Task.new(SLOT, null, false)
	var stone := exploration.entrance("infinity")
	var approach := stone + Vector3(0, 0, 4)
	approach.y = Land.floor(approach.x, approach.z)
	var far := approach + Vector3(0, 0, 1.1)
	far.y = Land.floor(far.x, far.z)
	var infinity_prompt := func(option: Dictionary) -> bool:
		return option.key == "enter" and option.id == "infinity"
	_check(not exploration.choices(far, false).any(infinity_prompt) and exploration.enter("infinity", far).is_empty(),
		"Pedra Azul fora do alcance de 5 m")
	_check(exploration.choices(approach, false).any(infinity_prompt),
		"Pedra Azul oferece entrada no chão, fora do colisor")
	_check(not exploration.enter("infinity", approach).is_empty() and exploration.zone == "infinity",
		"Pedra Azul aceita a entrada na mesma distância do prompt")


func _movement() -> void:
	var travel := Travel.new()
	var dry := func(_offset: Vector3) -> float: return 0.0
	var deep := func(_offset: Vector3) -> float: return 3.0
	var trot := travel.step(1.0 / 120, Vector3.BACK, false, true, 0.0, false, 0.0, dry)
	var run := travel.step(1.0 / 120, Vector3.BACK, true, true, 0.0, false, 0.0, dry)
	_check(is_equal_approx(trot.length(), 5.5) and is_equal_approx(run.length(), 9.0), "Trote 5,5 m/s, corrida 9 m/s")
	var jumped := false
	for i in 15:
		var step := travel.step(1.0 / 120, Vector3.ZERO, false, true, 0.0, i == 0, 0.0, dry)
		jumped = jumped or step.y > 0
	_check(jumped, "Pulo após o agachamento")
	travel.water_check(1.2, 0)
	_check(travel.swimming and not travel.can_attack() and not travel.can_be_hit(), "Nado impede atacar e ser atingido")
	travel.water_check(1.02, 0)
	_check(travel.swimming, "Histerese do nado")
	travel.water_check(0.98, 0)
	_check(not travel.swimming, "Volta a ficar de pé")
	travel.iron = true
	travel.water_check(3.0, 0)
	_check(not travel.swimming, "Botas de Ferro afundam")
	travel.iron = false
	var horses := task.horses
	var at: Vector3 = horses.list[horses.list.size() - 1].at
	var index := horses.near(at)
	_check(horses.mount(index, at), "Montar a cavalo")
	travel.mounted = true
	for _i in 400:
		travel.step(1.0 / 120, Vector3.BACK, true, true, 0, false, 0, dry)
	_check(travel.pace > 15, "Galope a 15,5 m/s")
	_check(travel.step(1.0 / 120, Vector3.BACK, true, true, 0, false, 0, deep).is_zero_approx(),
		"Cavalo recusa água funda")
	horses.dismount(at, 0)
	_check(horses.ridden < 0 and horses.call_horse(at), "Desmontar e chamar o cavalo")
	print("TRAVESSIA: trote %.1f m/s; corrida %.1f m/s; pulo, nado, galope e bloqueios." % [trot.length(), run.length()])


func _persistence() -> void:
	if FileAccess.file_exists(SLOT):
		DirAccess.remove_absolute(SLOT)
	var species := {}
	for j in range(-5, 10):
		for i in range(-5, 6):
			var herd := Life.roll(i, j, false)
			if not herd.is_empty():
				species[herd.kind] = true
	_check(species.size() >= 4 and Life.WHO.size() >= 18, "Fauna regional")
	Progress.give(task.state, {"souls": 60})
	_check(Progress.raise_attribute(task.state, "thomas", "power") and Progress.level(task.state, "thomas") == 2,
		"Nível após elevar atributo")
	Progress.give(task.state, {"recipe": "frasco", "mats": {"frost": 1}})
	_check(Brew.brew(task.state, "frasco") and Brew.consume(task.state, "frasco"), "Fabricação e consumo")
	_check(not Brew.consume(task.state, "frasco"), "Sem dose não se usa")
	var saved := task.save_game.persist()
	_check(saved == OK, "Salvar em user://: " + error_string(saved))
	var loaded := Save.new(SLOT)
	_check(loaded.restore() == OK and int(loaded.state.flags.x_crows) == 155 and loaded.state.items.has("lampiao"),
		"Restaurar versão e IDs")
	loaded.state.items.append("/tmp/nao-e-id.glb")
	_check(loaded.persist() == ERR_INVALID_DATA, "Caminhos absolutos não são persistidos")
	DirAccess.remove_absolute(SLOT)
	_check(loaded.restore() == ERR_FILE_NOT_FOUND, "Save ausente usa estado inicial")
	_rest_persistence()
	print("PROGRESSO: %d espécies nas amostras; atributos, receita e ciclo de save." % species.size())


func _rest_persistence() -> void:
	var original := Save.new(SLOT)
	original.state.souls = 123
	_check(original.persist() == OK, "Criar save existente para o teste de acampamento")
	var before := FileAccess.get_file_as_string(SLOT)
	var temporary := Task.new(SLOT, null, false)
	_check(temporary.state.souls != 123 and temporary.rest("farm") and temporary.state.camp == "farm",
		"Modo não persistente não carrega o save e descansa em memória")
	_check(FileAccess.get_file_as_string(SLOT) == before, "Descanso não persistente preserva o save existente")
	var persistent := Task.new(SLOT)
	_check(persistent.state.souls == 123 and persistent.rest("farm"), "Modo persistente carrega o save e descansa")
	_check(original.restore() == OK and original.state.camp == "farm", "Descanso persistente atualiza o disco")
	DirAccess.remove_absolute(SLOT)


func _strafe(world: Node3D) -> void:
	for yaw in [0.0, PI * 0.5]:
		world.camera_yaw = yaw
		world._update_camera(1.0)
		for action in [&"move_right", &"move_left"]:
			var before: Vector3 = world.player.position
			var right: Vector3 = world.camera.global_basis.x
			Input.action_press(action)
			for _i in 4:
				await physics_frame
			Input.action_release(action)
			var delta: Vector3 = world.player.position - before
			delta.y = 0
			var direction := 1.0 if action == &"move_right" else -1.0
			_check(delta.length() > 0.05 and direction * delta.normalized().dot(right) > 0.95,
				"%s segue o lado correto da câmera (yaw %.2f)" % [action, yaw])


func _run() -> void:
	_secrets()
	_dungeons()
	_infinity_entry()
	_movement()
	_persistence()
	var world := Wild.instantiate()
	if world.get_script() == null:
		world.free()
		_check(false, "wild.tscn carrega o script")
		quit(1)
		return
	world.persistent = false
	world.terrain_radius = 0
	root.add_child(world)
	for _i in 8:
		await physics_frame
	_check(world.steps > 0 and world.player.is_inside_tree() and world.camera.current and world.terrain.has_node("Ceu"),
		"Cena integrada e relógio de física")
	_check(absf(world.player.position.y - Land.floor(world.player.position.x, world.player.position.z)) < 0.8,
		"Jogador na malha do terreno")
	await _strafe(world)
	for id in ["d_well", "d_engine"]:
		if id == "d_well":
			world.task.switch_hero("mikhail")
		else:
			world.task.state.flags.x_e_lift = 1
		var entered: Dictionary = world.task.enter(id, world.task.entrance(id))
		_check(world._transition(entered) and world.zone_geometry.name == id, "Cena entra em " + id)
		world._refresh_markers(Vector3(0, 0, -150), false)
		_check(world.site_nodes.has("p_sluice" if id == "d_well" else "m_relay"), "Geometria do enigma em " + id)
		_check(world._transition(world.task.leave(Data.point(Dungeons.DUNGEONS[id].out))), "Cena sai de " + id)
	world.free()
	print("MUNDO: %d KINDS, %d corvos, %d masmorras; wild.tscn instanciada e simulada." %
		[exercised.size(), task.state.flags.get("x_crows", 0), Dungeons.DUNGEONS.size()])
	print("Gameplay de mundo aberto: %d falha(s)." % failures)
	quit(failures)
