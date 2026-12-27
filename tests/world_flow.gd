extends SceneTree

const Data = preload("res://scripts/world/data.gd")
const Foes = preload("res://scripts/world/foes.gd")
const Field = preload("res://scripts/world/field.gd")
const ChapterSpots = preload("res://scripts/world/chapterspots.gd")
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
	var cell: Vector2i = world.scene_cell
	var ground := world.terrain.get_node("Terreno_%d_%d/Malha" % [cell.x, cell.y]) as MeshInstance3D
	var surface := ground.material_override as StandardMaterial3D
	_check(surface.vertex_color_use_as_albedo and surface.albedo_texture != null and surface.uv1_world_triplanar,
		"material do chão combina cores locais e textura sem emendas")
	var cel_solid := false
	for draw: MeshInstance3D in world.terrain.get_node("Cenario").find_children("*", "MeshInstance3D", true, false):
		if draw.material_override is ShaderMaterial and draw.material_override.shader == ArtMaterials.SHADERS[&"cel_env"]:
			cel_solid = true
			break
	_check(cel_solid, "sólidos do mundo usam o shader de cenário")
	_check(world.terrain.has_node("MarcosDistantes/TreeOfLight")
		and world.terrain.has_node("MarcosDistantes/Vista0"), "Árvore de Luz e aqueduto vêm das malhas da origem")
	world.task.switch_hero("shinkai")
	var snapped: Vector3 = world.player.position
	world._update_company(0.0)
	var before: Vector3 = world.task.allies.members.thomas.at
	world._place(snapped + Vector3(0, 0, -8), world.task.travel.yaw)
	world._update_company(0.1)
	var follower: Dictionary = world.ally_nodes.get("thomas", {})
	_check(follower.has("rig") and follower.node.visible
		and before != world.task.allies.members.thomas.at, "Thomas segue o líder com rig real")
	world._place(snapped, world.task.travel.yaw)
	for id in ["shinkai", "thomas", "mikhail"]:
		world.task.switch_hero(id)
		world._update_avatar(0.0, Vector3.ZERO)
		world._update_company(0.0)
		world._refresh_hud()
		_check(world.avatar_id == StringName(id) and world.avatar.has("rig"), "modelo e rig no mundo: " + id)
		_check(world.wild_hud.hero == id and world.wild_hud.flask.current == world.task.state.flask
			and world.wild_hud.souls == world.task.state.souls
			and world.ally_nodes.values().filter(func(model: Dictionary) -> bool: return model.node.visible).size() == 2,
			"HUD e dois companheiros acompanham a troca: " + id)
		if world.avatar.has("rig"):
			var animator = world.avatar.animator
			var previous: float = animator.phase
			world._update_avatar(0.1, Vector3(0, 0, 5.5), true)
			_check(animator.phase != previous, "marcha procedural no mundo: " + id)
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
	var position: Vector3 = world.player.position
	var kills: int = world.task.state.kills
	var terrain: Node = world.terrain
	world.task.allies.members.thomas.hp = 0.5
	world.task.encounter_step(position, false)
	_check(session.route == &"world" and main.active == world and world.terrain == terrain
		and world.task.field.pending.id == group.id, "encontro começa na mesma cena e no mesmo terreno")
	if world.skirmish == null:
		_check(false, "combate instanciado no mundo")
		quit(1)
		return
	var fight = world.skirmish
	_check(fight.fighters.size() == group.kinds.size() and fight.party_ids.size() == 3
		and world.enemy_models.all(func(model: Dictionary) -> bool: return model.has("rig")),
		"todos os inimigos e os três heróis participam")
	world.task.state.flask = 1
	fight.trio.flasks = 1
	fight.queue_action(&"flask")
	world.simulate(1.0 / 120.0, Vector3.ZERO)
	_check(world.task.state.flask == 0 and fight.trio.active().state == &"drink", "frasco usa a dose da exploração")
	fight.trio.active().leave_control()
	fight.queue_action(&"swap_next")
	world.simulate(1.0 / 120.0, Vector3.ZERO)
	_check(world.task.hero != "thomas" and world.avatar_id == StringName(world.task.hero), "troca assume o aliado no terreno")
	var enemy = fight.fighters[0]
	enemy.damage(0.0, 10000.0)
	_check(enemy.state == &"broken", "golpes podem quebrar a postura do inimigo no mundo")
	for i in fight.fighters.size():
		enemy = fight.fighters[i]
		enemy._kneel()
		enemy.begin_execution()
		enemy.end_execution()
		if i == 0 and fight.fighters.size() > 1:
			_check(fight.result == &"", "derrubar um inimigo não encerra o grupo")
	world.simulate(1.0 / 120.0, Vector3.ZERO)
	_check(session.route == &"world" and main.active == world and world.terrain == terrain
		and world.player.position.distance_to(position) < 12.0 and world.task.state.flags.flow_test == 1,
		"vitória retoma a exploração sem trocar cenário ou perder progresso")
	_check(not world.task.field.battle and world.task.field.defeated.has(group.id)
		and world.task.state.kills == kills + group.kinds.size(), "vitória resolve o encontro e registra as baixas")
	var retry_group: Dictionary = Foes.groups("land", Vector3.ZERO)[1]
	_check_return_without_victory(main, session, retry_group)
	_check_campaign(main, session)
	print("Fluxo do mundo aberto: %d falha(s)." % failures)
	main.queue_free()
	await process_frame
	quit(failures)


