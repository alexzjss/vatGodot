extends "../side_encounter.gd"

const PATH := "res://assets/data/hunts.json"
const Squad := preload("../squad_controller.gd")
const Dragon := preload("../dragon_controller.gd")

var progress := {}
var boss_position := Vector3.ZERO
var boss_vulnerable := true
var _catalog := {}
var _mode: StringName
var _case: StringName
var _seen := {}
var _targets := {}
var _age := 0.0
var _next := 0.0
var _window := 0.0
var _rod: Array[float] = [0.0, 0.0]
var _carrying := false
var _hp := 0.0
var _max_hp := 0.0
var _sky := {}
var _strikes := 0
var _horse := {}
var _horse_cooldown := 0.0
var _rng := RandomNumberGenerator.new()
var _brood: Squad
var _pounces := {}
var _minion_seq := 0
var _golden_mount: Dragon


func setup(data: Dictionary = {}) -> void:
	super.setup(data)
	_catalog = load_data(PATH)
	var row: Dictionary = _catalog.get("bosses", {}).get(boss_id, {})
	if row.is_empty():
		finish(&"invalid")
		return
	progress = data.get("progress", {"done": [], "spared": []}).duplicate(true)
	_mode = &"camp" if boss_id == &"hunts" else &"look"
	_case = &""
	_seen = {}
	_targets = {}
	_age = 0.0
	_next = 0.0
	_window = 0.0
	_rod = [0.0, 0.0]
	_carrying = false
	_sky = {}
	_strikes = 0
	_horse = {}
	_horse_cooldown = 0.0
	_brood = null
	_pounces.clear()
	_minion_seq = 0
	_golden_mount = null
	boss_position = data.get("boss_position", Vector3(0, 0, -7))
	boss_vulnerable = true
	_rng.seed = int(data.get("seed", 0))
	var tune: Dictionary = row.tune
	_max_hp = float(tune.get("hp", 0))
	if _max_hp <= 0.0:
		_max_hp = float(tune.phaseHp[0])
	_hp = _max_hp
	if boss_id == &"hunts" and player.has("max_hp"):
		player.hp = player.max_hp
	elif boss_id == &"serpent" or boss_id == &"raven":
		_mode = &"intro"
		_next = 4.4 if boss_id == &"serpent" else 6.2
		hud.cinematic = true
	_refresh()


func _on_step(dt: float) -> void:
	if _step_exit(dt):
		return
	if player.get("hp", 1.0) <= 0.0:
		finish(&"defeat")
		return
	_age += dt
	_window = maxf(0.0, _window - dt)
	for i in _rod.size():
		_rod[i] = maxf(0.0, _rod[i] - dt)
	if _mode == &"intro" and _age >= _next:
		hud.cinematic = false
		_fight()
	if _mode == &"look" and boss_id == &"wendigo" and _seen.size() >= 2 and _age >= _next:
		_mode = &"rift"
	if _mode == &"look" and boss_id == &"thunder" and _seen.size() >= 3 and _age >= _next:
		_fight()
	if _mode == &"fight":
		_step_fight(dt)
	elif _mode == &"sky":
		_step_sky(dt)
	if _brood != null:
		_step_brood(dt)
	if boss_id == &"frogman":
		hud.pace = (.8 if _mode == &"look" else 1.0) * (1.0 if _dry(player.get("position", Vector3.ZERO)) else _catalog.tune.swamp.wade)
	_refresh()


func _step_fight(dt: float) -> void:
	var t: Dictionary = _catalog.tune
	match boss_id:
		&"wendigo", &"frogman":
			if _age >= _next:
				var w := boss_id == &"wendigo"
				var kind := &"wendling" if w else &"tadpole"
				var rules: Dictionary = t.wendigo.brood if w else t.swamp.young
				var alive := _targets.values().count(kind)
				var limit := int(t.wendigo.brood.most) if w else 4
				if alive < limit:
					_spawn_minion(kind, rules)
				_next = _age + float(t.wendigo.brood.every if w else t.swamp.every)
		&"serpent":
			_step_horse(dt)
			if _seen.is_empty() and _hp > 0.0:
				_hp = minf(_max_hp, _hp + t.serpent.regen * dt)
			if _age >= _next and _age >= _horse_cooldown and boss_vulnerable and _horse.is_empty():
				_charge(t.serpent.horse)
				_horse_cooldown = _age + 8.0
				_next = _age + float(t.serpent.horse.every)
		&"primordial":
			if _age >= _next:
				emit_feedback(&"rider_wave", t.snow.rider)
				_next += float(t.snow.troopEvery)


