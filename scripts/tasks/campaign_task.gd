extends "task_base.gd"

const Squad := preload("squad_controller.gd")
const Shift := preload("encounter_shift.gd")

var player := {}
var boss := {}
var squad: Squad
var next_leg := {}
var transition := {}
var civilians: Array[Dictionary] = []
var _definition := {}
var _wave := -1
var _remaining := 0
var _gap := 0.0
var _outro := -1.0
var _prey := {}
var _calm := 0.0
var _intro_age := -1.0
var _ambient_age := 0.0
var _cough := false
var _rng := RandomNumberGenerator.new()


static func supports(definition: Dictionary) -> bool:
	match definition.get("archetype"):
		"waves":
			return not definition.get("waves", []).is_empty()
		"duel_phases":
			return definition.has("intro") and definition.has("victory")
	return false


func configure(definition: Dictionary) -> void:
	_definition = definition.duplicate(true)


func setup(data: Dictionary = {}) -> void:
	super.setup(data)
	player = data.get("player", {}).duplicate(true)
	boss = {}
	next_leg = {}
	transition = {}
	civilians.clear()
	_wave = -1
	_remaining = 0
	_gap = 0.0
	_outro = -1.0
	_intro_age = -1.0
	_ambient_age = float(_definition.get("ambient", {}).get("first", 0.0))
	_cough = false
	_prey.clear()
	_rng.seed = int(data.get("seed", 0))
	squad = null
	if not supports(_definition):
		finish(&"invalid")
		return
	_setup_intro(data)
	if _definition.archetype == &"duel_phases":
		var labels: Array = _definition.get("phases", [])
		set_objective(&"duel", {"boss": _definition.boss, "phase": phase, "phases": labels.size(), "state": &"intro" if hud.cinematic else &"fight"})
		var opponent := StringName(_definition.get("story_opponent", ""))
		if opponent != &"" and opponent in data.get("team", []) and opponent != StringName(player.get("id", "")):
			emit_feedback(&"story_opponent", {"actor": opponent, "available": false})
		return
	squad = Squad.new()
	squad.setup({"pool": _definition.pool, "moves": _definition.moves,
		"seed": _rng.seed, "radius": data.get("radius", 40.0)})
	if _definition.has("citizens"):
		_calm = _definition.tune.calm
		var config: Dictionary = _definition.citizens
		for row: Array in config.places:
			civilians.append({"position": Vector3(row[0], 0, row[1]), "yaw": row[2],
				"velocity": Vector3.ZERO, "state": &"held", "age": 0.0, "waypoint": 0,
				"pace": _rng.randf_range(config.pace[0], config.pace[1])})
	_begin_wave()
	_update_objectives()


func _on_step(dt: float) -> void:
	if _outro >= 0.0:
		_step_outro(dt)
		return
	if player.get("hp", 1.0) <= 0.0:
		finish(&"defeat")
		return
	if _intro_age >= 0.0:
		_step_intro(dt)
		return
	if _definition.archetype == &"duel_phases":
		_step_duel(dt)
		return
	if id == &"Square" and elapsed - dt <= 2.8 and elapsed > 2.8:
		emit_feedback(&"dialogue", {"line": "Cidadãos. Ajoelhem-se e sejam contados."})
	squad.player = player
	squad.step(dt)
	_forward_squad()
	_clamp_members()
	if _wave + 1 < _definition.waves.size():
		var following: Dictionary = _definition.waves[_wave + 1]
		if _remaining == 0 and squad.live_count() <= int(following.get("starts_at_live", -1)):
			_begin_wave()
	_reinforce(dt)
	if not civilians.is_empty():
		_step_civilians(dt)
		if is_finished():
			_update_objectives()
			return
	if _remaining == 0 and _cleared():
		if _wave + 1 < _definition.waves.size():
			_begin_wave()
		else:
			for civilian: Dictionary in civilians:
				if civilian.state == &"held":
					_escape(civilian)
			if civilians.all(func(c: Dictionary) -> bool: return c.state in [&"lost", &"safe"]):
				_outro = 0.0
				hud.cinematic = true
	_update_objectives()


func strike(slot: int, amount: float, from: Vector3, heavy := false, quiet := false) -> float:
	if is_finished() or _outro >= 0.0 or _intro_age >= 0.0 or squad == null:
		return 0.0
	var damage := squad.strike(slot, amount, from, heavy, quiet)
	if damage > 0.0 and _prey.get("slot", -1) == slot:
		_release_prey(true)
	_forward_squad()
	return damage


