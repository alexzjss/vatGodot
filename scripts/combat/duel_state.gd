extends RefCounted

signal feedback(kind: StringName)
signal finished(result: StringName)

const Catalog := preload("bosses/boss_catalog.gd")
const Boss := preload("bosses/boss_controller.gd")

var tune: Dictionary
var diff: Dictionary
var rules: Dictionary
var moves: Dictionary
var attrs: Dictionary
var durations: Dictionary
var radius: float
var boss := Boss.new()

var player_position := Vector3(0, 0, 5)
var boss_position: Vector3:
	get: return boss.position
	set(value): boss.position = value
var player_yaw := PI
var boss_yaw: float:
	get: return boss.yaw
	set(value): boss.yaw = value
var velocity := Vector3.ZERO
var player_hp: float
var player_max: float
var boss_hp: float:
	get: return boss.hp
var boss_max: float:
	get: return boss.max_hp
var posture: float:
	get: return boss.posture
	set(value): boss.posture = value
var stamina: float
var aura: float
var phase: int:
	get: return boss.phase
var clock := 0.0
var hitstop := 0.0
var result: StringName
var player_action: StringName = &"idle"
var boss_action: StringName:
	get: return &"run" if boss.state == &"idle" and boss.velocity.length() > 1.7 else boss.clip
var player_age := 0.0
var boss_age: float:
	get: return boss.attack_time / boss_rate if boss.state == &"attack" else boss.age
var player_rate := 1.0
var boss_rate: float:
	get: return boss.rate() if boss.state == &"attack" else 1.0
var boss_wait: float:
	get: return boss.wait
	set(value): boss.wait = value

var _queued := {}
var _pending := {}
var _pending_until := 0.0
var _last_parry := -100.0
var _parry_ok := false
var _parry_window := 0.0
var _riposte := 0.0
var _dodge_direction := Vector3.ZERO
var _stamina_at := 0.0
var _heavy_charge := 0.0
var _light_index := -1
var _combo_until := 0.0
var _hit := false
var _invincible := 0.0
var _hits_taken := 0


func _init(data: Dictionary, duel: Dictionary, _cronos: Dictionary) -> void:
	tune = data.tune
	diff = data.diff
	rules = data.rules
	moves = data.moves.katana
	attrs = data.shinkai
	durations = duel.fighters
	radius = duel.radius
	player_max = roundf(tune.player.hp * attrs.vigor)
	player_hp = player_max
	var catalog := Catalog.new()
	if not catalog.load_data() or not boss.setup(catalog, &"cronos"):
		push_error("Catálogo de chefes indisponível: " + catalog.error)
	boss.arena_radius = radius
	boss.receive_hit = _receive_boss_hit
	boss.feedback.connect(_boss_feedback)
	boss.finished.connect(_finish)
	stamina = rules.stamina.max
	aura = tune.aura.start


func queue_action(action: StringName) -> void:
	_queued[action] = clock + tune.input.buffer


func step(dt: float, wish: Vector3, holding_heavy: bool) -> void:
	if result != &"":
		return
	if hitstop > 0.0:
		hitstop = maxf(0, hitstop - dt)
		return
	clock += dt
	_riposte = maxf(0, _riposte - dt)
	_invincible = maxf(0, _invincible - dt)
	if clock >= _stamina_at:
		var bonus: float = rules.stamina.idle if wish.is_zero_approx() else 1.0
		stamina = minf(rules.stamina.max, stamina + rules.stamina.regen * bonus * dt)
	if boss.entry.is_empty():
		return
	if boss.cinematic:
		_queued.clear()
		_pending = {}
		boss.tick(_hero())
		return
	_step_player(dt, wish, holding_heavy)
	if not _pending.is_empty() and clock >= _pending_until:
		var hit := _pending
		_pending = {}
		_hurt(hit)
	if result == &"":
		boss.tick(_hero())
		_separate_player()


