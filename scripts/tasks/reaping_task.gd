extends "task_base.gd"

var player := {}
var boss := {}
var next_leg := {}
var stage := &"intro"
var loudness := 0.0
var _age := 0.0
var _listening := false
var _ripple := 0.0


func setup(data: Dictionary = {}) -> void:
	super.setup(data)
	player = {}
	boss = {"position": Vector3(0, 0, -3.6), "altitude": 11.5,
		"hp": float(data.get("max_hp", 8600.0)) * (0.8 if data.get("weak", false) else 1.0)}
	next_leg = {}
	stage = &"intro"
	loudness = 0.0
	_age = 0.0
	_listening = false
	_ripple = 0.0
	hud.cinematic = true
	_objective()


func _on_step(dt: float) -> void:
	var before := _age
	_age += dt
	match stage:
		&"intro":
			boss.altitude = 11.5 * (1.0 - smoothstep(0.9, 3.5, _age))
			if before < 3.5 and _age >= 3.5:
				var line := "Não temam o ceifador, cordeirinhos."
				if context.get("weak", false):
					line = "Faltava tão pouco para abrir a porta... não importa. " + line
				emit_feedback(&"dialogue", {"who": "Azazel", "line": line})
			if before < 3.9 and _age >= 3.9:
				emit_feedback(&"bow")
			if _age >= 7.0:
				stage = &"fight"
				hud.cinematic = false
				emit_feedback(&"fight_start", {"boss_wait": 0.9})
		&"fight":
			_noise(dt)
		&"ruin":
			if before < 1.7 and _age >= 1.7:
				emit_feedback(&"dialogue", {"who": "Azazel", "line": "Então ninguém sai desta torre."})
			if before < 3.6 and _age >= 3.6:
				emit_feedback(&"tower_collapse")
			if before < 6.6 and _age >= 6.6:
				emit_feedback(&"darken")
			if _age > 7.4:
				next_leg = {"boss": &"azazel", "arena": &"descent", "task": &"Escape",
					"retry": "Tentar de novo a partir da fuga"}
				emit_feedback(&"shift", next_leg)
				finish(&"exit")
	_objective()


func _noise(dt: float) -> void:
	var state: StringName = player.get("state", &"move")
	var velocity: Vector3 = player.get("velocity", Vector3.ZERO)
	var noisy := state != &"choked" and (state not in [&"move", &"parry", &"hurt", &"fall"]
		or (state == &"move" and Vector2(velocity.x, velocity.z).length() > 1.1))
	loudness = lerpf(loudness, 1.0 if noisy else 0.0, 1.0 - exp(-(26.0 if noisy else 5.5) * dt))
	var ears: bool = (boss.get("state") == &"attack" and boss.get("listen", false)) or boss.get("vein", false)
	if ears and not _listening:
		emit_feedback(&"hint", {"line": "Ele está ouvindo. Fique parado"})
	_listening = ears
	if ears and loudness > 0.3:
		_ripple -= dt
		if _ripple < 0.0:
			_ripple = 0.24
			emit_feedback(&"noise", {"position": player.get("position", Vector3.ZERO)})


func on_kill(target: StringName, details := {}) -> void:
	if stage != &"fight" or is_finished() or target != &"azazel":
		return
	super.on_kill(target, details)
	stage = &"ruin"
	_age = 0.0
	hud.cinematic = true
	_objective()


func _objective() -> void:
	set_objective(&"noise", {"label": "Ruído", "progress": loudness,
		"state": &"heard" if loudness > 0.3 else &"quiet", "stage": stage})
