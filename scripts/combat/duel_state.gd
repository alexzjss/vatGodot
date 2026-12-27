extends RefCounted

signal feedback(kind: StringName)
signal finished(result: StringName)
signal player_hit(damage: float, details: Dictionary)

const Roster := preload("res://scripts/combat/actors/roster.gd")
const Trio := preload("res://scripts/combat/actors/trio_state.gd")
const Player := preload("res://scripts/combat/actors/player_state.gd")
const ULTIMATE_POSES := {
	&"thousand": [[0.0, &"ultIai"], [1.7, &"ultPass"], [3.92, &"ultRaise"], [4.8, &"ultPlunge"], [5.55, &"ultNoto"]],
	&"doentio": [[0.0, &"ultClench"], [1.36, &"ultGather"], [3.06, &"ultGather", 0.5], [3.3, &"ultJab"], [3.68, &"ultUpper"], [4.12, &"sickKick", 0.28], [4.42, &"ultGather", 0.35], [5.34, &"ultDrive"], [5.86, &"ultClose"]],
	&"wakaze": [[0.0, &"waHit"], [0.32, &"ultPush"], [2.66, &"ultCrush"], [3.3, &"ultThrow"], [3.62, &"ultRest"]],
}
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
var flask := 1
var player_altitude := 0.0
var player_id := &"shinkai"
var retain_feedback := false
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
var active_hero_id := &"shinkai"
var party_ids: Array[StringName] = [&"shinkai"]
var trio: Trio
var hero_states: Dictionary = {}
var ally_states: Dictionary = {}
var _target: Dictionary = {}
var _party_receiving := false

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


func _init(data: Dictionary, duel: Dictionary, _cronos: Dictionary, descriptor := {}, catalog: Catalog = null, roster_data: Variant = null) -> void:
	tune = data.tune
	diff = data.diff
	rules = data.rules
	moves = data.moves.katana
	attrs = data.shinkai
	durations = duel.fighters
	radius = duel.radius
	player_max = roundf(tune.player.hp * attrs.vigor)
	player_hp = player_max
	stamina = rules.stamina.max
	aura = tune.aura.start
	if catalog == null:
		catalog = Catalog.new()
		catalog.load_data()
	if not boss.setup(catalog, StringName(descriptor.get("boss", &"cronos")), int(descriptor.get("seed", 0)), int(descriptor.get("at", 0))):
		push_error("Catálogo de chefes indisponível: " + catalog.error)
	boss.arena_radius = radius
	boss.mode = StringName(descriptor.get("mode", &"duel"))
	boss.receive_hit = _receive_boss_hit
	boss.feedback.connect(_boss_feedback)
	boss.finished.connect(_finish)
	var party: Array = descriptor.get("party", [])
	player_id = StringName(party[0]) if not party.is_empty() else &"shinkai"
	var player: Dictionary = descriptor.get("player", {})
	player_id = StringName(player.get("id", player_id))
	active_hero_id = player_id
	player_max = float(player.get("max_hp", player_max))
	apply_player(player)

	if not party.is_empty() and (party != [&"shinkai"] or descriptor.get("field", false)):
		var roster := Roster.new(roster_data, data)
		trio = Trio.new(StringName(party[0]), roster, party)
		if trio.active() == null:
			trio = null
			return
		party_ids.assign(trio.heroes.keys())
		boss.helpers = party_ids.size() - 1
		trio.arena_radius = radius - 0.3
		trio.active().position = player_position
		trio.active().yaw = player_yaw
		trio.active().hp = minf(trio.active().max_hp, float(player.get("hp", trio.active().max_hp)))
		trio.active().aura = aura
		trio.active().stamina = stamina
		trio.flasks = int(player.get("flask", trio.flasks))
		for id in party_ids:
			var actor: Player = trio.heroes[id]
			if id != trio.active_id:
				actor.position += player_position
				actor.yaw = player_yaw
			actor.event.connect(_actor_feedback.bind(actor.id))
		trio.event.connect(_trio_feedback)
		trio.flask_started.connect(_punish_flask)
		_target = {"id": boss.id, "damage": _party_damage, "parried": _party_parried}
		_sync_party()


func player_snapshot() -> Dictionary:
	return _hero().merged({"energy": aura, "stamina": stamina, "flask": flask, "altitude": player_altitude})


func apply_player(player: Dictionary) -> void:
	player_hp = clampf(float(player.get("hp", player_hp)), 0.0, player_max)
	player_position = player.get("position", player_position)
	player_yaw = float(player.get("yaw", player_yaw))
	velocity = player.get("velocity", velocity)
	player_altitude = float(player.get("altitude", player_altitude))
	aura = clampf(float(player.get("energy", aura)), 0.0, 100.0)
	stamina = clampf(float(player.get("stamina", stamina)), 0.0, rules.stamina.max)
	flask = int(player.get("flask", flask))
	if trio != null:
		trio.flasks = flask
		var actor := trio.active()
		actor.position = player_position
		actor.yaw = player_yaw
		actor.velocity = velocity
		actor.hp = player_hp
		actor.aura = aura
		actor.stamina = stamina