func _step_player(dt: float, wish: Vector3, holding_heavy: bool) -> void:
	var gap := _gap()
	var direction := gap.normalized()
	var toward := atan2(direction.x, direction.z)
	var can_act: bool = player_action in [&"idle", &"run"] or (
		player_action.begins_with("l") and player_age >= moves.cancel[_light_index] / player_rate)
	if can_act:
		if _take(&"parry"):
			_parry_window = tune.parry.perfect * attrs.window * diff.win
			if clock - _last_parry < tune.parry.spamWindow and not _parry_ok:
				_parry_window *= tune.parry.spamScale
			_last_parry = clock
			_parry_ok = false
			_riposte = 0.0
			_play_player(&"parry")
			if not _pending.is_empty() and _pending.kind == "p":
				var late := _pending
				_pending = {}
				_perfect(late)
				if late.get("boss", false):
					boss.mind.study(&"perfect")
					if boss.state == &"attack":
						boss.parried(late)
		elif _take(&"dodge") and stamina >= rules.stamina.dodge * attrs.dodge:
			stamina -= rules.stamina.dodge * attrs.dodge
			_stamina_at = clock + rules.stamina.delay
			_dodge_direction = wish.normalized() if not wish.is_zero_approx() else -direction
			var dodge := &"dodgeB"
			if not wish.is_zero_approx():
				var f := _facing(player_yaw)
				var side := Vector3(f.z, 0, -f.x)
				if absf(wish.dot(f)) >= absf(wish.dot(side)):
					dodge = &"dodgeF" if wish.dot(f) > 0 else &"dodgeB"
				else:
					dodge = &"dodgeR" if wish.dot(side) > 0 else &"dodgeL"
			_play_player(dodge)
		elif _take(&"heavy"):
			_heavy_charge = 0.0
			_play_player(&"heavy", moves.get("slow", 1.0))
		elif _take(&"light"):
			if _riposte > 0.0:
				_riposte = 0.0
				_play_player(&"riposte")
			else:
				_light_index = (_light_index + 1) % 4 if clock <= _combo_until else 0
				_play_player(StringName("l%d" % (_light_index + 1)), moves.rate * attrs.speed)

	var charging: bool = (player_action == &"heavy" and player_age >= 0.25
		and player_age < moves.heavy[1] / player_rate - 0.06 and holding_heavy and _heavy_charge < rules.heavy.max)
	if charging:
		_heavy_charge += dt
	else:
		player_age += dt
	if player_action in [&"idle", &"run"]:
		var goal: Vector3 = wish * float(tune.player.run * attrs.run)
		var rate: float = tune.player.brake if wish.is_zero_approx() else tune.player.accel
		velocity = velocity.lerp(goal, 1 - exp(-rate * dt))
		var heading := toward if wish.is_zero_approx() else atan2(wish.x, wish.z)
		player_yaw = _turn(player_yaw, heading, dt * float(tune.player.turn if wish.is_zero_approx() else tune.player.turnRun))
		var next := &"run" if velocity.length() > 0.12 else &"idle"
		if next != player_action:
			_play_player(next)
	elif player_action.begins_with("dodge"):
		var k := clampf(player_age / tune.dodge.time, 0, 1)
		var speed: float = tune.dodge.dist / tune.dodge.time
		var coil: float = tune.dodge.coil
		velocity = _dodge_direction * speed * (0.25 if k < coil else 1.55 * (1.0 - (k - coil) / (1.0 - coil)) + 0.25)
		if k >= 1.0:
			_play_player(&"idle")
	else:
		velocity *= exp(-12 * dt)
		player_yaw = _turn(player_yaw, toward, dt * 14)
		_step_strike(dt, gap, charging)
	player_position = _bounded(player_position + velocity * dt)
	_separate_player()


func _step_strike(dt: float, gap: Vector3, charging: bool) -> void:
	var light := player_action.begins_with("l")
	if light or player_action in [&"heavy", &"riposte"]:
		var heavy := player_action == &"heavy"
		var impact: float = (moves.hits[_light_index] if light else (moves.heavy[1] if heavy else 0.14)) / player_rate
		if not charging and player_age < impact and (not heavy or player_age >= 0.24):
			var reach := 2.6 if light else 4.2
			var stop: float = moves.stop + (0.1 if heavy else 0.0)
			var distance := gap.length()
			if distance < reach and distance > stop:
				velocity = gap.normalized() * minf(12.0, (distance - stop) / maxf(dt, impact - player_age))
		if not _hit and player_age >= impact:
			_hit = true
			var level := 0
			for threshold in rules.heavy.levels:
				if _heavy_charge >= threshold:
					level += 1
			var damage: float = moves.light[_light_index] if light else (moves.heavy[0] * rules.heavy.dmg[level] if heavy else 90.0)
			var guard: float = (5.0 if _light_index == 3 else 2.4) if light else (11.0 + level * 5.0 if heavy else 28.0)
			if light:
				_combo_until = clock + moves.cancel[_light_index] / player_rate + 0.42
			var reach: float = moves.range + (0.5 + level * 0.25 if heavy else 0.0)
			if gap.length() <= reach and _facing(player_yaw).dot(gap.normalized()) > 0.0:
				if boss.state == &"kneel":
					if boss.begin_execution():
						boss.end_execution()
				elif boss.take_strike(_hero(), damage * attrs.power, guard * attrs.post, {"heavy": not light}) > 0.0:
					if light:
						boss.react(&"light" if _light_index == 3 else &"poke", _facing(player_yaw), {"basic": true})
					elif heavy:
						boss.react([&"light", &"light", &"break", &"blast"][level], _facing(player_yaw),
							{"push": 4.0, "basic": level == 0, "poise": 3.2})
					aura = minf(100, aura + (tune.aura.heavy if not light else tune.aura.light) * attrs.aura)
					hitstop = maxf(hitstop, tune.hitstop.heavy if not light else tune.hitstop.light)
					feedback.emit(&"heavy_hit" if not light else &"light_hit")
	var end := float(durations.shinkai.durations.get(player_action, 0.42)) / player_rate
	if player_action == &"parry":
		end = tune.parry.recover + (-0.06 if _parry_ok else 0.02)
	if player_age >= end:
		_play_player(&"idle")


