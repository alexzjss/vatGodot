extends "side_encounter.gd"

const PATH := "res://assets/data/coliseum.json"
const Squad := preload("squad_controller.gd")

var squad: Squad
var _catalog := {}
var _intro := 0.0
var _echoes: Array[Dictionary] = []
var _echo_order: Array[StringName] = []
var _echo_index := 0
var _outside := {}
var _rng := RandomNumberGenerator.new()
var boss_receiver: Callable
var hero_receiver: Callable
const CLIMB := [&"heavy", &"light", &"dodge", &"heavy", &"parry"]
const LEDGES := [Vector2(-9.6, 0), Vector2(-7.4, -1.1), Vector2(-5.0, .9), Vector2(-2.6, -.7), Vector2(-.4, 0)]
var _opponents := []


func setup(data: Dictionary = {}) -> void:
	super.setup(data)
	_catalog = load_data(PATH)
	_opponents = []
	squad = null
	if not _catalog.get("frontier", {}).has(boss_id):
		finish(&"invalid")
		return
	_intro = 0.0
	_echoes.clear()
	_echo_order.clear()
	_echo_index = 0
	_outside.clear()
	_rng.seed = int(data.get("seed", 0))
	if id == &"Judgement":
		var chapters := {&"cronos": &"hour", &"omega": &"door", &"trovao": &"babel"}
		for key: StringName in chapters:
			if chapters[key] in data.get("cleared_chapters", []):
				_echo_order.append(key)
		if _echo_order.is_empty():
			_echo_order.assign(chapters.keys())
		for i in range(_echo_order.size() - 1, 0, -1):
			var j := _rng.randi_range(0, i)
			var actor := _echo_order[i]
			_echo_order[i] = _echo_order[j]
			_echo_order[j] = actor
	if id == &"Gate":
		_opponents = [&"royal", &"headsman"]
		squad = Squad.new()
		squad.setup({"pool": 2, "moves": _catalog.gate_moves})
		for i in _opponents.size():
			var key: StringName = _opponents[i]
			squad.spawn({"id": key, "hp": _catalog.frontier[key].tune.phaseHp[0],
				"from": Vector3(-3.2 if i == 0 else 3.2, 0, -6.5)})
		_intro = 2.2 if data.get("cinematic", data.has("leg")) else 0.0
	elif id == &"Audience":
		_intro = 3.0 if data.get("cinematic", data.has("leg")) else 0.0
	hud.cinematic = _intro > 0.0
	_update_objective()


func _on_step(dt: float) -> void:
	if _step_exit(dt):
		return
	if player.get("hp", 1.0) <= 0.0:
		finish(&"defeat")
		return
	if _intro > 0.0:
		_intro = maxf(0.0, _intro - dt)
		hud.cinematic = _intro > 0.0
		return
	if not _outside.is_empty():
		_step_outside(dt)
		return
	if not _echoes.is_empty():
		_step_echoes(dt)
	if squad != null:
		squad.player = player
		squad.step(dt)
		for event in squad.drain_feedback():
			emit_feedback(event.kind, event.data)


func on_boss_effect(kind: StringName, data: Dictionary) -> void:
	if is_finished() or _outro >= 0.0 or _intro > 0.0 or data.get("boss") != boss_id:
		return
	if id == &"Judgement" and kind == &"judge_echo":
		_spawn_echo(data.get("mirror", false))
	elif id == &"Audience" and kind == &"sirius_throw" and _outside.is_empty():
		_outside = {"stage": &"fly", "age": 0.0, "from": player.get("position", Vector3.ZERO),
			"grip": 0, "index": 0, "wait": .7, "beat": -1.0}
		hud.cinematic = true
		emit_feedback(&"sirius_outside", {"stage": &"fly"})


