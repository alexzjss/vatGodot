extends RefCounted

signal feedback(kind: StringName)
signal finished(result: StringName)

const SOLO_ATTACKS := [&"jab3", &"lunge", &"kick2", &"slam", &"flurry"]
const BOSS_HIT_WINDOW := 0.07

var tune: Dictionary
var diff: Dictionary
var rules: Dictionary
var moves: Dictionary
var attrs: Dictionary
var attacks: Dictionary
var durations: Dictionary
var radius: float

var player_position := Vector3(0, 0, 5)
var boss_position := Vector3.ZERO
var boss_velocity := Vector3.ZERO
var player_yaw := PI
var boss_yaw := 0.0
var velocity := Vector3.ZERO
var player_hp: float
var player_max: float
var boss_hp: float
var boss_max: float
var posture := 0.0
var stamina: float
var aura: float
var phase := 0
var clock := 0.0
var hitstop := 0.0
var result: StringName
var player_action: StringName = &"idle"
var boss_action: StringName = &"idle"
var player_age := 0.0
var boss_age := 0.0
var player_rate := 1.0
var boss_rate := 1.0
var boss_wait := 0.8
var boss_hit_index := 0
var attack_count := 0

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


func _init(data: Dictionary, duel: Dictionary, cronos: Dictionary) -> void:
	tune = data.tune
	diff = data.diff
	rules = data.rules
	moves = data.moves.katana
	attrs = data.shinkai
	attacks = cronos
	durations = duel.fighters
	radius = duel.radius
	player_max = roundf(tune.player.hp * attrs.vigor)
	player_hp = player_max
	boss_max = tune.boss.phaseHp[phase]
	boss_hp = boss_max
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
	if boss_action != &"broken":
		posture = maxf(0, posture - tune.boss.postureDecay * dt)
	_step_player(dt, wish, holding_heavy)
	if result != &"":
		return
	if not _pending.is_empty() and clock >= _pending_until:
		var hit := _pending
		_pending = {}
		_hurt(hit)
	if result == &"":
		_step_boss(dt)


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
				_boss_damage(damage * attrs.power, guard * attrs.post, false)
				aura = minf(100, aura + (tune.aura.heavy if not light else tune.aura.light) * attrs.aura)
				hitstop = maxf(hitstop, tune.hitstop.heavy if not light else tune.hitstop.light)
				feedback.emit(&"heavy_hit" if not light else &"light_hit")
	var end := float(durations.shinkai.durations.get(player_action, 0.42)) / player_rate
	if player_action == &"parry":
		end = tune.parry.recover + (-0.06 if _parry_ok else 0.02)
	if player_age >= end:
		_play_player(&"idle")


func _step_boss(dt: float) -> void:
	boss_age += dt
	var gap := _gap()
	var direction := -gap.normalized()
	var distance := gap.length()
	var toward := atan2(direction.x, direction.z)
	if boss_action in [&"idle", &"run"]:
		boss_wait -= dt
		boss_yaw = _turn(boss_yaw, toward, 8.0 * dt)
		if boss_wait <= 0 and distance <= 6.5:
			var id: StringName = SOLO_ATTACKS[attack_count % SOLO_ATTACKS.size()]
			if distance > 4.5:
				id = &"lunge"
			elif id == &"lunge":
				id = &"kick2"
			if phase == 0 and id == &"flurry":
				id = &"jab3"
			attack_count += 1
			_start_boss_attack(id)
		elif distance > 2.5:
			boss_position = _bounded(boss_position + direction * 3.2 * dt)
			_separate_player()
			if boss_action != &"run":
				_play_boss(&"run")
		elif boss_action != &"idle":
			_play_boss(&"idle")
		return
	if boss_action == &"broken" or boss_action == &"recoil":
		var duration: float = tune.boss.brokenFor if boss_action == &"broken" else tune.parry.riposteWindow
		if boss_age >= duration:
			if boss_action == &"broken":
				posture = 0.0
			_play_boss(&"idle")
		return
	if not attacks.has(boss_action):
		return
	var id := boss_action
	var move: Dictionary = attacks[id]
	var clip_time := boss_age * boss_rate
	if boss_hit_index < move.hits.size():
		var lock_time: float = move.hits[boss_hit_index].t - 0.11
		boss_yaw = _turn(boss_yaw, toward, (8.5 if clip_time < lock_time else 2.0) * dt)
	var homing := false
	for motion in move.get("moves", []):
		if clip_time >= motion[0] and clip_time < motion[1]:
			var remaining := maxf((motion[1] - clip_time) / boss_rate, dt)
			var speed := clampf((distance - motion[2]) / remaining, -2.0, motion[3] * boss_rate)
			boss_velocity = direction * speed
			homing = true
	if not homing:
		boss_velocity *= exp(-13.0 * dt)
	while boss_action == id and boss_hit_index < move.hits.size() and clip_time >= move.hits[boss_hit_index].t:
		var hit: Dictionary = move.hits[boss_hit_index]
		if clip_time >= hit.t + BOSS_HIT_WINDOW * boss_rate:
			boss_hit_index += 1
			continue
		gap = _gap()
		if gap.length() >= hit.s.r or (hit.s.type != "circle" and
			_facing(boss_yaw).dot(-gap.normalized()) <= cos(deg_to_rad(hit.s.a))):
			break
		boss_hit_index += 1
		_receive(hit)
	boss_position = _bounded(boss_position + boss_velocity * dt)
	_separate_player()
	if boss_action == id and clip_time >= durations.cronos.durations[id]:
		_play_boss(&"idle")
		var interval: Array = tune.boss.gap[phase]
		boss_wait = (interval[0] + interval[1]) * 0.5 * tune.hard.gap