func _hero() -> Dictionary:
	var action := player_action
	var land: float = moves.heavy[1] / player_rate if action == &"heavy" else 0.0
	if action.begins_with("l"):
		action = &"attack"
		land = moves.hits[_light_index] / player_rate
	elif action.begins_with("dodge"):
		action = &"dodge"
	elif action in [&"idle", &"run"]:
		action = &"move"
	return {"id": &"shinkai", "state": action, "position": player_position, "yaw": player_yaw,
		"velocity": velocity, "hp": player_hp, "max_hp": player_max, "time": clock, "age": player_age,
		"fired": int(_hit), "land_time": clock - player_age + land, "combo_index": _light_index,
		"charge": _heavy_charge, "hits_taken": _hits_taken, "stop": moves.stop, "element": &"Lightning"}


func _start_boss_attack(id: StringName) -> void:
	boss.target = _hero()
	boss.start_attack(id)


func _receive_boss_hit(_id: StringName, hit: Dictionary) -> StringName:
	if _invincible > 0:
		return &"none"
	if player_action.begins_with("dodge") and player_age <= tune.dodge.iEnd * diff.slip:
		boss.mind.sees(boss, &"dodge")
		return &"dodge"
	if player_action == &"parry" and hit.kind == "p":
		if clock - _last_parry <= _parry_window:
			_perfect(hit)
			return &"perfect"
		if clock - _last_parry <= tune.parry.guard:
			player_hp = maxf(1.0, player_hp - hit.dmg * diff.dmg * tune.parry.chip)
			hitstop = maxf(hitstop, 0.07)
			feedback.emit(&"guard")
			return &"guard"
	if _pending.is_empty():
		_pending = hit
		_pending_until = clock + tune.parry.late
		return &"pending"
	return &"none"


func _perfect(hit: Dictionary) -> void:
	var finisher: bool = hit.get("fin", 0) != 0
	_parry_ok = true
	stamina = minf(rules.stamina.max, stamina + rules.stamina.perfect)
	aura = minf(100, aura + tune.parry.aura * attrs.aura)
	if finisher and boss_action != &"broken" and result == &"":
		_riposte = tune.parry.riposteWindow
	hitstop = maxf(hitstop, tune.hitstop.perfectFinisher if finisher else tune.hitstop.perfect)
	feedback.emit(&"perfect")


func _hurt(hit: Dictionary) -> void:
	if _invincible > 0:
		return
	player_hp = maxf(0, player_hp - hit.dmg * diff.dmg)
	_hits_taken += 1
	if hit.get("boss", false):
		boss.mind.study(&"hit")
	_invincible = tune.player.hurtInv
	_play_player(&"hurt" if player_hp > 0 else &"die")
	hitstop = maxf(hitstop, tune.hitstop.hurt)
	feedback.emit(&"hurt")
	if player_hp <= 0:
		_finish(&"defeat")


func _boss_feedback(kind: StringName, data: Dictionary) -> void:
	match kind:
		&"guard_broken":
			hitstop = maxf(hitstop, data.hitstop)
			feedback.emit(&"break")
		&"phase_changed":
			velocity += data.push
			feedback.emit(&"phase")
		&"last_stand_wake":
			velocity = Vector3.ZERO
			_play_player(&"idle")
		&"last_stand_attack":
			_invincible = data.invulnerability
		&"last_stand_spent":
			aura = minf(100.0, aura + data.aura)
		&"player_push":
			player_position = _bounded(player_position + data.delta)
		&"rewind_interrupted":
			hitstop = maxf(hitstop, 0.12)
		&"habit_read":
			velocity += data.push
			hitstop = maxf(hitstop, data.hitstop)


func _finish(outcome: StringName) -> void:
	result = outcome
	finished.emit(outcome)


func _take(action: StringName) -> bool:
	if not _queued.has(action):
		return false
	var fresh: bool = _queued[action] >= clock
	_queued.erase(action)
	return fresh


func _play_player(action: StringName, rate := 1.0) -> void:
	player_action = action
	player_age = 0.0
	player_rate = rate
	_hit = false


func _gap() -> Vector3:
	return boss_position - player_position


func _bounded(pos: Vector3) -> Vector3:
	return pos.limit_length(radius - 0.3)


func _separate_player() -> void:
	var gap := _gap()
	if gap.length_squared() < 0.70 * 0.70:
		var direction := gap.normalized() if not gap.is_zero_approx() else _facing(player_yaw)
		player_position = _bounded(boss_position - direction * 0.70)


func _facing(yaw: float) -> Vector3:
	return Vector3(sin(yaw), 0.0, cos(yaw))


func _turn(from: float, to: float, amount: float) -> float:
	return from + clampf(angle_difference(from, to), -amount, amount)