func resume_after_task(data: Dictionary) -> void:
	_invincible = float(data.get("invulnerability", 0.0))
	boss.position = data.get("boss_position", boss.position)
	boss.yaw = boss.to_target() if _gap().is_zero_approx() else atan2(-_gap().x, -_gap().z)
	boss.recover(float(data.get("boss_wait", 0.0)))
	_queued.clear()
	_pending.clear()


func queue_action(action: StringName) -> void:
	if trio != null:
		if action == &"swap_next":
			swap_next()
		else:
			trio.active().queue_action({&"forma": &"awaken", &"ultimate": &"ult"}.get(action, action))
		return
	_queued[action] = clock + tune.input.buffer


func step(dt: float, wish: Vector3, holding_heavy: bool, holding_charge: bool = false) -> void:
	if result != &"":
		return
	if hitstop > 0.0:
		hitstop = maxf(0, hitstop - dt)
		return
	clock += dt
	if trio != null:
		_step_party(dt, wish, holding_heavy, holding_charge)
		return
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
		if not retain_feedback:
			boss.drain_feedback()
		return
	_step_player(dt, wish, holding_heavy)
	if result != &"":
		return
	if not _pending.is_empty() and clock >= _pending_until:
		var hit := _pending
		_pending = {}
		_hurt(hit)
	if result == &"":
		boss.tick(_hero())
		if not retain_feedback:
			boss.drain_feedback()
		_separate_player()


func swap_next() -> bool:
	if trio == null or result != &"" or party_ids.size() < 2:
		return false
	var current := party_ids.find(trio.active_id)
	for offset in range(1, party_ids.size()):
		if trio.swap(party_ids[(current + offset) % party_ids.size()], false, _target):
			_sync_party()
			return true
	return false


func _step_party(dt: float, wish: Vector3, holding_heavy: bool, holding_charge: bool) -> void:
	var actor := trio.active()
	actor.position = player_position
	actor.yaw = player_yaw
	actor.hp = player_hp
	actor.stamina = stamina
	actor.aura = aura
	_sync_target()
	trio.step(dt, wish, {"heavy": holding_heavy, "charge": holding_charge}, _target)
	_sync_party()
	if _target.has("drinker") and trio.heroes[_target.drinker].state != &"drink":
		_target.erase("drinker")
	if result != &"":
		return
	if party_ids.all(func(id: StringName) -> bool: return trio.heroes[id].state == &"dead"):
		_finish(&"defeat")
		return
	var active := trio.active()
	if not (active.ultimate.active or active.forma.transforming or active.duel.mode == &"lock"):
		var allies: Array[Dictionary] = []
		for id in party_ids:
			if id != trio.active_id:
				allies.append(_actor_target(trio.heroes[id]))
		_step_opponents(_actor_target(active), allies)
		_separate_player()
		_sync_party()


func _step_opponents(active: Dictionary, allies: Array[Dictionary]) -> void:
	boss.tick(active, allies)
	if not retain_feedback:
		boss.drain_feedback()


func _sync_target() -> void:
	var attacking := boss.state == &"attack"
	_target.merge({"pos": boss_position, "yaw": boss_yaw, "hp": boss_hp, "maxHp": boss_max, "posture": posture,
		"st": &"attack" if attacking else (&"idle" if boss_action == &"run" else boss_action),
		"atk": boss.current_attack, "at": boss.attack_time, "hits_done": boss.fired.size(),
		"hittable": result == &""}, true)


func _sync_party() -> void:
	hero_states.clear()
	ally_states.clear()
	active_hero_id = trio.active_id
	player_id = active_hero_id
	for id in party_ids:
		var actor: Player = trio.heroes[id]
		var as_ally := id != active_hero_id
		var action := actor.clip
		if actor.state == &"move":
			action = &"run" if actor.velocity.length_squared() > 0.16 else &"idle"
		if actor.state in [&"hurt", &"fall", &"dead"]:
			action = {&"hurt": &"hurt", &"fall": &"fall", &"dead": &"die"}[actor.state]
		var rate := actor.playback_rate(as_ally)
		var age: float = trio.time if action in [&"idle", &"run"] else actor.age
		if actor.state == &"awaken":
			action = &"forma"
			age = actor.forma.time
		elif actor.ultimate.active:
			var poses: Array = ULTIMATE_POSES.get(actor.ultimate.id, ULTIMATE_POSES.get(&"wakaze", []) if actor.ultimate.id == &"wakazeG" else [])
			for cue: Array in poses:
				if actor.ultimate.time >= cue[0]:
					action = cue[1]
					age = actor.ultimate.time - cue[0] + (cue[2] if cue.size() > 2 else 0.0)
		var state := {"position": actor.position, "yaw": actor.yaw, "action": action, "age": age, "rate": rate,
			"velocity": actor.velocity, "locomotion": actor.state == &"move", "stance": actor.state}
		hero_states[id] = state
		if as_ally:
			ally_states[id] = state
	var actor := trio.active()
	var active: Dictionary = hero_states[active_hero_id]
	player_position = actor.position
	player_yaw = actor.yaw
	player_hp = actor.hp
	player_max = actor.max_hp
	stamina = actor.stamina
	aura = actor.aura
	player_action = active.action
	player_age = active.age
	player_rate = active.rate
	velocity = actor.velocity
	flask = trio.flasks