func _start_boss_attack(id: StringName) -> void:
	_play_boss(id, tune.boss.rate[phase] * tune.hard.rate)
	boss_hit_index = 0


func _receive(hit: Dictionary) -> void:
	if _invincible > 0 or (player_action.begins_with("dodge") and player_age <= tune.dodge.iEnd * diff.slip):
		return
	if player_action == &"parry" and hit.kind == "p":
		if clock - _last_parry <= _parry_window:
			_perfect(hit)
			return
		if clock - _last_parry <= tune.parry.guard:
			player_hp = maxf(1.0, player_hp - hit.dmg * diff.dmg * tune.parry.chip)
			hitstop = maxf(hitstop, 0.07)
			feedback.emit(&"guard")
			return
	if _pending.is_empty():
		_pending = hit
		_pending_until = clock + tune.parry.late


func _perfect(hit: Dictionary) -> void:
	var finisher: bool = hit.get("fin", 0) != 0
	_parry_ok = true
	stamina = minf(rules.stamina.max, stamina + rules.stamina.perfect)
	aura = minf(100, aura + tune.parry.aura * attrs.aura)
	_boss_damage(14, 26 if finisher else 13, true)
	if finisher and boss_action != &"broken" and result == &"":
		_play_boss(&"recoil")
		_riposte = tune.parry.riposteWindow
	hitstop = maxf(hitstop, tune.hitstop.perfectFinisher if finisher else tune.hitstop.perfect)
	feedback.emit(&"perfect")


func _hurt(hit: Dictionary) -> void:
	if _invincible > 0:
		return
	player_hp = maxf(0, player_hp - hit.dmg * diff.dmg)
	_invincible = tune.player.hurtInv
	_play_player(&"hurt" if player_hp > 0 else &"die")
	hitstop = maxf(hitstop, tune.hitstop.hurt)
	feedback.emit(&"hurt")
	if player_hp <= 0:
		_finish(&"defeat")


func _boss_damage(damage: float, guard: float, parried: bool) -> void:
	var broken := boss_action == &"broken"
	boss_hp = maxf(0, boss_hp - damage * (tune.boss.brokenDmg if broken else 1.0))
	posture = minf(tune.boss.posture, posture + guard * (1.0 if parried else tune.boss.strikePosture))
	if boss_hp <= 0:
		if phase + 1 >= tune.boss.phaseHp.size():
			_play_boss(&"die")
			_finish(&"victory")
			return
		phase += 1
		boss_max = tune.boss.phaseHp[phase]
		boss_hp = boss_max
		posture = 0.0
		_play_boss(&"recoil")
		feedback.emit(&"phase")
	elif posture >= tune.boss.posture and not broken:
		_play_boss(&"broken")
		feedback.emit(&"break")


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


func _play_boss(action: StringName, rate := 1.0) -> void:
	boss_action = action
	boss_age = 0.0
	boss_rate = rate
	boss_velocity = Vector3.ZERO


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
