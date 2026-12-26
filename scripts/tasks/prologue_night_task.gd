extends "task_base.gd"

const INTRO := [[1.0, &"lightning"], [1.3, &"form"], [4.0, &"forge"],
	[5.25, &"draw_sword"], [6.4, &"mizu_reacts"], [8.0, &"duel_start"]]
const REPLAY := [[0.2, &"draw_sword"], [0.9, &"duel_start"]]
const OUTRO := [[0.5, &"lightning"], [1.3, &"shatter"], [3.2, &"restore_arena"],
	[4.6, &"redcloak_arrives"], [5.4, &"musashi_arrives"], [6.4, &"shinkai_reacts"],
	[8.6, &"darken"], [9.6, &"close"]]

var boss := {}
var player := {}
var ekklai := {}
var wolf := false
var chain := {}
var _stage := &"intro"
var _age := 0.0
var _beat := 0
var _cut := 0.0
var _cool := 2.0
var _struck := false
var _dying := -1.0
var _intro: Array
var _rng := RandomNumberGenerator.new()


func setup(data: Dictionary = {}) -> void:
	super.setup(data)
	boss = {}
	player = {}
	ekklai = {"position": Vector3(3.2, 0.0, 2.2), "yaw": PI,
		"removed": phase > 0, "state": &"dead" if phase > 0 else &"move"}
	wolf = false
	chain = {}
	_age = 0.0
	_beat = 0
	_cut = 0.0
	_cool = 2.0
	_struck = false
	_dying = -1.0
	_intro = REPLAY if was_walked(&"pro_night") else INTRO
	_rng.seed = int(data.get("seed", 0))
	_set_stage(&"fight" if phase > 0 else &"intro")
	emit_feedback(&"set_walked", {"id": &"pro_star"})


func _on_step(dt: float) -> void:
	_age += dt
	match _stage:
		&"intro":
			_play(_intro)
			if _beat >= _intro.size():
				emit_feedback(&"set_walked", {"id": &"pro_night"})
				_set_stage(&"fight")
		&"fight":
			_combat(dt)
		&"outro":
			_play(OUTRO)
			if _beat >= OUTRO.size():
				finish(&"exit")


func _play(beats: Array) -> void:
	while _beat < beats.size() and _age >= beats[_beat][0]:
		var event: StringName = beats[_beat][1]
		emit_feedback(event)
		match event:
			&"form":
				emit_feedback(&"dialogue", {"speaker": &"ekklai", "line": "O que é aquilo?"})
			&"mizu_reacts":
				emit_feedback(&"dialogue", {"speaker": &"mizu", "line": "Ele fez uma espada do nada."})
			&"shinkai_reacts":
				emit_feedback(&"dialogue", {"speaker": &"shinkai", "line": "Quem é você?"})
		_beat += 1


func _combat(dt: float) -> void:
	if not chain.is_empty():
		chain.age += dt
		if chain.age > 0.9:
			chain.clear()
	if wolf and (boss.get("state") != &"attack" or boss.get("attack") != &"wolf"):
		morph(false)
	if ekklai.removed:
		return
	if _dying < 0.0 and (phase > 0 or boss.get("state") == &"phase"):
		_dying = 0.0
		ekklai.state = &"dead"
		emit_feedback(&"dialogue", {"speaker": &"shinkai", "line": "Ekklai!"})
	if _dying >= 0.0:
		_dying += dt
		if _dying > 4.4:
			ekklai.removed = true
			emit_feedback(&"story_removed", {"actor": &"ekklai"})
			_update_objective()
		return
	var enemy: Vector3 = boss.get("position", Vector3.ZERO)
	var hero: Vector3 = player.get("position", Vector3.ZERO)
	var at: Vector3 = ekklai.position
	var offset := enemy - at
	offset.y = 0.0
	var distance := offset.length()
	_cool -= dt
	if ekklai.state == &"cut":
		_cut += dt
		if not _struck and _cut > 0.26:
			_struck = true
			if distance < 3.0 and boss.get("hittable", true) and boss.get("hp", 0.0) > boss.get("max_hp", 0.0) * 0.05:
				emit_feedback(&"ally_hit", {"actor": &"ekklai", "target": &"nsblade", "damage": 34, "posture": 1.5})
		if _cut > 0.7:
			ekklai.state = &"move"
			_cool = _rng.randf_range(1.4, 2.8)
	else:
		var heading := atan2(enemy.x - hero.x, enemy.z - hero.z) + 0.7
		var want := enemy - offset.normalized() * 1.9 if _cool < 0.0 else enemy + Vector3(sin(heading), 0.0, cos(heading)) * 3.2
		want.y = 0.0
		var gap := at.distance_to(want)
		if gap > 0.2:
			ekklai.position = at.move_toward(want, minf(5.5 if _cool < 0.0 else 3.6, gap * 4.0) * dt)
			ekklai.position = ekklai.position.limit_length(maxf(0.0, context.get("arena_radius", INF) - 0.6))
		ekklai.yaw = rotate_toward(ekklai.yaw, atan2(offset.x, offset.z), 9.0 * dt)
		if _cool < 0.0 and distance < 2.4 and boss.get("hittable", true):
			ekklai.state = &"cut"
			_cut = 0.0
			_struck = false


func throw_chain() -> void:
	if _stage == &"fight" and not is_finished():
		var at: Vector3 = player.get("position", Vector3.ZERO)
		chain = {"age": 0.0, "target": Vector3(at.x, 1.1, at.z)}
		emit_feedback(&"flame_chain", chain)


func morph(enabled: bool) -> void:
	if enabled != wolf and _stage == &"fight" and not is_finished():
		wolf = enabled
		emit_feedback(&"wolf_form", {"enabled": wolf})


func on_kill(target: StringName, details := {}) -> void:
	super.on_kill(target, details)
	if target == &"nsblade" and _stage == &"fight" and not is_finished():
		morph(false)
		chain.clear()
		_set_stage(&"outro")


func _set_stage(value: StringName) -> void:
	_stage = value
	_age = 0.0
	_beat = 0
	hud.cinematic = value != &"fight"
	_update_objective()


func _update_objective() -> void:
	set_objective(&"night", {"stage": _stage, "ally_removed": ekklai.removed})


func get_state() -> Dictionary:
	return super.get_state().merged({"ally": ekklai.duplicate(true), "chain": chain.duplicate(true), "wolf": wolf})
