extends "task_base.gd"

const FILL := {&"held": 1.0 / 95.0, &"free": 1.0 / 58.0, &"chant": 1.0 / 16.0}
const HELPLESS := [&"broken", &"exec", &"execDown", &"stagger", &"crumple", &"air",
	&"blown", &"wall", &"down", &"held", &"clash", &"rush", &"recoil", &"phase", &"yield"]

var boss := {}
var player := {}
var progress := 0.0
var next_leg := {}
var salazar_hp := 1300.0
var _since := 0.0
var _book := 3.0
var _poke := 0.0
var _was_chanting := false
var _salazar_down := 0.0
var _canto := 0.0
var _salazar_poke := 0.0
var _sing := 8.0
var _salazar_wait := 4.5
var _rng := RandomNumberGenerator.new()


func setup(data: Dictionary = {}) -> void:
	super.setup(data)
	boss = {}
	player = {}
	next_leg = {}
	progress = clampf(data.get("k", 0.0), 0.0, 0.55) if id == &"Below" else 0.0
	if id == &"Below":
		phase = int(data.get("phase", phase))
		if data.has("hp"):
			boss.hp = data.hp
	salazar_hp = 1300.0
	_since = 0.0
	_book = 3.0
	_poke = 0.0
	_was_chanting = false
	_salazar_down = 0.0
	_canto = 0.0
	_salazar_poke = 0.0
	_sing = 8.0
	_salazar_wait = 4.5
	_rng.seed = int(data.get("seed", 0))
	_objective(&"free" if id == &"Below" else &"held")


func _on_step(dt: float) -> void:
	if id == &"Below":
		hud.cinematic = elapsed <= 2.6
		if not hud.cinematic:
			progress = minf(1.0, progress + dt / 20.0)
		_objective(&"free")
		if progress >= 1.0:
			_leave(&"full")
		return
	_since += dt
	var chanting := _chanting()
	if chanting and not _was_chanting:
		_poke = 0.0
	_was_chanting = chanting
	var st: StringName = boss.get("state", &"idle")
	var mode := &"chant" if chanting else (&"stopped" if st in HELPLESS else (&"free" if _since > 2.5 else &"held"))
	var factor := 1.0 + (1.25 - 1.0) * 0.4
	if not player.get("tsukuyomi", false):
		progress = minf(1.0, progress + dt * FILL.get(mode, 0.0) * factor)
	if phase > 0 and (st == &"idle" or chanting) and not boss.get("cinematic", false):
		_book -= dt
		if _book < 0.0:
			_book = _rng.randf_range(4.5, 7.0) / (1.6 if chanting else 1.0)
			if boss.get("distance", 0.0) > 3.0:
				emit_feedback(&"serpent", {"speed": 11, "damage": 11, "turn": 1.15, "turn_for": 1.2})
	if id == &"Duo" and progress < 1.0:
		_step_salazar(dt, factor)
	_objective(mode)
	if progress >= 1.0:
		_leave(&"full")


func _step_salazar(dt: float, factor: float) -> void:
	if _salazar_down > 0.0:
		_salazar_down -= dt
		if _salazar_down <= 0.0:
			salazar_hp = 650.0
			_salazar_wait = 2.0
			emit_feedback(&"salazar_rise", {"hp": salazar_hp})
		return
	_sing -= dt
	if _canto > 0.0:
		_canto -= dt
		if _canto <= 4.4 and _canto > 0.6:
			progress = minf(1.0, progress + dt * factor / 60.0)
		return
	if boss.get("cinematic", false):
		return
	_salazar_wait -= dt
	if _salazar_wait > 0.0:
		return
	_salazar_wait = _rng.randf_range(2.6, 4.2)
	if player.get("salazar_distance", INF) < 3.4:
		emit_feedback(&"salazar_attack", {"attack": &"repel", "damage": 9, "radius": 3.0, "delay": 0.7})
	elif not _chanting():
		if _sing <= 0.0:
			_sing = 17.0
			_canto = 5.0
			_salazar_poke = 0.0
		else:
			emit_feedback(&"salazar_attack", {"attack": &"raio", "speed": 13, "damage": 9})


func on_damage(target: StringName, amount: float, details := {}) -> void:
	if is_finished() or amount <= 0.0 or id == &"Below":
		return
	super.on_damage(target, amount, details)
	if target == &"salazar" and id == &"Duo" and _salazar_down <= 0.0:
		salazar_hp = maxf(1.0, salazar_hp - amount)
		if _canto <= 4.4 and _canto > 0.6:
			_salazar_poke += amount
			if details.get("heavy", false) or _salazar_poke > 60.0:
				progress = maxf(0.0, progress - 0.04)
				_canto = 0.0
				emit_feedback(&"chant_interrupted", {"target": target})
		if salazar_hp <= 1.0:
			_salazar_down = 12.0
			_canto = 0.0
			emit_feedback(&"salazar_down")
		return
	if target not in [&"ritual", &"omega"]:
		return
	if id == &"Below":
		return
	_since = 0.0
	progress = maxf(0.0, progress - amount / 70000.0)
	if _chanting():
		_poke += amount
		if details.get("heavy", false) or _poke > 40.0:
			progress = maxf(0.0, progress - 0.06)
			boss.state = &"recoil"
			emit_feedback(&"chant_interrupted", {"target": target, "posture": 14})


func on_kill(target: StringName, details := {}) -> void:
	super.on_kill(target, details)
	if target in [&"ritual", &"omega"] and not is_finished():
		_leave(&"beaten")


func fall() -> void:
	if not is_finished() and id != &"Below":
		emit_feedback(&"fall_damage", {"damage": clampf(player.get("hp", 16.0) - 1.0, 0.0, 15.0)})
		_leave(&"fell")


func _leave(kind: StringName) -> void:
	if kind == &"fell":
		next_leg = {"boss": &"ritual", "arena": &"hall", "task": &"Below", "drop": true,
			"hp": boss.get("hp", 0.0), "phase": phase, "k": progress,
			"retry": "Tentar de novo dentro da torre"}
	else:
		next_leg = {"boss": &"azazel", "arena": &"hall", "weak": kind == &"beaten"}
		if id != &"Below":
			next_leg.drop = true
	emit_feedback(&"shift", next_leg)
	finish(&"exit")


func _chanting() -> bool:
	var channel: Vector2 = boss.get("channel", Vector2.ZERO)
	var age: float = boss.get("age", 0.0)
	return boss.get("state", &"idle") == &"attack" and age >= channel.x and age < channel.y


func _objective(mode: StringName) -> void:
	set_objective(&"ritual", {"label": "Ritual", "progress": progress, "state": mode})


func get_state() -> Dictionary:
	return super.get_state().merged({"progress": progress, "salazar_hp": salazar_hp, "next": next_leg.duplicate(true)})
