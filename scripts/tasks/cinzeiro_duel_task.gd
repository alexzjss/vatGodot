extends "task_base.gd"

var boss := {}
var player := {}
var stage := &"off"
var beam_at := Vector3.ZERO
var beam := 0.0
var _entrance := 0.0
var _age := 0.0
var _cool := 0.0
var _poke := 0.0
var _flute := false
var _cue := false
var _shown := false
var _reveal := 0.0
var _progress := 0.0


func setup(data: Dictionary = {}) -> void:
	super.setup(data)
	boss = {}
	player = {}
	stage = &"off"
	beam_at = Vector3.ZERO
	beam = 0.0
	_entrance = 0.0 if phase > 0 else (3.1 if was_walked(&"cinzeiro_caverna") else 12.4)
	_age = 0.0
	_cool = 0.0
	_poke = 0.0
	_flute = false
	_cue = false
	_shown = false
	_reveal = 0.0
	_progress = 0.0
	_objective()


func _on_step(dt: float) -> void:
	if _entrance > 0.0:
		_entrance = maxf(0.0, _entrance - dt)
		if _entrance <= 0.0:
			emit_feedback(&"set_walked", {"id": &"cinzeiro_caverna"})
			emit_feedback(&"duel_start")
		_objective()
		return
	_reveal = maxf(0.0, _reveal - dt)
	var attack_age: float = boss.get("age", 0.0)
	if not _playing() or attack_age < 0.6:
		_cue = false
	elif not _cue:
		_cue = true
		summon()
	if _flute and (not _playing() or attack_age > 4.3):
		_flute = false
		if not _playing() and stage == &"emerge" and _age < 2.4:
			_set_stage(&"sink")
	var at: Vector3 = player.get("position", Vector3.ZERO)
	at.y = 0.0
	_age += dt
	match stage:
		&"emerge":
			_progress = clampf(_age / 3.6, 0.0, 1.0) * 0.4
			if _age >= 3.6:
				beam_at = at + Vector3.FORWARD * 7.0
				_set_stage(&"beam")
		&"beam":
			_progress = 0.4 + clampf(_age / 3.4, 0.0, 1.0) * 0.6
			var power := smoothstep(2.35, 2.5, _age) * (1.0 - smoothstep(4.1, 4.4, _age))
			beam = lerpf(beam, power, 1.0 - exp(-9.0 * dt))
			beam_at = beam_at.move_toward(at, (6.5 if beam > 0.1 else 16.0) * dt)
			if beam > 0.4:
				_cool -= dt
				if _cool <= 0.0 and not player.get("invulnerable", false) and at.distance_to(beam_at) < 1.7:
					_cool = 0.55
					emit_feedback(&"beam_hit", {"damage": 14, "heavy": true, "position": beam_at})
			if _age >= 4.9:
				_set_stage(&"sink")
		&"sink":
			_progress = 1.0 - clampf(_age / 2.4, 0.0, 1.0)
			if _age >= 2.4:
				_set_stage(&"off")
	_objective()


func summon() -> bool:
	if _entrance > 0.0 or stage != &"off" or is_finished():
		return false
	_flute = true
	_poke = 0.0
	_progress = 0.0
	_set_stage(&"emerge")
	if not _shown:
		_shown = true
		_reveal = 3.6
		emit_feedback(&"invulnerability", {"duration": 3.8})
	return true


func on_damage(target: StringName, amount: float, details := {}) -> void:
	super.on_damage(target, amount, details)
	if is_finished() or target != &"trovao2" or amount <= 0.0 or not _flute or not _playing():
		return
	_poke += amount
	if _poke >= 130.0 or details.get("heavy", false):
		_flute = false
		_set_stage(&"sink")
		emit_feedback(&"flute_interrupted", {"recoil": 5.0, "hitstop": 0.07})


func on_kill(target: StringName, details := {}) -> void:
	super.on_kill(target, details)
	if target == &"trovao2" and not is_finished():
		_flute = false
		_set_stage(&"off")
		_progress = 0.0
		_reveal = 0.0
		_objective()
		finish(&"exit")


func _playing() -> bool:
	return boss.get("state") == &"attack" and boss.get("attack") == &"flauta"


func _set_stage(next: StringName) -> void:
	stage = next
	_age = 0.0
	if next != &"beam":
		beam = 0.0
	emit_feedback(&"beast_stage", {"stage": stage})


func _objective() -> void:
	hud.cinematic = _entrance > 0.0 or _reveal > 0.0
	set_objective(&"beast", {"label": "Flauta Oceano Cinza", "stage": stage, "progress": _progress,
		"beam": beam, "point": beam_at, "radius": 1.7})
