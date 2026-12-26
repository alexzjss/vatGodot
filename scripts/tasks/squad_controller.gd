extends "task_base.gd"

var members: Array[Dictionary] = []
var waves: Array = []
var moves: Array = []
var wave := -1
var pending: Array = []
var token := -1
var last := -1
var aimed := -1
var rest := 1.0
var dwell := 0.0
var player := {}
var suspended := false
var rng := RandomNumberGenerator.new()


func setup(data: Dictionary = {}) -> void:
	super.setup(data)
	members.clear()
	waves.clear()
	for row: Array in data.get("waves", []):
		waves.append(row.filter(_valid_spawn).duplicate(true))
	moves = data.get("moves", []).duplicate(true)
	player = {}
	wave = -1
	pending.clear()
	token = -1
	last = -1
	aimed = -1
	rest = 1.0
	dwell = 0.0
	suspended = false
	rng.seed = int(data.get("seed", 0))
	for i in maxi(0, int(data.get("pool", 4))):
		members.append({"slot": i, "state": &"out", "age": 0.0})


func spawn(spec: Dictionary) -> int:
	if is_finished() or not _valid_spawn(spec):
		return -1
	for m in members:
		if m.state != &"out" or m.get("loose", 0.0) > 0.0:
			continue
		var start: Vector3 = spec.get("from", Vector3.ZERO)
		var goal: Vector3 = spec.get("to", start)
		var tune: Dictionary = spec.get("tune", {})
		var hp: float = spec.get("hp", 0.0)
		var slot: int = m.slot
		m.clear()
		m.merge({"slot": slot, "id": StringName(spec.id), "state": &"enter" if start != goal else &"idle",
			"position": start, "goal": goal, "yaw": _yaw(goal - start), "velocity": Vector3.ZERO,
			"age": 0.0, "hp": hp, "max_hp": hp, "shield": spec.get("shield", false),
			"ring": rng.randf_range(3.9, 5.2), "side": -1 if rng.randf() < 0.5 else 1,
			"tune": tune.duplicate(true), "next": {}, "loose": 0.0, "floor": spec.get("floor", false)})
		emit_feedback(&"spawn", m)
		return slot
	return -1


func _valid_spawn(spec: Variant) -> bool:
	return spec is Dictionary and StringName(spec.get("id", "")) != &"" and spec.get("hp", 0.0) > 0.0


func live_count() -> int:
	return members.filter(_alive).size()


func _alive(m: Dictionary) -> bool:
	return m.state not in [&"out", &"dying", &"blown", &"yield"]


func strike(slot: int, amount: float, from: Vector3, heavy := false, quiet := false) -> float:
	if slot < 0 or slot >= members.size() or amount <= 0.0 or not _alive(members[slot]):
		return 0.0
	var m := members[slot]
	var guarded: bool = m.shield and m.state == &"idle" and m.age > 0.12 and not quiet and absf(wrapf(_yaw(from - m.position) - m.yaw, -PI, PI)) < 1.25
	if guarded:
		if heavy:
			m.shield = false
			m.loose = 4.0
			m.state = &"crumple"
			m.age = 0.0
			m.velocity = -Vector3(sin(m.yaw), 0.0, cos(m.yaw)) * 6.0
			_release(slot)
			emit_feedback(&"disarm", {"slot": slot})
		else:
			amount *= m.tune.get("block", 1.0)
			emit_feedback(&"guard", {"slot": slot})
	on_damage(m.id, amount, {"slot": slot})
	m.hp = maxf(1.0 if m.floor else 0.0, m.hp - amount)
	if m.floor and m.hp <= 1.0:
		m.state = &"yield"
		m.velocity = Vector3.ZERO
		_release(slot)
		emit_feedback(&"yield", {"slot": slot})
	if m.hp <= 0.0:
		m.state = &"blown"
		m.age = 0.0
		if m.shield:
			m.loose = 4.0
		m.shield = false
		m.velocity = _flat(m.position - from).normalized() * (17.0 if heavy else 10.0)
		m.vertical_speed = 5.0 if heavy else 3.6
		m.altitude = 0.35
		_release(slot)
	return amount


