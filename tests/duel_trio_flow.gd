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
		if id != "cronos":
			var model: Dictionary = duel.models[id]
			_check(model.get("skeleton") is Skeleton3D and model.get("rig") is CharacterRig and model.get("animator") is PoseAnimator and model.get("sway") is HairSway, "%s: componentes procedurais no modelo" % id)
			_check(not anim.active and not anim.is_playing(), "%s: AnimationPlayer não escreve no esqueleto" % id)
			_check(model.hair_indices.size() == 3 and not model.hair_indices.has(-1), "%s: alvos de deformação do cabelo" % id)
	await _frames(300)
	fight.boss_wait = 99.0
	await _frames(185)
	var shinkai: Dictionary = duel.models.shinkai
	_check(shinkai.animator.current.hang > 0.99 and _joint_angle(shinkai.skeleton, "upR", "foR", "haR") < 8.0, "repouso relaxa e estende o cotovelo no esqueleto")
	var initial: Vector3 = fight.player_position
	var foot := _bone_pose(shinkai.skeleton, "ftL")
	Input.action_press(&"move_forward")
	await _frames(26)
	_check(fight.player_position.distance_to(initial) > 0.4 and shinkai.action == &"run", "movimento via InputMap")
	_check(shinkai.animator.phase > 0.0 and not foot.is_equal_approx(_bone_pose(shinkai.skeleton, "ftL")), "stride altera o pé no Skeleton3D")
	var hair_changed := false
	for index: int in shinkai.hair_indices:
		if index >= 0:
			hair_changed = hair_changed or absf(shinkai.hair.get_blend_shape_value(index)) > 0.001
	_check(hair_changed and shinkai.sway.displacement.length() > 0.0, "marcha aciona a mola nas pontas da malha de cabelo")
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
			swung = swung or (model.action in [&"l1", &"l2", &"l3", &"l4", &"heavy"] and not model.animator.animation.is_empty() and model.animator.time > 0.08)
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
	var mikhail: Dictionary = duel.models.mikhail
	var hand := _bone_pose(mikhail.skeleton, "haR")
	await _tap(&"light")
	_check(duel.models.mikhail.action == &"l1", "golpe leve anima Mikhail")
	await _frames(18)
	_check(not hand.is_equal_approx(_bone_pose(mikhail.skeleton, "haR")), "golpe leve muda o punho real")
	await _frames(165)
	_place(fight)
	boss_hp = fight.boss_hp
	hand = _bone_pose(mikhail.skeleton, "haR")
	await _tap(&"heavy")
	_check(duel.models.mikhail.action == &"heavy", "golpe pesado anima Mikhail")
	await _frames(35)
	var skeleton: Skeleton3D = mikhail.skeleton
	_check(not hand.is_equal_approx(_bone_pose(skeleton, "haR")), "golpe pesado muda o punho real")
	var elbow := _joint_angle(skeleton, "upR", "foR", "haR")
	var knee := _joint_angle(skeleton, "thL", "shL", "ftL")
	var forearm := (_bone_pose(skeleton, "haR").origin - _bone_pose(skeleton, "foR").origin).normalized()
	var blade: Vector3 = (skeleton.global_basis.inverse() * mikhail.weapon.global_basis.y).normalized()
	_check(elbow <= CharacterRig.JOINT.elbow + 0.1 and knee <= CharacterRig.JOINT.knee + 0.1, "golpe preserva os limites de cotovelo e joelho no esqueleto")
	_check(forearm.dot(blade) >= -sin(deg_to_rad(CharacterRig.JOINT.gripBack)) - 0.01, "arma procedural respeita o limite de recuo do punho")
	await _frames(170)
	_check(fight.boss_hp < boss_hp, "golpe pesado reduz vida de Cronos")
	_place(fight)
	fight._start_boss_attack(&"jab3")
	var hit_at: float = fight.attacks.jab3.hits[0].t / fight.boss_rate
	while fight.boss_age < hit_at - 0.05:
		await physics_frame
	var hp: float = fight.player_hp
	hand = _bone_pose(skeleton, "haR")
	await _tap(&"parry")
	await _frames(18)
	_check(duel.models.mikhail.action == &"parryHit" and fight.player_hp == hp, "aparo perfeito anima e preserva vida")
	_check(not hand.is_equal_approx(_bone_pose(skeleton, "haR")), "aparo muda o punho real")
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


func _bone_pose(skeleton: Skeleton3D, bone: StringName) -> Transform3D:
	return skeleton.get_bone_global_pose(skeleton.find_bone(bone))


func _joint_angle(skeleton: Skeleton3D, first: StringName, middle: StringName, last: StringName) -> float:
	var center := _bone_pose(skeleton, middle).origin
	var a := center - _bone_pose(skeleton, first).origin
	var b := _bone_pose(skeleton, last).origin - center
	return rad_to_deg(a.angle_to(b))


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