func _begin_wave() -> void:
	_wave += 1
	var wave: Dictionary = _definition.waves[_wave]
	_remaining = int(wave.count)
	_gap = float(wave.get("first_gap", 0.0))
	for row: Array in wave.initial:
		var point := Vector3(row[0], 0, row[1])
		_spawn(point, point, row[2])
	on_phase(_wave)
	emit_feedback(&"wave", {"index": _wave})
	_forward_squad()


func _reinforce(dt: float) -> void:
	var wave: Dictionary = _definition.waves[_wave]
	if _remaining == 0 or squad.live_count() >= int(wave.get("active_limit", 0)):
		return
	_gap -= dt
	if _gap >= 0.0:
		return
	var entry: Dictionary = _definition.entry
	if entry.get("pattern") == &"lanes":
		var lane: int = (int(wave.count) - _remaining) % entry.points.size()
		var entrance := _vec(entry.points[lane])
		var goal := _vec(entry.goals[lane])
		entrance.x += _jitter(entry, "from_jitter_x")
		goal.x += _jitter(entry, "goal_jitter_x")
		goal.z += _jitter(entry, "goal_jitter_z")
		if _spawn(entrance, goal):
			_gap = float(wave.gap)
		_forward_squad()
		return
	var origin: Vector3 = player.get("position", Vector3.ZERO)
	var points: Array[Vector3] = []
	for row: Array in entry.points:
		points.append(_vec(row))
	points.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return a.distance_squared_to(origin) > b.distance_squared_to(origin))
	var choice := _rng.randi_range(0, int(entry.furthest) - 1)
	if entry.has("furthest_weight"):
		choice = 0 if _rng.randf() < entry.furthest_weight else 1
	var from: Vector3 = points[choice]
	var to: Vector3
	if entry.has("goal_radius"):
		to = from.normalized() * float(entry.goal_radius)
	else:
		to = Vector3(clampf(from.x, -entry.x_limit, entry.x_limit), 0, from.z * entry.z_scale)
	if _spawn(from, to):
		_gap = float(wave.gap)
	_forward_squad()


func _jitter(entry: Dictionary, key: String) -> float:
	if not entry.has(key):
		return 0.0
	var extent: float = entry[key]
	return _rng.randf_range(-extent, extent)


func _spawn(from: Vector3, to: Vector3, yaw := 0.0) -> bool:
	var slot := squad.spawn({"id": _definition.boss, "hp": _definition.tune.phaseHp[0],
		"shield": not String(_definition.get("shield", "")).is_empty(), "from": from, "to": to,
		"tune": _definition.tune})
	if slot < 0:
		return false
	if from == to:
		squad.members[slot].yaw = yaw
	_remaining -= 1
	return true


func _clamp_members() -> void:
	if not _definition.has("bounds"):
		return
	var bounds: Array = _definition.bounds
	for member: Dictionary in squad.members:
		if member.state == &"enter" and member.position.z > _definition.get("passing_z", INF):
			continue
		if member.state not in [&"out", &"dying", &"blown", &"yield"]:
			member.position.x = clampf(member.position.x, -bounds[0], bounds[0])
			member.position.z = clampf(member.position.z, -bounds[1], bounds[1])


func _cleared() -> bool:
	return squad.members.all(func(m: Dictionary) -> bool: return m.state in [&"out", &"dying"])


func _forward_squad() -> void:
	for event: Dictionary in squad.drain_feedback():
		if event.kind == &"kill":
			_gap = maxf(_gap, _definition.waves[_wave].get("down_gap", 0.0))
			var from: Vector3 = squad.members[event.data.details.slot].position
			var candidates := _held()
			candidates = candidates.filter(func(c: int) -> bool: return c != _prey.get("civilian", -1))
			if not candidates.is_empty():
				_escape(civilians[_nearest(candidates, from)])
		emit_feedback(event.kind, event.data)