func sweep(origin: Vector3, yaw: float, damage: float, heavy: bool, reach: float) -> void:
	for m in members:
		if m.slot != aimed and _alive(m):
			var offset: Vector3 = m.position - origin
			if _flat(offset).length() <= minf(reach, 4.2) + 0.3 and absf(wrapf(_yaw(offset) - yaw, -PI, PI)) <= 1.15:
				strike(m.slot, damage * m.tune.get("beside", 1.0), origin, heavy)


func attack_finished(slot: int) -> void:
	if slot >= 0 and slot == token and members[slot].state == &"attack":
		members[slot].state = &"idle"
		members[slot].age = 0.0
		_release(slot)


func _release(slot: int) -> void:
	if token == slot:
		var gaps: Array = members[slot].tune.get("gap", [[0.3, 0.7]])
		rest = rng.randf_range(gaps[0][0], gaps[0][1])
		token = -1


func _on_step(dt: float) -> void:
	if suspended:
		return
	if pending.is_empty() and live_count() == 0 and not waves.is_empty():
		if wave + 1 == waves.size():
			if not members.any(func(m: Dictionary) -> bool: return m.state == &"blown"):
				finish(&"victory")
				return
		else:
			wave += 1
			pending = waves[wave].duplicate(true)
			emit_feedback(&"wave", {"index": wave})
	while not pending.is_empty() and spawn(pending[0]) >= 0:
		pending.pop_front()
	var point: Vector3 = player.get("position", Vector3.ZERO)
	for m in members:
		_move(m, point, dt)
	var live := members.filter(_alive)
	_choose(live, point, dt)
	for m: Dictionary in live:
		for other: Dictionary in live:
			var delta := _flat(m.position - other.position)
			var d := delta.length()
			if m.slot != other.slot and d > 0.0 and d < 1.5:
				m.position += delta * ((1.5 - d) * 0.5 / d * minf(1.0, dt * 14.0))
		var from_player := _flat(m.position - point)
		var d := from_player.length()
		if m.slot != aimed and d > 0.0 and d < 1.1 and player.get("altitude", 0.0) < 0.5 and player.get("state", &"move") not in [&"dodge", &"chase", &"ult", &"cdash", &"dead"]:
			m.position += from_player * ((1.1 - d) / d)
		if m.state != &"enter":
			m.position = _flat(m.position).limit_length(maxf(0.0, context.get("radius", 20.0) - 0.7))
	_drill(live, point, dt)
	set_objective(&"waves", {"wave": wave, "total": waves.size(), "alive": live.size(), "pending": pending.size()})


func _move(m: Dictionary, point: Vector3, dt: float) -> void:
	m.age += dt
	m.loose = maxf(0.0, m.get("loose", 0.0) - dt)
	match m.state:
		&"enter":
			var d: Vector3 = m.goal - m.position
			m.velocity = m.velocity.lerp(d.normalized() * 5.2, 1.0 - exp(-6.0 * dt))
			m.yaw = _turn(m.yaw, _yaw(m.velocity), 9.0 * dt)
			if d.length() < 0.8:
				m.state = &"idle"
				m.age = 0.0
		&"idle":
			var offset := _flat(m.position - point)
			var distance := offset.length()
			var mine: bool = m.slot == token
			var r: float = m.next.get("from", 2.6) if mine else m.ring
			var angle: float = _yaw(offset) + m.side * (0.10 if mine else 0.30)
			var goal := point + Vector3(sin(angle), 0, cos(angle)) * r
			var speed := 4.2 if mine else clampf(absf(distance - r) * 1.6, 1.0, 3.8)
			m.velocity = m.velocity.lerp(_flat(goal - m.position).normalized() * speed, 1.0 - exp(-7.0 * dt))
			m.yaw = _turn(m.yaw, _yaw(-offset), 7.0 * dt)
			if rng.randf() < dt * 0.25:
				m.side *= -1
			if mine and not m.next.is_empty() and m.age > 0.25:
				if distance < r + 0.9 and distance > r - 2.2:
					_start(m, m.next.id)
				elif m.age > 3.0:
					m.next = {"id": StringName(m.tune.get("rush", "ram")), "from": 6.0}
					if distance < 9.0:
						_start(m, m.next.id)
		&"attack":
			m.velocity *= exp(-13.0 * dt)
		&"crumple":
			m.velocity *= exp(-5.0 * dt)
			if m.age >= 0.5:
				m.state = &"idle"
				m.age = 0.0
		&"blown":
			m.vertical_speed -= 13.0 * dt
			m.altitude += m.vertical_speed * dt
			if m.altitude <= 0.0:
				m.state = &"dying"
				m.age = 0.0
				m.altitude = 0.0
				on_kill(m.id, {"slot": m.slot})
		&"dying":
			m.velocity *= exp(-5.0 * dt)
			if m.age > 2.8:
				m.state = &"out"
		_:
			return
	m.position += m.velocity * dt