func _fight() -> void:
	_mode = &"fight"
	_age = 0.0
	var t: Dictionary = _catalog.tune
	match boss_id:
		&"wendigo": _next = float(t.wendigo.brood.every)
		&"frogman":
			_next = float(t.swamp.every)
			for i in 3:
				_targets[StringName("cocoon_%d" % i)] = int(t.swamp.cocoon)
		&"serpent": _next = float(t.serpent.horse.first)
		&"primordial": _next = float(t.snow.first)
	emit_feedback(&"fight_start", {"boss": boss_id})


func _spawn_minion(kind: StringName, rules: Dictionary) -> void:
	if _brood == null:
		_brood = Squad.new()
		_brood.setup({"pool": 3 if kind == &"wendling" else 4, "radius": context.get("radius", 20.0),
			"moves": [{"id": &"pounce", "from": 3.5}], "seed": _rng.seed})
	var point: Vector3
	if kind == &"wendling":
		point = boss_position + Vector3(_rng.randf_range(-1.6, 1.6), 0, _rng.randf_range(-1.6, 1.6))
	else:
		point = Vector3(_rng.randf_range(-9.0, 9.0), 0, _rng.randf_range(-9.0, -5.0))
	var key := StringName("%s_%s" % [kind, _minion_seq])
	var slot := _brood.spawn({"id": key, "hp": rules.hp, "from": point})
	if slot < 0:
		return
	_minion_seq += 1
	_targets[key] = kind
	_brood.members[slot].pounce_damage = rules.dmg
	emit_feedback(&"spawn", {"id": key, "kind": kind, "position": point, "tune": rules})


func _step_brood(dt: float) -> void:
	_brood.player = player
	_brood.step(dt)
	for event in _brood.drain_feedback():
		if event.kind == &"attack":
			_pounces[event.data.slot] = {"started": false, "hit": false}
		elif event.kind == &"kill":
			on_kill(event.data.target)
	var point: Vector3 = player.get("position", Vector3.ZERO)
	for slot: int in _pounces.keys():
		var member := _brood.members[slot]
		var attack: Dictionary = _pounces[slot]
		if member.state != &"attack":
			_pounces.erase(slot)
			continue
		if member.age >= .6 and not attack.started:
			attack.started = true
			var offset := point - Vector3(member.position)
			offset.y = 0.0
			attack.velocity = offset.normalized() * minf(17.0, offset.length() / .2)
			emit_feedback(&"minion_pounce", {"id": member.id, "position": member.position})
		if attack.started:
			member.position += attack.velocity * dt
			if member.age > .72 and not attack.hit and Vector3(member.position).distance_to(point) < 1.7 and float(player.get("altitude", 0.0)) < 1.0:
				attack.hit = true
				attack.velocity *= .2
				if player.get("state") == &"parry":
					on_damage(member.id, member.max_hp, {"heavy": true})
				else:
					_hazard_damage(&"minion_pounce", float(member.pounce_damage))
			if member.age >= 1.05:
				_brood.attack_finished(slot)
				_pounces.erase(slot)


func _hazard_damage(kind: StringName, damage: float) -> void:
	var scaled: float = damage * _catalog.damage_multiplier
	if player.has("hp"):
		player.hp = maxf(0.0, player.hp - scaled)
	emit_feedback(&"hunt_hazard_hit", {"kind": kind, "damage": scaled})