func _check_campaign(main: Node, session: Node) -> void:
	var world: Node = main.active
	var flow: Node = main.story.flow
	flow.save_path = ""
	flow.won.clear()
	flow.won.append(&"pro-shinkai")
	world._toggle_map()
	var next: Dictionary = flow.catalog.next_pending(flow.won)
	var marker: Dictionary = world.tactical_map._layers[&"world"].get(&"historia", {})
	var target: Dictionary = ChapterSpots.CHAPTER_SPOTS[next.id]
	_check(marker.get("x") == target.x and marker.get("z") == target.z,
		"mapa mostra o ponto original do próximo capítulo")
	world._close_map()
	world.task.change_zone("domino")
	var well := ChapterSpots.start("pro-shinkai", "domino", "door")
	world._show_zone(well)
	world._place(well + Vector3(0, 0, 4), 0.73)
	var nearby: Array = world._choices(world.player.position, false)
	_check(not nearby.any(func(option: Dictionary) -> bool: return option.key == "chapter"),
		"prólogo não começa por proximidade distante")
	world._place(well, 0.73)
	world.nearby = world._choices(world.player.position, false)
	var option: int = world.nearby.find_custom(func(choice: Dictionary) -> bool: return choice.key == "chapter")
	if option < 0:
		_check(false, "prólogo disponível junto ao poço de Domino")
		return
	_check(world.nearby[option].text.begins_with("Reviver ") and not is_instance_valid(main.story._modal),
		"o prólogo concluído oferece Reviver sem abrir automaticamente")
	world.option_index = option
	var position: Vector3 = world.player.position
	_check(world.interact(), "interação abre a escolha dos heróis")
	main.story._picked.assign([&"shinkai"])
	main.story._accept_party()
	if main.story._modal != null:
		main.story._modal.skip()
	_check(session.route == &"combat" and session.encounter.get("chapter") == &"pro-shinkai",
		"o poço abre a missão real da campanha")
	_check(session.world_state.task.state.trail.zone == "domino", "início guarda o ponto da história")
	session.finish_encounter(&"defeat")
	flow.onwards()
	world = main.active
	_check(session.route == &"world" and world.task.zone == "domino" and world.player.position == position,
		"voltar após a missão restaura a zona e o ponto exatos")


func _check_return_without_victory(main: Node, session: Node, group: Dictionary) -> void:
	var world: Node = main.active
	world._place(Data.point(group.at), 0.73)
	var kills: int = world.task.state.kills
	for outcome in [&"", &"defeat"]:
		var label := "derrota" if outcome == &"defeat" else "fuga"
		world.task.encounter_step(world.player.position, false)
		var reached: bool = session.route == &"world" and world.skirmish != null and world.task.field.pending.id == group.id
		_check(reached, "grupo pode ser enfrentado antes do retorno por " + label)
		if not reached:
			return
		if outcome == &"defeat":
			for id in world.skirmish.party_ids:
				world.skirmish.trio.heroes[id].hp = 0.0
				world.skirmish.trio.heroes[id].state = &"dead"
			world.skirmish._sync_party()
		else:
			for enemy in world.skirmish.fighters:
				enemy.position += Vector3(70, 0, 0)
		world.simulate(1.0 / 120.0, Vector3.ZERO)
		var stayed: bool = session.route == &"world" and main.active == world and not world.task.field.battle
		_check(stayed, "retorno por %s não reinicia o combate no primeiro tick" % label)
		if not stayed:
			return
		_check(not world.task.field.can_engage(), "intervalo após " + label)
		if outcome == &"defeat":
			var camp: Vector3 = world.task.camp_start()
			_check(Vector2(world.player.position.x - camp.x, world.player.position.z - camp.z).length() < 0.01,
				"derrota retorna ao acampamento")
		_check(world.task.state.kills == kills and not world.task.field.defeated.has(group.id),
			"retorno por %s não resolve o grupo" % label)
		world.task.field.step(Field.REENGAGE_DELAY)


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
