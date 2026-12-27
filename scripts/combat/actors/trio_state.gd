class_name TrioState
extends RefCounted

signal event(kind: StringName, data: Dictionary)
signal flask_started(id: StringName)

const Player := preload("res://scripts/combat/actors/player_state.gd")
const Roster := preload("res://scripts/combat/actors/roster.gd")
const TEAM := [&"shinkai", &"thomas", &"mikhail"]
const DEEP := [&"drink", &"exec", &"ult", &"chase", &"toss", &"suplex", &"wakaze", &"clash", &"rush", &"downed", &"awaken", &"zip", &"riposte", &"air", &"choked"]

var roster: Roster
var heroes: Dictionary = {}
var active_id: StringName
var fallen: Dictionary = {}
var flasks := 0
var striker: StringName
var time := 0.0
var arena_radius := INF
var _rng := RandomNumberGenerator.new()
var _ai: Dictionary = {}
var _rest := 0.0
var _swap := 0.0
var _fall := 0.0
var _turn := 0.0
var _hard: Dictionary


func _init(start: StringName = &"shinkai", data: Roster = null, lineup: Array = [],
		loadouts: Dictionary = {}, upgrades: int = 0, seed_value: int = 0) -> void:
	roster = data if data != null else Roster.new()
	_hard = roster.tuning.TUNE.get("hard", {})
	_rng.seed = seed_value
	if _hard.is_empty() or roster.get_hero(start).is_empty():
		return
	active_id = start
	var enrolled: Array = [start]
	for member in (TEAM if lineup.is_empty() and start in TEAM else lineup):
		if member not in enrolled and not roster.get_hero(member).is_empty():
			enrolled.append(member)
	for i in range(enrolled.size()):
		var id: StringName = enrolled[i]
		var actor := Player.new(id, roster, loadouts.get(id, {}), 0, _rng.randi())
		heroes[id] = actor
		actor.flask_started.connect(flask_started.emit)
		actor.fallen.connect(_fell)
		actor.flasks = 0
		actor.allow_rise = i == 0
		actor.position = Vector3(2.2 if i == 1 else -2.2, 0.0, -0.6) if i > 0 else Vector3.ZERO
		_ai[id] = {"cool": _rng.randf_range(0.3, 1.0), "n": 0, "len": 0, "index": 0, "hit": false, "side": 1 if i == 1 else -1}
	for id in enrolled:
		heroes[id].reserve.assign(enrolled.filter(func(member: StringName) -> bool: return member != id))
	flasks = int(_hard.flask.n) + maxi(0, upgrades)


func active() -> Player:
	return heroes.get(active_id)


func _up(actor: Player) -> bool:
	return actor.hp > 0.0 and actor.id not in fallen


func _fell(id: StringName) -> void:
	fallen[id] = true
	if striker == id:
		_release()
	if id == active_id:
		_fall = 1.1
	event.emit(&"hero_fallen", {"id": id})


func swap(id: StringName, forced: bool = false, boss: Dictionary = {}) -> bool:
	var old := active()
	var next: Player = heroes.get(id)
	if next == null or id == active_id or not _up(next):
		return false
	if not forced and (_swap > 0.0 or old.state in DEEP or old.position.y > 1.2 or boss.get("st") == &"held"):
		return false
	old.allow_rise = false
	if _up(old):
		old.leave_control()
	next.duel.stood = old.duel.stood
	next.allow_rise = true
	_release()
	next.state = &"move"
	active_id = id
	_swap = 0.35
	event.emit(&"hero_swapped", {"from": old.id, "to": id})
	return true


func drink() -> bool:
	var actor := active()
	if actor == null or flasks <= 0 or not actor.start_drink(true):
		return false
	flasks -= 1
	return true


func next_opponent() -> void:
	for id in heroes:
		heroes[id].next_opponent(float(roster.tuning.TUNE.rise.hp) if id in fallen else 0.0)
	fallen.clear()
	_clear_striker()
	_rest = 0.0
	_fall = 0.0


