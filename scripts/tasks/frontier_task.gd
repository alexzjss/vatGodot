extends "side_encounter.gd"

const PATH := "res://assets/data/coliseum.json"
const Squad := preload("squad_controller.gd")

var squad: Squad
var _catalog := {}
var _intro := 0.0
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
	if squad != null:
		squad.player = player
		squad.step(dt)
		for event in squad.drain_feedback():
			emit_feedback(event.kind, event.data)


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
	if is_finished() or _outro >= 0.0 or _intro > 0.0:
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