func _step_civilians(dt: float) -> void:
	var config: Dictionary = _definition.citizens
	for civilian: Dictionary in civilians:
		if civilian.state != &"run":
			continue
		civilian.age += dt
		if civilian.age <= config.delay:
			continue
		var delta := _vec(config.route[civilian.waypoint]) - Vector3(civilian.position)
		civilian.velocity = civilian.velocity.lerp(delta.normalized() * float(config.speed * civilian.pace), 1.0 - exp(-6.0 * dt))
		if delta.length() < config.arrival:
			civilian.waypoint += 1
			if civilian.waypoint >= config.route.size():
				civilian.state = &"safe"
				emit_feedback(&"civilian_safe", {"position": civilian.position})
				continue
		civilian.position += civilian.velocity * dt
	if _prey.is_empty():
		_assign_hunt(dt)
	else:
		_step_hunt(dt, config)


func _assign_hunt(dt: float) -> void:
	_calm -= dt
	if _calm >= 0.0 or squad.live_count() <= 1:
		return
	var candidates := _held()
	if candidates.is_empty():
		return
	var position: Vector3 = player.get("position", Vector3.ZERO)
	var hunter := {}
	var distance := -1.0
	for member: Dictionary in squad.members:
		if member.slot == 0 or member.slot == squad.token or member.state != &"idle":
			continue
		var next_distance := position.distance_squared_to(member.position)
		if next_distance > distance:
			hunter = member
			distance = next_distance
	if not hunter.is_empty():
		_prey = {"civilian": _nearest(candidates, hunter.position), "slot": hunter.slot, "age": -1.0}
		hunter.state = &"hunt"
		emit_feedback(&"civilian_targeted", {"slot": hunter.slot, "civilian": _prey.civilian})


func _step_hunt(dt: float, config: Dictionary) -> void:
	var hunter := squad.members[_prey.slot]
	var civilian := civilians[_prey.civilian]
	if hunter.state != &"hunt":
		_release_prey(false)
		return
	var delta := Vector3(civilian.position) - Vector3(hunter.position)
	hunter.yaw = move_toward(float(hunter.yaw), float(hunter.yaw)
		+ wrapf(atan2(delta.x, delta.z) - hunter.yaw, -PI, PI), dt * 8.0)
	if _prey.age < 0.0:
		if delta.length() > config.hunt_reach:
			hunter.position += delta.normalized() * float(config.hunt_speed) * dt
		else:
			_prey.age = 0.0
		return
	_prey.age += dt
	if _prey.age > _definition.tune.threat + config.hunt_recover:
		civilian.state = &"lost"
		emit_feedback(&"civilian_lost", {"position": civilian.position})
		_release_prey(false)
		if civilians.all(func(c: Dictionary) -> bool: return c.state == &"lost"):
			finish(&"defeat")


func _release_prey(saved: bool) -> void:
	var hunter := squad.members[_prey.slot]
	if hunter.state == &"hunt":
		hunter.state = &"crumple"
		hunter.age = 0.0
		hunter.velocity = Vector3.ZERO
	if saved:
		_escape(civilians[_prey.civilian])
	_prey.clear()
	_calm = _definition.tune.calm


func _escape(civilian: Dictionary) -> void:
	civilian.state = &"run"
	civilian.age = 0.0
	emit_feedback(&"civilian_released", {"position": civilian.position})


func _held() -> Array[int]:
	var options: Array[int] = []
	for i in civilians.size():
		if civilians[i].state == &"held":
			options.append(i)
	return options


func _nearest(options: Array[int], position: Vector3) -> int:
	var closest := options[0]
	for i in options:
		if position.distance_squared_to(civilians[i].position) < position.distance_squared_to(civilians[closest].position):
			closest = i
	return closest


func _step_outro(dt: float) -> void:
	var before := _outro
	_outro += dt
	_play_cues(_definition.outro, before, _outro)
	if _definition.has("eye_fade"):
		hud.sickness = 1.0 - smoothstep(_definition.eye_fade[0], _definition.eye_fade[1], _outro)
	if _outro > _definition.victory.delay:
		var next: Variant = _definition.victory.next
		if _definition.has("next_mode") and not _has_leg(context) and context.get("mode") != _definition.next_mode:
			next = null
		next_leg = _runtime_leg(next) if next is Dictionary else {}
		if not civilians.is_empty():
			next_leg.lost = civilians.map(func(c: Dictionary) -> bool: return c.state == &"lost")
		if not next_leg.is_empty():
			transition = Shift.new().shift(context.merged({"player": player}, true), next_leg)
			emit_feedback(&"shift", next_leg)
		finish(&"exit")