func choose(boss: Dictionary) -> StringName:
	var actor := active()
	if actor == null or boss.is_empty():
		return active_id
	var previous: StringName = boss.get("prey", active_id)
	var st: StringName = boss.get("st", &"idle")
	var at: Vector3 = boss.get("pos", Vector3.ZERO)
	var near: Array[StringName] = []
	for id in heroes:
		if id != active_id and _up(heroes[id]) and _near(heroes[id].position, at) < 14.0:
			near.append(id)
	var all: Array[StringName] = [active_id]
	all.append_array(near)
	if st == &"idle":
		if actor.state == &"drink":
			previous = active_id
		elif boss.get("was_") != &"idle":
			var lowest := &""
			var fraction: float = _hard.low
			for id in all:
				var candidate: Player = heroes[id]
				if _up(candidate) and candidate.hp / candidate.max_hp < fraction:
					lowest = id
					fraction = candidate.hp / candidate.max_hp
			if lowest != &"" and _rng.randf() < _hard.finish:
				previous = lowest
			else:
				previous = near[_rng.randi_range(0, near.size() - 1)] if not near.is_empty() and _rng.randf() < 0.42 else active_id
	var attack: Dictionary = boss.get("atk", {})
	var hits: Array = attack.get("hits", [])
	var plain := st == &"attack" and not attack.has("cues") and not hits.is_empty()
	for hit: Dictionary in hits:
		plain = plain and hit.has("s") and not hit.has("grab")
	if plain:
		var done: int = boss.get("hits_done", 0)
		if done > boss.get("hitsAt", 0) and done < hits.size() and _rng.randf() < _hard.swap:
			var eligible := all.filter(func(id: StringName) -> bool: return id != previous and _near(heroes[id].position, at) < 7.0)
			if not eligible.is_empty():
				previous = eligible[_rng.randi_range(0, eligible.size() - 1)]
		boss.hitsAt = done
	else:
		boss.hitsAt = 0
	boss.was_ = st
	boss.prey = previous if previous in all else active_id
	return boss.prey if st == &"idle" or plain else active_id


func step(dt: float = Player.DT, wish: Vector3 = Vector3.ZERO, held: Dictionary = {}, boss: Dictionary = {}) -> void:
	var actor := active()
	if actor == null:
		return
	time += dt
	_swap = maxf(0.0, _swap - dt)
	if _fall > 0.0:
		_fall -= dt
		if _fall <= 0.0:
			var best := &""
			var health := 0.0
			for id in heroes:
				if id != active_id and _up(heroes[id]) and heroes[id].hp > health:
					best = id
					health = heroes[id].hp
			if best != &"":
				swap(best, true)
				actor = active()
	actor.arena_radius = arena_radius
	actor.flasks = flasks
	if not boss.is_empty():
		boss.team_ready = heroes.size() == TEAM.size() and fallen.is_empty() and _up(actor)
	actor.step(dt, wish, held, boss)
	flasks = actor.flasks
	if actor.state in [&"ult", &"awaken", &"clash", &"downed"]:
		return
	if not boss.is_empty() and not boss.get("solo", false):
		boss.aimed = choose(boss)
	for id in heroes:
		if id != active_id and _up(heroes[id]):
			_ally_step(heroes[id], dt, boss, actor)


func receive(id: StringName, hit: Dictionary) -> StringName:
	var actor: Player = heroes.get(id)
	if actor == null or not _up(actor):
		return &"none"
	if id == active_id:
		return actor.receive(hit)
	if actor.inv > 0.0:
		return &"none"
	var damage: float = float(hit.get("dmg", 0.0)) * roster.tuning.DIFF.dmg * _hard.ally.hurt
	actor.hp = maxf(0.0, actor.hp - damage)
	actor.posture += float(hit.get("post", 0.0))
	var heavy := bool(hit.get("heavy", false))
	actor.inv = 1.3 if heavy else float(roster.tuning.TUNE.player.hurtInv)
	actor.age = 0.0
	actor.state = &"dead" if actor.hp <= 0.0 else (&"fall" if heavy or actor.posture >= 100.0 * _hard.ally.post else &"hurt")
	if actor.state == &"fall":
		actor.posture = 0.0
	if striker == id:
		_release()
	if actor.hp <= 0.0:
		_fell(id)
	return &"hit"