func interact(action: StringName, key := &"", index := -1) -> bool:
	if is_finished() or _outro >= 0.0:
		return false
	match action:
		&"contract":
			if _mode != &"camp" or not _catalog.routes.has(key) or _status(key) == &"shut":
				return false
			if _case != key:
				_case = key
				for row: Dictionary in _catalog.cases:
					if row.id == key:
						emit_feedback(&"clue", row)
						break
			else:
				var leg: Dictionary = _catalog.routes[key].duplicate(true)
				leg.merge({"walked": true, "progress": progress})
				_begin_exit(1.5, leg)
		&"examine":
			if _mode != &"look" or boss_id not in [&"piasa", &"primordial", &"frogman"]:
				return false
			_fight()
		&"trace":
			if boss_id != &"wendigo" or _mode != &"look" or index not in [0, 1, 2] or _seen.has(index):
				return false
			_seen[index] = true
			if _seen.size() == 2:
				_next = _age + 2.4
		&"rift", &"nest":
			if boss_id != &"wendigo":
				return false
			if action == &"rift" and _mode == &"rift":
				_mode = &"realm"
			elif action == &"nest" and _mode == &"realm":
				_fight()
			else:
				return false
		&"salt":
			if _mode != &"salt" or index < 0 or index >= 4 or _seen.has(index):
				return false
			_seen[index] = true
		&"seal":
			if _mode != &"salt" or _seen.size() != 4:
				return false
			_begin_exit(7.6, _catalog.river.merged({"progress": progress}, true))
		&"post":
			if boss_id != &"serpent" or _mode != &"fight" or index < 0 or index >= 3 or _seen.has(index):
				return false
			_seen[index] = true
			if _seen.size() == 3:
				_complete(&"hudson", true, 8.5)
		&"horse":
			if boss_id != &"serpent" or _mode != &"fight" or not _horse.is_empty() or _age < _horse_cooldown:
				return false
			_charge(_catalog.tune.serpent.horse)
			_horse_cooldown = _age + 16.0
			_next = _age + float(_catalog.tune.serpent.horse.every)
		&"shoo":
			if boss_id != &"thunder" or _mode != &"look" or _age < _next or _seen.size() >= 3:
				return false
			_seen[_seen.size()] = true
			_next = _age + (1.2 if _seen.size() == 3 else 1.4)
		&"take_egg", &"return_egg":
			if boss_id != &"thunder" or _mode != &"fight" or _carrying == (action == &"take_egg"):
				return false
			_carrying = action == &"take_egg"
			if not _carrying:
				_complete(&"mine", true, 7.6)
		&"rod":
			if boss_id != &"piasa" or _mode != &"fight" or index not in [0, 1]:
				return false
			_rod[index] = float(_catalog.tune.piasa.stand)
		&"lined_shot":
			if boss_id != &"piasa" or _mode != &"fight" or _rod.min() <= 0.0:
				return false
			_rod = [0.0, 0.0]
			_hp = maxf(1.0, _hp - _catalog.tune.piasa.shot)
			_window = float(_catalog.tune.piasa.down)
		&"frost":
			if boss_id != &"primordial" or _mode != &"fight" or _age < float(_seen.get(key, 0.0)) or key == &"":
				return false
			_window = float(_catalog.tune.snow.frost)
			_seen[key] = _age + float(_catalog.tune.snow.regrow)
		&"parry", &"heavy":
			return _sky_input(action)
		_:
			return false
	_refresh()
	return true


func shock_water() -> bool:
	if boss_id != &"frogman" or _mode != &"fight" or is_finished() or _outro >= 0.0:
		return false
	var wet := not _dry(player.get("position", Vector3.ZERO)) and float(player.get("altitude", 0.0)) < .4
	if wet and player.has("hp"):
		player.hp = maxf(0.0, player.hp - _catalog.tune.swamp.shock * _catalog.damage_multiplier)
	emit_feedback(&"water_shock", {"hit_player": wet})
	return wet


func _dry(at: Vector3) -> bool:
	for deck: Array in _catalog.swamp_decks:
		if Vector2(at.x - deck[0], at.z - deck[1]).length() < float(deck[2]):
			return true
	return false


func _charge(rules: Dictionary) -> void:
	var point: Vector3 = player.get("position", Vector3(0, 0, 1))
	var approach := boss_position - point
	approach.y = 0.0
	approach = approach.normalized() if not approach.is_zero_approx() else Vector3.FORWARD
	var direction := Vector3(approach.z, 0, -approach.x) * (-1 if _rng.randf() < .5 else 1)
	var start := boss_position + approach * .9 - direction * 20.0
	_horse = {"position": start, "direction": direction, "age": 0.0, "swung": false, "hit": false,
		"damage": rules.dmg, "posture": rules.post}
	emit_feedback(&"horse_charge", _horse)