func _party_damage(damage: float, guard: float, hit: Dictionary) -> void:
	if result != &"":
		return
	if boss.state == &"kneel":
		if boss.begin_execution():
			boss.end_execution()
	else:
		boss.damage(damage, guard, hit)
	if damage > 0.0:
		feedback.emit(&"heavy_hit" if hit.get("heavy", false) else &"light_hit")
	hitstop = maxf(hitstop, float(hit.get("hs", 0.0)))
	_sync_target()


func _party_parried(hit: Dictionary) -> void:
	if not _party_receiving:
		boss.parried(hit)
	_sync_target()


func _punish_flask(id: StringName) -> void:
	_target.drinker = id
	boss_wait = minf(boss_wait, 0.15)


func _actor_feedback(kind: StringName, info: Dictionary, id: StringName) -> void:
	if id != trio.active_id:
		return
	if kind == &"flask_interrupted":
		_target.erase("drinker")
	if kind in [&"perfect_parry", &"guard", &"hurt", &"lock_started"]:
		hitstop = maxf(hitstop, float(info.get("hitstop", 0.0)))
		feedback.emit(&"perfect" if kind in [&"perfect_parry", &"lock_started"] else kind)


func _trio_feedback(kind: StringName, info: Dictionary) -> void:
	if (kind == &"hero_fallen" and _target.get("drinker") == info.id) or (kind == &"hero_swapped" and _target.get("drinker") == info.from):
		_target.erase("drinker")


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
	return {"id": player_id, "state": action, "position": player_position, "yaw": player_yaw,
		"velocity": velocity, "altitude": player_altitude, "hp": player_hp, "max_hp": player_max, "time": clock, "age": player_age,
		"fired": int(_hit), "land_time": clock - player_age + land, "combo_index": _light_index,
		"charge": _heavy_charge, "hits_taken": _hits_taken, "stop": moves.stop, "element": &"Lightning"}


func _actor_target(actor: Player) -> Dictionary:
	return {"id": actor.id, "state": actor.state, "position": actor.position, "yaw": actor.yaw,
		"velocity": actor.velocity, "altitude": actor.position.y, "hp": actor.hp, "max_hp": actor.max_hp,
		"time": actor.clock, "age": actor.age, "element": StringName(actor.hero.get("element", ""))}


func _start_boss_attack(id: StringName) -> void:
	boss.target = _hero()
	boss.start_attack(id)


func _receive_boss_hit(id: StringName, hit: Dictionary) -> StringName:
	if trio != null:
		_sync_target()
		var actor: Player = trio.heroes.get(id, trio.active())
		var before := actor.hp
		_party_receiving = true
		var response := trio.receive(actor.id, hit)
		_party_receiving = false
		_sync_party()
		if actor.hp < before:
			player_hit.emit(before - actor.hp, hit.merged({"target": actor.id}, true))
		return response
	if _invincible > 0:
		return &"none"
	if player_action.begins_with("dodge") and player_age <= tune.dodge.iEnd * diff.slip:
		boss.mind.sees(boss, &"dodge")
		return &"dodge"
	if hit.has("grab"):
		return &"hit"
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
	var before := player_hp
	player_hp = maxf(0, player_hp - hit.dmg * diff.dmg)
	_hits_taken += 1
	if hit.get("boss", false):
		boss.mind.study(&"hit")
	_invincible = tune.player.hurtInv
	_play_player(&"hurt" if player_hp > 0 else &"die")
	hitstop = maxf(hitstop, tune.hitstop.hurt)
	player_hit.emit(before - player_hp, hit)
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
	if result != &"":
		return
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
		if trio != null:
			trio.active().position = player_position


func _facing(yaw: float) -> Vector3:
	return Vector3(sin(yaw), 0.0, cos(yaw))


func _turn(from: float, to: float, amount: float) -> float:
	return from + clampf(angle_difference(from, to), -amount, amount)