func _spawn_echo(mirror: bool) -> void:
	var key := StringName(player.get("id", "")) if mirror else _echo_order[_echo_index % _echo_order.size()]
	if not mirror:
		_echo_index += 1
	var spec: Dictionary = _catalog.frontier[boss_id].tune.echo
	var center: Vector3 = player.get("position", Vector3.ZERO)
	var lead := float(spec.lead) + (.1 if mirror else 0.0)
	var side := -1.0 if _rng.randf() < .5 else 1.0
	if key == &"trovao" and not mirror:
		var velocity: Vector3 = player.get("velocity", Vector3.ZERO)
		for i in 3:
			var point := center + (velocity * .3 if i == 0 else Vector3(_rng.randf_range(-3.5, 3.5), 0, _rng.randf_range(-3.5, 3.5)))
			_echoes.append({"position": point, "age": 0.0, "lead": lead + i * .12, "reach": 1.7, "damage": spec.bolt, "bolt": true})
		emit_feedback(&"judge_echo_spawned", {"actor": key, "position": center + Vector3(side * 2.4, 0, -3.0), "lead": lead})
		return
	var point := center + Vector3(side * 2.4, 0, .6 if mirror else -1.6)
	_echoes.append({"position": point, "age": 0.0, "lead": lead, "reach": spec.reach,
		"damage": spec.self if mirror else spec.hit, "bolt": false})
	emit_feedback(&"judge_echo_spawned", {"actor": key, "position": point, "lead": lead, "mirror": mirror})


func _step_echoes(dt: float) -> void:
	var point: Vector3 = player.get("position", Vector3.ZERO)
	for echo in _echoes:
		var before: float = echo.age
		echo.age += dt
		var delta := point - Vector3(echo.position)
		delta.y = 0.0
		if not echo.bolt and echo.age > echo.lead - .55 and echo.age < echo.lead - .2 and delta.length() > 2.2:
			echo.position += delta * minf(1.0, 7.0 * dt)
		if before >= echo.lead or echo.age < echo.lead or delta.length() >= echo.reach:
			continue
		var hit := {"dmg": echo.damage, "kind": &"r" if echo.bolt else &"p", "src": echo.position, "heavy": true, "fin": true}
		var result: StringName = hero_receiver.call(StringName(player.get("id", "")), hit) if hero_receiver.is_valid() else &"hit"
		if result == &"perfect" and not echo.bolt:
			echo.lead = echo.age - .6
			var spec: Dictionary = _catalog.frontier[boss_id].tune.echo
			if boss_receiver.is_valid():
				boss_receiver.call(spec.dmg, spec.posture, {"quiet": true})
			emit_feedback(&"judge_echo_parried", {"damage": spec.dmg, "posture": spec.posture})
		elif result == &"hit" and not hero_receiver.is_valid() and player.has("hp"):
			player.hp = maxf(0.0, player.hp - echo.damage * _catalog.damage_multiplier)
	_echoes = _echoes.filter(func(echo: Dictionary) -> bool: return echo.age < echo.lead + .9)


func _step_outside(dt: float) -> void:
	var rules: Dictionary = _catalog.frontier[boss_id].tune.throw
	_outside.age += dt
	var dir := Vector3.RIGHT
	if _outside.stage == &"fly":
		var u := clampf((_outside.age - .25) / 1.0, 0.0, 1.0)
		var window := dir * 15.1
		player.position = Vector3(_outside.from).lerp(window, u / .7) if u < .7 else window.lerp(dir * 16.8, (u - .7) / .3)
		player.altitude = sin(u / .7 * PI * .5) * 2.2 if u < .7 else lerpf(2.2, -1.0, (u - .7) / .3)
		if _outside.age >= .95 and not _outside.get("glass", false):
			_outside.glass = true
			emit_feedback(&"window_broken")
		if _outside.age > 1.35:
			_outside.stage = &"hang"
			_outside_damage(rules.dmg)
			emit_feedback(&"sirius_outside", {"stage": &"hang"})
		return
	var grip: int = _outside.grip
	var u := smoothstep(0.0, 1.0, clampf(_outside.age * 2.4, 0.0, 1.0)) if _outside.stage == &"climb" else 0.0
	var ledge: Vector2 = LEDGES[grip].lerp(LEDGES[mini(grip + 1, LEDGES.size() - 1)], u)
	_outside.swing = lerpf(_outside.get("swing", 0.0), _outside.get("swing_target", 0.0), 1.0 - exp(-9.0 * dt))
	player.position = dir * 16.4 + Vector3.BACK * (ledge.y + _outside.swing)
	player.altitude = 40.0 + ledge.x - .25 + sin(u * PI) * .3
	if _outside.stage == &"climb":
		if u >= 1.0:
			_outside.grip += 1
			_outside.swing_target = 0.0
			if _outside.grip >= LEDGES.size() - 1:
				player.position = dir * 10.5
				player.altitude = 0.0
				_outside.clear()
				hud.cinematic = false
				emit_feedback(&"sirius_outside", {"stage": &"return", "invulnerability": 1.6, "boss_wait": 1.1, "boss_position": dir * 4.0})
			else:
				_outside.stage = &"hang"
		return
	if _outside.beat < 0.0:
		_outside.wait -= dt
		if _outside.wait <= 0.0:
			_outside.beat = 0.0
			emit_feedback(&"climb_prompt", {"input": CLIMB[_outside.index]})
			if CLIMB[_outside.index] == &"dodge":
				emit_feedback(&"window_laser_aimed", {"position": player.position, "altitude": player.altitude})
	else:
		_outside.beat += dt
		if _outside.beat > _beat_duration() * 1.12:
			_resolve_climb(false)