func _step_horse(dt: float) -> void:
	if _horse.is_empty():
		return
	_horse.age += dt
	_horse.position += _horse.direction * 16.5 * dt
	var distance: Vector3 = boss_position - _horse.position
	var ahead := distance.dot(_horse.direction)
	if ahead < 4.4 and not _horse.swung:
		_horse.swung = true
		emit_feedback(&"horse_swing")
	if ahead < .9 and not _horse.hit:
		_horse.hit = true
		if boss_vulnerable and distance.length() < 4.5:
			emit_feedback(&"horse_hit", {"target": boss_id, "posture": _horse.posture})
			on_damage(boss_id, _horse.damage, {"heavy": true})
	if not _horse.is_empty() and _horse.age > 2.4:
		_horse.clear()


func _step_sky(dt: float) -> void:
	var rules: Dictionary = _catalog.tune.storm.sky
	var move: Vector2 = player.get("flight_input", Vector2.ZERO)
	if _age > 4.2:
		_golden_mount.pilot = move
		_golden_mount.step(dt)
		var mount_position := _golden_mount.position - _golden_mount.anchor
		_sky.offset = Vector2(mount_position.x, mount_position.y)
		_sky.shot = maxf(0.0, _sky.shot - dt)
		if player.get("flight_light", false) and _sky.shot <= 0.0:
			_sky.shot = .34
			_hp = maxf(_max_hp * .08, _hp - rules.zap)
			emit_feedback(&"golden_lightning", {"damage": rules.zap, "offset": _sky.offset})
		if _sky.attack == &"":
			_sky.bolt_wait -= dt
			if _sky.bolt_wait <= 0.0:
				var center: Vector2 = _sky.offset + Vector2(_rng.randf_range(-.5, .5), 0)
				_sky.bolts.append({"offset": center, "at": _age + .85})
				_sky.bolt_wait = float(rules.every) * (.75 if _strikes else 1.0)
				emit_feedback(&"air_lightning", {"offset": center, "delay": .85, "radius": 1.7})
		for bolt: Dictionary in _sky.bolts:
			if _age >= bolt.at and Vector2(_sky.offset).distance_to(bolt.offset) < 1.7:
				_hazard_damage(&"air_lightning", rules.bolt)
		_sky.bolts = _sky.bolts.filter(func(bolt: Dictionary) -> bool: return _age < bolt.at)
	if _sky.attack == &"" and _age >= _next:
		_sky.attack = &"parry"
		_sky.age = 0.0
	elif _sky.attack != &"":
		_sky.age += dt
		var limit: float = rules.len if _sky.attack == &"parry" else rules.len * .8
		if _sky.age > limit * (1.06 if _sky.attack == &"parry" else 1.08):
			if _sky.attack == &"parry":
				_hazard_damage(&"dive", rules.dive)
			_next = _age + 3.4
			_sky.attack = &""


func _sky_input(action: StringName) -> bool:
	if _mode != &"sky" or _sky.attack != action:
		return false
	var rules: Dictionary = _catalog.tune.storm.sky
	var timing: float = _sky.age / (rules.len if action == &"parry" else rules.len * .8)
	if timing <= rules.window or timing >= (1.04 if action == &"parry" else 1.06):
		return false
	if action == &"parry":
		_sky.attack = &"heavy"
		_sky.age = 0.0
	else:
		_strikes += 1
		_hp = maxf(1.0, _hp - _max_hp * _catalog.tune.storm.half / 3.0 * 1.02)
		_sky.attack = &""
		_next = _age + 4.0
		if _strikes == 3:
			_complete(&"storm", false, 8.8)
	return true