func _setup_intro(data: Dictionary) -> void:
	var intro: Dictionary = _definition.get("intro", {})
	hud.cinematic = not intro.is_empty() and (not intro.get("on_leg", false) or _has_leg(data))
	if not hud.cinematic:
		return
	_intro_age = 0.0
	if intro.has("player"):
		player.position = _vec(intro.player)
		player.yaw = PI
	if intro.has("boss"):
		boss.position = _vec(intro.boss)
		boss.yaw = 0.0
		boss.hidden = intro.get("boss_hidden", false)
	_play_cues(intro.get("cues", []), -1.0, 0.0)


func _step_intro(dt: float) -> void:
	var intro: Dictionary = _definition.intro
	var before := _intro_age
	_intro_age += dt
	_play_cues(intro.get("cues", []), before, _intro_age)
	if intro.has("walk"):
		var walk: Dictionary = intro.walk
		var step_time := minf(_intro_age, walk.until) - minf(before, walk.until)
		player.position.z = maxf(walk.stop_z, player.position.z + step_time * walk.speed)
	if _intro_age >= intro.duration:
		_intro_age = -1.0
		hud.cinematic = false
		emit_feedback(&"fight_start", {"boss_wait": intro.get("wait", 0.0), "queue": intro.get("queue", [])})
		if objectives.has(&"duel"):
			objectives.duel.state = &"fight"


func _step_duel(dt: float) -> void:
	var ambient: Dictionary = _definition.get("ambient", {})
	if not ambient.is_empty() and phase >= int(ambient.phase):
		_ambient_age -= dt
		if _ambient_age < 0.0:
			_ambient_age = _rng.randf_range(ambient.every[0], ambient.every[1])
			emit_feedback(StringName(ambient.cue))
	if not _cough and _definition.has("cough_attack") and boss.get("attack") == _definition.cough_attack:
		_cough = true
		emit_feedback(&"dialogue", {"line": "A doença o toma"})


func on_phase(index: int) -> void:
	super.on_phase(index)
	if objectives.has(&"duel"):
		objectives.duel.phase = phase


func on_kill(target: StringName, details := {}) -> void:
	if is_finished() or _intro_age >= 0.0 or _outro >= 0.0 or _definition.get("archetype") != &"duel_phases" or target != _definition.boss:
		return
	super.on_kill(target, details)
	hud.cinematic = true
	_outro = 0.0
	objectives.duel.state = &"outro"
	if _definition.get("vanish_on_win", false):
		boss.hidden = true


func _play_cues(cues: Array, from: float, to: float) -> void:
	for beat: Array in cues:
		if from >= beat[0] or to < beat[0]:
			continue
		var kind := StringName(beat[1])
		var payload: Dictionary = beat[2] if beat.size() > 2 else {}
		match kind:
			&"boss_arrived":
				boss.hidden = false
			&"boss_departed":
				boss.hidden = true
			&"boss_behind":
				var point: Vector3 = player.get("position", Vector3.ZERO)
				var offset := point - Vector3(boss.get("position", Vector3.ZERO))
				offset.y = 0.0
				boss.position = point + offset.normalized() * float(payload.distance)
				boss.hidden = false
		emit_feedback(kind, payload)


func _update_objectives() -> void:
	set_objective(&"waves", {"wave": _wave, "total": _definition.waves.size(),
		"alive": squad.live_count(), "pending": _remaining})
	if not civilians.is_empty():
		set_objective(&"civilians", {"total": civilians.size(),
			"safe": civilians.filter(func(c: Dictionary) -> bool: return c.state == &"safe").size(),
			"lost": civilians.filter(func(c: Dictionary) -> bool: return c.state == &"lost").size()})


func get_state() -> Dictionary:
	return super.get_state().merged({"squad": squad.get_state() if squad != null else {}, "civilians": civilians.duplicate(true),
		"boss": boss.duplicate(true), "player": player.duplicate(true),
		"next": next_leg.duplicate(true), "transition": transition.duplicate(true)})


static func _runtime_leg(row: Dictionary) -> Dictionary:
	var result := row.duplicate(true)
	for key in ["arena", "boss", "task", "scene"]:
		if result.has(key):
			result[key] = StringName(result[key])
	if result.has("to"):
		result.to = _runtime_leg(result.to)
	return result


static func _vec(row: Array) -> Vector3:
	return Vector3(row[0], row[1], row[2])


static func _has_leg(data: Dictionary) -> bool:
	return not data.get("leg", {}).is_empty() or (data.has("arena") and data.has("retry"))
