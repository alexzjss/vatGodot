extends "task_base.gd"

var boss := {}
var player := {}
var next_leg := {}
var _boss_id: StringName
var _orbs: Array[Dictionary] = []
var _unseen := 0.0
var _next_stalk := 8.0
var _end := -1.0
var _hidden := false
var _rng := RandomNumberGenerator.new()


func setup(data: Dictionary = {}) -> void:
	super.setup(data)
	boss = {}
	player = {}
	next_leg = {}
	_boss_id = StringName(data.get("boss", &"voidwolf"))
	_orbs.clear()
	_unseen = 0.0
	_next_stalk = 8.0
	_end = -1.0
	_hidden = false
	_rng.seed = int(data.get("seed", 0))
	_stage(&"intro")
	emit_feedback(&"set_walked", {"id": &"pro_star"})


func _on_step(dt: float) -> void:
	if elapsed < 2.2:
		return
	if objectives.meet.stage == &"intro":
		_stage(&"fight")
		emit_feedback(&"duel_start", {"boss_wait": 0.8})
	_step_orbs(dt)
	if _end >= 0.0:
		_end += dt
		if _end > 3.2:
			next_leg = context.get("to", {}).duplicate(true)
			if not next_leg.is_empty():
				next_leg.walked = true
				emit_feedback(&"shift", next_leg)
			finish(&"exit")
		return
	if _boss_id == &"redfury":
		_next_stalk -= dt
		_unseen = maxf(0.0, _unseen - dt)
		var state: StringName = boss.get("state", &"idle")
		if _next_stalk < 0.0 and state == &"idle":
			_next_stalk = _rng.randf_range(9.0, 13.0)
			_unseen = 2.4
			emit_feedback(&"queue_attack", {"id": &"stalk", "wait": 1.8})
		var hide: bool = _unseen > 0.0 and (state == &"idle" or (state == &"attack" and boss.get("attack") == &"stalk"))
		if hide != _hidden:
			_hidden = hide
			emit_feedback(&"cloak", {"enabled": _hidden})


func fire_orb(from: Vector3) -> bool:
	if _boss_id != &"voidwolf" or objectives.meet.stage != &"fight" or is_finished():
		return false
	var target: Vector3 = player.get("position", Vector3.ZERO)
	target.y = 1.2
	_add_orb(from, (target - from).normalized(), false)
	return true


func stalk() -> void:
	if _boss_id == &"redfury" and objectives.meet.stage == &"fight" and not is_finished():
		_unseen = 0.72


func _add_orb(at: Vector3, direction: Vector3, child: bool) -> void:
	_orbs.append({"position": at, "velocity": direction * 8.5, "child": child, "age": 0.0,
		"radius": 0.16 if child else 0.216})


func _step_orbs(dt: float) -> void:
	var at: Vector3 = player.get("position", Vector3.ZERO)
	at.y = 1.1
	for i in range(_orbs.size() - 1, -1, -1):
		var orb := _orbs[i]
		orb.age += dt
		if not orb.child and orb.age >= 0.32:
			var forward: Vector3 = orb.velocity.normalized()
			var side := Vector3(-forward.z, 0.0, forward.x).normalized()
			_orbs.remove_at(i)
			for skew: Vector3 in [side, Vector3.UP, -side]:
				_add_orb(orb.position, (forward + skew * 0.8).normalized(), true)
			continue
		if orb.child and orb.age > 0.12 and orb.age < 1.6:
			var want: Vector3 = (at - orb.position).normalized() * 8.5
			orb.velocity = lerp(orb.velocity, want, dt * 3.2).normalized() * 8.5
		orb.position += orb.velocity * dt
		if orb.age > 3.2 or orb.position.y < 0.0:
			_orbs.remove_at(i)
		elif _end < 0.0 and not player.get("dodging", false) and at.distance_to(orb.position) < orb.radius + 0.55:
			emit_feedback(&"orb_hit", {"damage": 6 if orb.child else 10, "position": orb.position})
			_orbs.remove_at(i)


func on_kill(target: StringName, details := {}) -> void:
	super.on_kill(target, details)
	if target == _boss_id and not is_finished() and _end < 0.0:
		_end = 0.0
		if _hidden:
			emit_feedback(&"cloak", {"enabled": false})
		_hidden = false
		_stage(&"won")


func _stage(value: StringName) -> void:
	hud.cinematic = value == &"intro"
	set_objective(&"meet", {"stage": value})


func get_state() -> Dictionary:
	return super.get_state().merged({"orbs": _orbs.duplicate(true), "hidden": _hidden})