func on_damage(target: StringName, amount: float, details := {}) -> void:
	if is_finished() or _outro >= 0.0 or _mode != &"fight" or amount <= 0.0:
		return
	if _targets.get(target) is int:
		_targets[target] -= 1
		if _targets[target] <= 0:
			_targets.erase(target)
			emit_feedback(&"rescued", {"id": target})
	elif _targets.get(target) is StringName and _brood != null:
		for member in _brood.members:
			if member.get("id") == target and member.get("hp", 0.0) > 0.0:
				var damage := float(member.max_hp) if details.get("heavy", false) else maxf(amount, member.max_hp * .5)
				_brood.strike(member.slot, damage, player.get("position", Vector3.ZERO), details.get("heavy", false), true)
				if member.hp > 0.0:
					_brood.attack_finished(member.slot)
					member.state = &"crumple"
					member.age = 0.0
				break
	elif target == boss_id:
		var t: Dictionary = _catalog.tune
		var scale := 1.0
		match boss_id:
			&"piasa": scale = float(t.piasa.soft if _window > 0.0 else t.piasa.scales)
			&"primordial": scale = float(t.snow.chest if _window > 0.0 else t.snow.hide)
			&"raven": scale = float(t.storm.eye if details.get("eye", false) else t.storm.hide)
		_hp = maxf(0.0, _hp - amount * scale)
		if _hp == 0.0 or (boss_id == &"raven" and _hp < _max_hp * t.storm.half):
			on_kill(target)
	super.on_damage(target, amount, details)
	_refresh()


func on_kill(target: StringName, details := {}) -> void:
	if is_finished() or _outro >= 0.0:
		return
	if _targets.get(target) is StringName:
		_targets.erase(target)
		super.on_kill(target, details)
		return
	if _mode != &"fight" or target != boss_id:
		return
	match boss_id:
		&"wendigo":
			_mode = &"salt"
			_seen.clear()
			_brood = null
			_pounces.clear()
			_targets.clear()
		&"serpent": _complete(&"hudson", false, 6.0)
		&"thunder":
			_hp = _max_hp * .5
			emit_feedback(&"stunned", {"boss": boss_id})
		&"piasa": _complete(&"piasa", false, 5.6)
		&"primordial": _complete(&"snow", false, 5.6)
		&"frogman":
			for item in _targets:
				if _targets[item] is int:
					emit_feedback(&"rescued", {"id": item})
			_complete(&"swamp", true, 6.4)
		&"raven":
			if _hp <= 0.0:
				_hp = _max_hp * _catalog.tune.storm.half * .98
			_mode = &"sky"
			_age = 0.0
			_next = 4.2 + 6.5
			_sky = {"attack": &"", "age": 0.0, "offset": Vector2.ZERO, "shot": 0.0, "bolts": [], "bolt_wait": 7.0}
			var sky: Dictionary = _catalog.tune.storm.sky
			_golden_mount = Dragon.new()
			_golden_mount.setup({"move": sky.speed, "box": Vector2(sky.box[0], sky.box[1])})
			_golden_mount.takeoff(Vector3(0.0, 16.0, 9.0))
	super.on_kill(target, details)
	_refresh()


func _complete(key: StringName, spared: bool, delay: float) -> void:
	var done: Array = progress.get_or_add("done", [])
	var spared_cases: Array = progress.get_or_add("spared", [])
	if key not in done:
		done.append(key)
	spared_cases.erase(key)
	if spared:
		spared_cases.append(key)
	_targets.clear()
	_brood = null
	_pounces.clear()
	_horse.clear()
	emit_feedback(&"case_closed", {"id": key, "spared": spared, "progress": progress})
	var leg := {}
	if key != &"storm" and not context.get("standalone", false):
		leg = {"boss": &"hunts", "arena": &"camp", "task": &"Camp", "walked": true, "mark": null, "progress": progress}
	_begin_exit(delay, leg)


func _status(key: StringName) -> StringName:
	if key in progress.get("spared", []):
		return &"spared"
	if key in progress.get("done", []):
		return &"done"
	if key == &"storm":
		for first in _catalog.initial_cases:
			if first not in progress.get("done", []):
				return &"shut"
	return &"open"


func _refresh() -> void:
	var statuses := {}
	if _mode == &"camp":
		for row: Dictionary in _catalog.cases:
			statuses[row.id] = _status(StringName(row.id))
	set_objective(&"hunt", {"state": _mode, "contract": _case, "cases": statuses,
		"count": _seen.size(), "rods": _rod, "window": _window, "carrying": _carrying,
		"hp": _hp, "targets": _targets, "sky": _sky, "strikes": _strikes, "horse": _horse,
		"flight_mount": _golden_mount.get_state() if _golden_mount != null else {},
		"brood": _brood.get_state() if _brood != null else {}})