func _choose(live: Array, point: Vector3, dt: float) -> void:
	dwell += dt
	if live.is_empty():
		aimed = -1
		return
	var state: StringName = player.get("state", &"move")
	if player.get("duel_locked", false) or state in [&"exec", &"riposte", &"toss", &"suplex", &"passo", &"cast", &"air", &"chase", &"ult", &"wakaze", &"cdash"]:
		return
	if aimed >= 0 and _alive(members[aimed]) and (dwell < 0.45 or state not in [&"move", &"dodge"]):
		return
	var wish: Vector3 = player.get("wish", Vector3.ZERO)
	var best := INF
	var slot := -1
	for m: Dictionary in live:
		var d := _flat(m.position - point)
		var cost := d.length()
		if wish.length_squared() > 0.2:
			cost += absf(wrapf(_yaw(d) - _yaw(wish), -PI, PI)) * 2.6
		cost += (-1.8 if m.slot == aimed else 0.0) + (-1.6 if m.state == &"attack" else (6.0 if m.state == &"enter" else 0.0))
		if cost < best:
			best = cost
			slot = m.slot
	if slot != aimed:
		aimed = slot
		dwell = 0.0
		emit_feedback(&"aim", {"slot": aimed})


func _drill(live: Array, point: Vector3, dt: float) -> void:
	if token >= 0 or moves.is_empty():
		return
	rest -= dt * (2.5 if player.get("state") in [&"charge", &"aim", &"cast", &"beam", &"drink"] else 1.0)
	if rest > 0.0:
		return
	var choice := {}
	var best := INF
	for m: Dictionary in live:
		var d := _flat(m.position - point).length() + (2.0 if m.slot == last else 0.0)
		if m.state == &"idle" and m.age > 0.3 and d < best:
			best = d
			choice = m
	if choice.is_empty():
		return
	var bag: Array[Dictionary] = []
	for move: Dictionary in moves:
		if (not move.get("shield", false) or choice.shield) and move.get("who", choice.id) == choice.id:
			for i in int(move.get("w", 1)):
				bag.append(move)
	if bag.is_empty():
		return
	var move := bag[rng.randi_range(0, bag.size() - 1)]
	token = choice.slot
	last = token
	choice.next = {"id": StringName(move.id), "from": move.get("from", 2.6)}
	choice.age = minf(choice.age, 0.5)


func _start(m: Dictionary, attack: StringName) -> void:
	m.next = {}
	m.state = &"attack"
	m.age = 0.0
	emit_feedback(&"attack", {"slot": m.slot, "attack": attack})


func get_state() -> Dictionary:
	return super.get_state().merged({"wave": wave, "alive": live_count(), "token": token, "aim": aimed, "members": members.duplicate(true)})


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


static func _yaw(v: Vector3) -> float:
	return atan2(v.x, v.z)


static func _turn(from: float, to: float, by: float) -> float:
	return from + clampf(wrapf(to - from, -PI, PI), -by, by)