func _beat_duration() -> float:
	return 1.25 if CLIMB[_outside.index] == &"dodge" else 1.4


func climb_input(action: StringName) -> bool:
	if _outside.is_empty() or _outside.stage != &"hang" or _outside.beat <= .12 or action not in CLIMB:
		return false
	var good: bool = action == CLIMB[_outside.index] and _outside.beat >= _beat_duration() * .74
	_resolve_climb(good)
	return good


func _resolve_climb(good: bool) -> void:
	var laser: bool = CLIMB[_outside.index] == &"dodge"
	var rules: Dictionary = _catalog.frontier[boss_id].tune.throw
	_outside.beat = -1.0
	_outside.wait = .35
	if laser or good:
		_outside.index = mini(_outside.index + 1, CLIMB.size() - 1)
	if not good:
		_outside_damage(rules.laser if laser else rules.slip)
	elif laser:
		_outside.swing_target = 1.6
	elif not laser:
		_outside.stage = &"climb"
		_outside.age = 0.0
	emit_feedback(&"climb_result", {"success": good, "laser": laser})


func _outside_damage(amount: float) -> void:
	if player.has("hp"):
		player.hp = maxf(1.0, player.hp - amount * _catalog.damage_multiplier)


func fall_from_bridge(safe_position: Vector3) -> bool:
	if id != &"Judgement" or is_finished() or _outro >= 0.0:
		return false
	var damage: float = _catalog.frontier[boss_id].tune.fall * _catalog.damage_multiplier
	if player.has("hp"):
		player.hp = maxf(0.0, player.hp - damage)
	player.position = safe_position
	emit_feedback(&"bridge_fall", {"damage": damage, "position": safe_position})
	return true


func on_phase(index: int) -> void:
	if is_finished() or _outro >= 0.0 or index <= phase:
		return
	super.on_phase(index)
	if id == &"Judgement":
		emit_feedback(&"bridge_collapse", {"phase": phase})
	_update_objective()


func on_kill(target: StringName, details := {}) -> void:
	if is_finished() or _outro >= 0.0 or _intro > 0.0 or not _outside.is_empty():
		return
	match id:
		&"Gate":
			var slot: int = _opponents.find(target)
			if slot < 0 or squad.members[slot].hp <= 0.0:
				return
			squad.strike(slot, squad.members[slot].hp, squad.members[slot].position, true, true)
			_update_objective()
			if squad.live_count() == 0:
				_begin_exit(6.4, _next(&"sirius", &"throne", &"Audience", "Tentar de novo a partir da sala do trono"))
		&"Judgement":
			if target != boss_id:
				return
			_begin_exit(10.0, _next(&"royal", &"gate", &"Gate", "Tentar de novo a partir do portão"))
		&"Audience":
			if target != boss_id:
				return
			emit_feedback(&"redeemed", {"actor": &"siriusfree"})
			_begin_exit(19.0)
		_:
			return
	super.on_kill(target, details)


func _next(boss: StringName, arena: StringName, task: StringName, retry: String) -> Dictionary:
	return {} if context.get("mode") == &"duel" else {"boss": boss, "arena": arena, "task": task, "retry": retry}


func _update_objective() -> void:
	var labels: Array = _catalog.frontier[boss_id].get("phases", [])
	set_objective(&"frontier", {"phase": phase, "label": labels[phase][0] if phase >= 0 and phase < labels.size() else "",
		"remaining": squad.live_count() if squad != null else 1})