func _ally_step(ally: Player, dt: float, boss: Dictionary, actor: Player) -> void:
	var ai: Dictionary = _ai[ally.id]
	ai.cool -= dt
	ally.age += dt
	ally.inv = maxf(0.0, ally.inv - dt)
	ally.aura = minf(100.0, ally.aura + 1.2 * dt)
	var at: Vector3 = boss.get("pos", actor.position)
	var distance := _near(ally.position, at) - float(boss.get("girth", 0.0))
	var offset := Vector3(at.x - ally.position.x, 0.0, at.z - ally.position.z)
	var speed: float = roster.tuning.TUNE.player.run * ally.attrs.run
	var moving := Vector3.ZERO
	var can_attack: bool = boss.get("hittable", true) and not boss.is_empty() and not boss.get("solo", false) and absf(at.y) < 1.2
	if ally.state == &"attack" and striker == ally.id:
		var heavy: bool = ai.index == 4
		var h := ally.hero
		var contact: float = h.heavy[1] if heavy else h.hits[ai.index] / h.rate
		if ally.age < contact:
			moving = offset.normalized() * clampf((distance - h.stop) / maxf(contact - ally.age, dt), -2.0, 15.0)
		if ally.age >= contact and not ai.hit:
			ai.hit = true
			if can_attack and distance <= float(h.range) + (1.2 if heavy else 0.7):
				var damage: float = (h.heavy[0] if heavy else h.light[ai.index]) * ally.attrs.power * _hard.ally.dmg
				var post: float = (9.0 if heavy else 2.0) * ally.attrs.post * h.get("post", 1.0) * _hard.ally.post
				var hit := {"heavy": heavy, "ally": ally.id}
				var apply_damage: Callable = boss.get("damage", Callable())
				if apply_damage.is_valid():
					apply_damage.call(damage, post, hit)
				else:
					if boss.has("hp"):
						boss.hp = maxf(0.0, boss.hp - damage)
					boss.posture = minf(100.0, boss.get("posture", 0.0) + post)
					if boss.posture >= 100.0 and boss.get("st") != &"broken":
						boss.st = &"broken"
						event.emit(&"guard_broken", {"id": boss.get("id", &"")})
				event.emit(&"ally_hit", {"id": ally.id, "damage": damage, "posture": post})
		var cancel: float = h.heavy[2] if heavy else h.cancel[ai.index] / h.rate
		if ally.age >= cancel or not can_attack:
			ai.n += 1
			if can_attack and time - _turn < 4.0 and ai.n < ai.len and distance < h.range + 2.4:
				_swing(ally, ai, int(ai.n) % 4)
			else:
				ai.cool = _rng.randf_range(0.5, 1.5)
				ally.state = &"move"
				_release()
	elif ally.state in [&"hurt", &"fall"]:
		if ally.age > (1.0 if ally.state == &"fall" else 0.4):
			ally.state = &"move"
	elif ally.state == &"move":
		if can_attack and ai.cool <= 0.0 and (striker == ally.id or (striker == &"" and time >= _rest)):
			if striker == &"":
				striker = ally.id
				_turn = time
			if distance < ally.hero.stop + 2.2:
				ai.n = 0
				ai.len = [2, 3, 4, 4][_rng.randi_range(0, 3)]
				_swing(ally, ai, 4 if _rng.randf() < 0.22 else 0)
			else:
				moving = _go(offset, speed, ally.hero.stop)
		elif can_attack:
			var angle := atan2(-offset.x, -offset.z) + float(ai.side) * 0.3
			var radius: float = _hard.ally.far + float(boss.get("girth", 0.0))
			var point := at + Vector3(sin(angle), 0.0, cos(angle)) * radius
			moving = _go(point - ally.position, speed, 0.2)
		else:
			if striker == ally.id:
				_release()
			var forward := Vector3(sin(actor.yaw), 0.0, cos(actor.yaw))
			var point: Vector3 = actor.position - forward * 1.4 + Vector3(forward.z, 0.0, -forward.x) * (3.2 * ai.side)
			moving = _go(point - ally.position, speed * 1.12, 0.3)
	if can_attack and offset != Vector3.ZERO:
		ally.yaw = rotate_toward(ally.yaw, atan2(offset.x, offset.z), 9.0 * dt)
	ally.velocity = ally.velocity.lerp(moving, 1.0 - exp(-9.0 * dt))
	ally.position += ally.velocity * dt
	var flat := Vector2(ally.position.x, ally.position.z).limit_length(arena_radius)
	ally.position.x = flat.x
	ally.position.z = flat.y


func _swing(ally: Player, ai: Dictionary, index: int) -> void:
	ally.state = &"attack"
	ally.age = 0.0
	ally.clip = &"heavy" if index == 4 else StringName("l%d" % (index + 1))
	ai.index = index
	ai.hit = false
	event.emit(&"ally_attack", {"id": ally.id, "clip": ally.clip})


func _release() -> void:
	_clear_striker()
	var rest: Array = _hard.ally.rest
	_rest = time + _rng.randf_range(rest[0], rest[1])


func _clear_striker() -> void:
	var ally: Player = heroes.get(striker)
	if ally != null and ally.state == &"attack":
		ally.state = &"move"
		ally.clip = &""
		ally.age = 0.0
	striker = &""


func _go(offset: Vector3, speed: float, stop: float) -> Vector3:
	offset.y = 0.0
	return offset.normalized() * minf(speed, maxf(0.0, offset.length() - stop) * 4.0)


func _near(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
