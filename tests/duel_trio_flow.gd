extends SceneTree

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var session := root.get_node("Session")
	main.active.confirm.pressed.emit()
	main.active.trio.pressed.emit()
	var duel: Node = main.active
	var fight: RefCounted = duel.fight
	if fight == null or fight.trio == null or duel.models.size() != 4 or duel.camera == null:
		_check(false, "menu abre o trio com quatro modelos e câmera")
		quit(1)
		return
	for id in ["shinkai", "thomas", "mikhail", "cronos"]:
		var anim: AnimationPlayer = duel.models[id].anim
		var action := &"jab3" if id == "cronos" else &"heavy"
		_check(anim.has_animation(action) and anim.get_animation(action).get_track_count() > 0, "%s: clipe importado com trilhas" % id)
	await _frames(300)
	fight.boss_wait = 99.0
	var initial: Vector3 = fight.player_position
	Input.action_press(&"move_forward")
	await _frames(26)
	_check(fight.player_position.distance_to(initial) > 0.4 and duel.models.shinkai.action == &"run", "movimento e clipe via InputMap")
	Input.action_release(&"move_forward")
	var previous_look: Vector3 = duel.camera_look
	await _tap(&"swap_next")
	_check(fight.active_hero_id == &"thomas" and duel.hud.hero_name.text == "THOMAS", "troca Shinkai → Thomas")
	await _frames(50)
	_check(duel.camera_look.distance_to(previous_look) > 0.3 and duel.models.thomas.node.position.is_equal_approx(fight.player_position), "câmera e modelo acompanham Thomas")

	fight.aura = 100.0
	await _tap(&"skill")
	_check(duel.models.thomas.action == &"sickKick" and fight.aura < 100.0, "habilidade de Thomas consome aura e anima o modelo")
	await _frames(115)
	await _tap(&"swap_next")
	_check(fight.active_hero_id == &"mikhail" and duel.hud.hero_name.text == "MIKHAIL", "troca Thomas → Mikhail")

	var moved := false
	var swung := false
	var ally_damage := false
	var ally_origins := {}
	for id in fight.ally_states:
		ally_origins[id] = duel.models[id].node.position
	var boss_hp: float = fight.boss_hp
	for i in range(600):
		await physics_frame
		for id in fight.ally_states:
			var model: Dictionary = duel.models[id]
			moved = moved or model.node.position.distance_to(ally_origins[id]) > 0.4
			swung = swung or (model.action in [&"l1", &"l2", &"l3", &"l4", &"heavy"] and model.anim.current_animation_position > 0.08)
		ally_damage = ally_damage or fight.boss_hp < boss_hp
		if moved and swung and ally_damage:
			break
	_check(moved and swung and ally_damage, "IA move os aliados, toca um clipe de ataque e acerta Cronos")

	await _tap(&"flask")
	_check(fight.trio.flasks == 1, "frasco não gasta dose com vida cheia")
	fight.player_hp = fight.player_max * 0.5
	fight.player_position = Vector3(0, 0, -11)
	fight.boss_position = Vector3(0, 0, 5)
	await _tap(&"flask")
	_check(duel.models.mikhail.action == &"drink" and fight.trio.flasks == 0, "frasco anima Mikhail e consome a dose compartilhada")
	await _frames(190)
	_check(is_equal_approx(fight.player_hp, fight.player_max * 0.85), "frasco cura 35%")

	_place(fight)
	await _tap(&"light")
	_check(duel.models.mikhail.action == &"l1", "golpe leve anima Mikhail")
	await _frames(165)
	_place(fight)
	boss_hp = fight.boss_hp
	await _tap(&"heavy")
	_check(duel.models.mikhail.action == &"heavy", "golpe pesado anima Mikhail")
	await _frames(170)
	_check(fight.boss_hp < boss_hp, "golpe pesado reduz vida de Cronos")
	_place(fight)
	fight._start_boss_attack(&"jab3")
	var hit_at: float = fight.attacks.jab3.hits[0].t / fight.boss_rate
	while fight.boss_age < hit_at - 0.05:
		await physics_frame
	var hp: float = fight.player_hp
	await _tap(&"parry")
	await _frames(18)
	_check(duel.models.mikhail.action == &"parryHit" and fight.player_hp == hp, "aparo perfeito anima e preserva vida")
	await _frames(190)

	_place(fight)
	fight.aura = 100.0
	await _tap(&"forma")
	_check(fight.trio.active().forma.transforming and duel.models.mikhail.action == &"forma", "forma prateada em simulação e animação")
	await _frames(680)
	_check(not fight.trio.active().forma.transforming and fight.trio.active().forma.remaining > 0.0, "forma permanece após a transformação")

	_place(fight)
	fight.aura = 100.0
	Input.action_press(&"charge")
	await _frames(240)
	Input.action_release(&"charge")
	_check(fight.trio.active().zen_ready, "carga via InputMap prepara o zênite")
	await _tap(&"ultimate")
	_check(fight.trio.active().ultimate.active, "supremo inicia pelo InputMap")
	for i in range(240):
		if duel.models.mikhail.action == &"ultPush":
			break
		await physics_frame
	_check(duel.models.mikhail.action == &"ultPush", "supremo percorre clipes de Mikhail")

	session.show_menu()
	session.start_duel([])
	_check(main.active.fight == null and main.active.hud.overlay.visible, "elenco vazio mostra erro")
	session.show_menu()
	session.start_duel([&"cronos"])
	_check(main.active.fight == null and main.active.hud.overlay.visible, "elenco inválido mostra erro")

	main.queue_free()
	await process_frame
	print("Duelo em trio: %d falha(s)." % failures)
	quit(1 if failures else 0)


func _place(fight: RefCounted) -> void:
	fight.boss_position = Vector3.ZERO
	fight.boss_yaw = 0.0
	fight._play_boss(&"idle")
	fight._boss_target = fight.active_hero_id
	fight._target.prey = fight.active_hero_id
	fight._target.was_ = &"idle"
	fight.boss_wait = 99.0
	fight.player_position = Vector3(0, 0, 2.0)
	fight.player_yaw = PI


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _frames(2)
	Input.action_release(action)


func _frames(count: int) -> void:
	for i in range(count):
		await physics_frame


func _check(condition: bool, message: String) -> void:
	if condition:
		print("OK: " + message)
	else:
		failures += 1
		push_error("Falhou: " + message)
