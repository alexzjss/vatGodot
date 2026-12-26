extends RefCounted

const ODDS := {&"drink": 1.5, &"charge": 0.95, &"whiff": 0.6, &"cast": 0.55,
	&"far": 0.9, &"wind": 0.7, &"flee": 0.85}

var wanted: StringName
var seen: StringName
var seen_for := 0.0
var think_in := 0.0
var will_answer := false
var tally := {&"parry": 0.0, &"dodge": 0.0, &"hit": 0.0}
var recent: Array[StringName] = []
var count := 0
var stall_at := -1.0
var stall_for := 0.0
var feint_at := -1.0
var tricked := false
var habit := {}
var moves: Array[StringName] = []
var use := {}
var gain := 1.0
var read_move := false
var prey: StringName
var was_idle := false
var hits_at := 0


func profile(boss) -> Dictionary:
	if boss.squad or boss.aloft or boss.wait > 60.0 or (boss.mode == &"training" and not boss.drill):
		return {}
	return boss.settings.MINDS.get(String(boss.id), {})


func usable(boss, id: StringName) -> bool:
	var attack: Dictionary = boss.entry.attacks.get(String(id), {})
	if attack.is_empty():
		return false
	var distance: float = boss.distance()
	var weights: Array = attack.w
	return boss.phase < weights.size() and weights[boss.phase] > 0 and distance >= attack.range[0] and distance <= attack.range[1] and not (attack.get("roof", false) and boss.below)


func answer(boss, ids: Array) -> bool:
	var eligible: Array[StringName] = []
	var fresh: Array[StringName] = []
	for value: String in ids:
		var id := StringName(value)
		if usable(boss, id):
			eligible.append(id)
			if recent.is_empty() or recent[0] != id:
				fresh.append(id)
	if eligible.is_empty():
		return false
	wanted = boss.choose(fresh if not fresh.is_empty() else eligible)
	boss.wait = minf(boss.wait, boss.age)
	return true


func pick_attack(boss) -> StringName:
	while not boss.queue.is_empty():
		var id := StringName(boss.queue.pop_front())
		var move: Dictionary = boss.entry.attacks.get(String(id), {})
		if not move.is_empty() and not (move.get("roof", false) and boss.below):
			return id
	if wanted != &"":
		var id := wanted
		wanted = &""
		if usable(boss, id):
			return id
	count += 1
	var special := StringName(boss.entry.get("special", ""))
	if boss.phase == boss.final_phase() and count % 6 == 3 and not boss.below and special != &"":
		return special
	var weights := {}
	var total := 0.0
	for key: String in boss.entry.attacks:
		var id := StringName(key)
		if id == special or not usable(boss, id):
			continue
		var move: Dictionary = boss.entry.attacks[key]
		var multiplier := 0.08 if recent.size() > 0 and id == recent[0] else (0.5 if recent.size() > 1 and id == recent[1] else 1.0)
		var weight: float = move.w[boss.phase] * multiplier * taste(boss, id, move)
		weights[id] = weight
		total += weight
	var ticket: float = boss.rng.randf() * total
	for id: StringName in weights:
		ticket -= weights[id]
		if ticket <= 0.0:
			return id
	return StringName(boss.entry.get("fallback", ""))


func drift(boss, distance: float) -> float:
	var mind := profile(boss)
	if mind.is_empty():
		return 2.6 if distance > 5.0 else (0.0 if boss.reactions.brace > 0.0 else (-1.8 if distance < 2.0 else 0.4))
	if distance > mind.keep[1]:
		return mind.pace * (1.25 if distance > mind.keep[1] + 2.0 else 1.0)
	if boss.reactions.brace > 0.0 or boss.cornered():
		return 0.0
	return -1.9 if distance < mind.keep[0] else 0.2


func threat(boss, actor: Dictionary, mind: Dictionary) -> StringName:
	var state := StringName(actor.get("state", "move"))
	var fired: int = actor.get("fired", 0)
	match state:
		&"drink", &"charge":
			return state
		&"dodge":
			if actor.get("tired", 0.0) > 0.0:
				return &"flee"
		&"heavy":
			if fired < 1 and actor.get("charge", 0.0) > 0.22:
				return &"wind"
		&"aim", &"cast", &"beam":
			return &"cast"
	if fired > 0 and (state in [&"heavy", &"attack"] or (state == &"art" and actor.get("art_has_hits", false))):
		if actor.get("time", 0.0) - actor.get("land_time", 0.0) > actor.get("age", 0.0):
			return &"whiff"
	return &"far" if boss.distance() > maxf(6.5, mind.keep[1] + 1.5) else &""


func think(boss, dt: float) -> void:
	var mind := profile(boss)
	if mind.is_empty() or boss.over or boss.cinematic or (boss.mounted() and boss.mount_progress < 1.0):
		return
	var settings: Dictionary = boss.settings.TUNE.mind
	var wit: float = boss.settings.DIFF.wit
	var current := threat(boss, boss.target, mind)
	think_in = maxf(0.0, think_in - dt)
	if current != seen:
		seen = current
		seen_for = 0.0
		will_answer = current != &"" and boss.rng.randf() < ODDS[current] * wit
	if current == &"":
		return
	seen_for += dt
	var delay: float = settings.patience if current == &"far" else (0.1 if current == &"flee" else settings.react / wit)
	if not will_answer or (think_in > 0.0 and current != &"drink") or seen_for < delay:
		return
	will_answer = false
	think_in = settings.rest / wit
	if current == &"drink":
		for key in ["drink", "cast", "far", "whiff"]:
			if answer(boss, mind.get(key, [])):
				return
		boss.wait = minf(boss.wait, boss.age)
	elif current == &"wind" and not boss.huge() and boss.distance() < 4.5 and boss.rng.randf() < mind.slips:
		boss.slip()
	elif current == &"flee":
		for key in ["flee", "far", "whiff"]:
			if answer(boss, mind.get(key, [])):
				return
	else:
		answer(boss, mind.get(String(current), []))


func study(result: StringName) -> void:
	var outcome: StringName = {&"perfect": &"parry", &"guard": &"parry", &"dodge": &"dodge", &"hit": &"hit"}.get(result, &"")
	if outcome == &"":
		return
	for key: StringName in tally:
		tally[key] *= 0.82
	tally[outcome] += 1.0


func sees(boss, key: StringName) -> void:
	if tally.has(key) and boss.distance() < 9.0:
		tally[key] += 0.6


func taste(boss, id: StringName, move: Dictionary) -> float:
	var mind := profile(boss)
	if mind.is_empty():
		return 1.0
	var total: float = tally.parry + tally.dodge + tally.hit + 1.5
	var weight := 1.0
	if move.hits.is_empty() or move.hits.any(func(h: Dictionary) -> bool: return h.kind == "r"):
		weight *= 1.0 + 1.3 * tally.parry / total
	if move.hits.size() > 2:
		weight *= 1.0 + (tally.dodge - 0.4 * tally.parry) / total
	if boss.posture > 60.0 and String(id) in mind.get("wary", []):
		weight *= 1.9
	if health_ratio(boss.target) < 0.35 and String(id) in mind.get("kill", []):
		weight *= 1.7
	return weight


func follow(boss, id: StringName) -> void:
	var mind := profile(boss)
	var options: Array = mind.get("follow", {}).get(String(id), [])
	if options.is_empty() or boss.rng.randf() > mind.link * boss.settings.DIFF.wit:
		return
	var eligible := options.filter(func(key: String) -> bool: return usable(boss, StringName(key)))
	if not eligible.is_empty():
		wanted = StringName(boss.choose(eligible))
		boss.wait *= 0.35


func tell_at(boss, i: int) -> float:
	var move: Dictionary = boss.current_attack
	var hit: Dictionary = move.hits[i]
	if hit.kind == "r" and move.has("tellAt"):
		return move.tellAt
	return maxf(0.02, maxf(hit.t - boss.tune.tell * boss.rate(), (float(move.hits[i - 1].t) if i > 0 else -1.0) + 0.03))


func bait(boss) -> void:
	recent.push_front(boss.attack_id)
	if recent.size() > 3:
		recent.pop_back()
	stall_at = -1.0
	feint_at = -1.0
	var was := tricked
	tricked = false
	var move: Dictionary = boss.current_attack
	if profile(boss).is_empty() or boss.mounted() or move.hits.is_empty() or boss.cinematic or boss.attack_id == StringName(boss.entry.get("special", "")):
		return
	for key in ["leap", "inv", "center", "dial", "listen", "dash"]:
		if move.has(key):
			return
	if boss.distance() >= 7.0:
		return
	var plain := true
	for key in ["cues", "blink", "blinks", "rifts", "lanes", "dives", "bolts", "serpents", "proj", "fan", "rings"]:
		if move.has(key):
			plain = false
			break
	var dodgy: float = tally.dodge / (tally.parry + tally.dodge + tally.hit + 1.5)
	var settings: Dictionary = boss.settings.TUNE.mind
	var wit: float = boss.settings.DIFF.wit
	var rate: float = boss.rate()
	if plain and not was and not boss.huge() and move.hits[0].kind == "p" and boss.rng.randf() < (settings.feint + settings.feinter * dodgy) * wit:
		feint_at = tell_at(boss, 0) + boss.tune.tell * rate * 0.55
		return
	if move.has("fan") or boss.rng.randf() > (settings.odds + settings.dodger * dodgy) * wit:
		return
	var slots: Array[float] = []
	for i in move.hits.size():
		var at := tell_at(boss, i) - 0.02
		if at <= (float(move.hits[i - 1].t) + 0.075 * rate if i > 0 else 0.03):
			continue
		if not move.get("proj", []).any(func(p: Dictionary) -> bool: return at > p.t - boss.tune.tell * rate and at < p.t + 0.05):
			slots.append(at)
	if not slots.is_empty():
		stall_at = boss.choose(slots)
		stall_for = boss.rng.randf_range(settings.hold[0], settings.hold[1])


func timing(boss, dt: float) -> float:
	if feint_at >= 0.0 and boss.attack_time >= feint_at:
		feint_at = -1.0
		var choices: Array[StringName] = []
		for key: String in boss.entry.attacks:
			var id := StringName(key)
			var move: Dictionary = boss.entry.attacks[key]
			if id != boss.attack_id and id != StringName(boss.entry.get("special", "")) and usable(boss, id) and not move.get("center", false) and not move.hits.is_empty():
				choices.append(id)
		if not choices.is_empty() and boss.target.get("state", &"") != &"parry":
			tricked = true
			boss.start_attack(boss.choose(choices))
			return 0.0
	if stall_at < 0.0 or boss.attack_time < stall_at or stall_for <= 0.0:
		return 1.0
	stall_for -= dt
	if boss.target.get("state", &"") == &"dodge":
		stall_for = minf(stall_for, 0.04)
	return 0.06


static func health_ratio(actor: Dictionary) -> float:
	return actor.get("hp", 1.0) / maxf(1.0, actor.get("max_hp", 1.0))


func select_target(boss, player: Dictionary, allies: Array) -> Dictionary:
	var primary := StringName(player.get("id", ""))
	var close: Array[Dictionary] = []
	for actor: Dictionary in allies:
		if actor.get("hp", 0.0) > 0.0 and boss.flat_distance(boss.position, actor.position) < 14.0:
			close.append(actor)
	var all := [player] + close
	var hard: Dictionary = boss.settings.TUNE.hard
	if boss.state == &"idle" and player.get("state", &"") == &"drink":
		prey = primary
	elif boss.state == &"idle" and not was_idle:
		var low := all.filter(func(a: Dictionary) -> bool: return health_ratio(a) < hard.low)
		low.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return health_ratio(a) < health_ratio(b))
		if not low.is_empty() and boss.rng.randf() < hard.finish:
			prey = StringName(low[0].get("id", ""))
		elif not close.is_empty() and boss.rng.randf() < 0.42:
			prey = StringName(boss.choose(close).get("id", ""))
		else:
			prey = primary
	var plain := false
	if boss.state == &"attack":
		var attack: Dictionary = boss.current_attack
		plain = not attack.has("cues") and attack.hits.all(func(h: Dictionary) -> bool: return h.has("s") and not h.get("grab", false))
	if plain:
		var done: int = boss.fired.size()
		if done > hits_at and done < boss.current_attack.hits.size() and boss.rng.randf() < hard.swap:
			var choices := all.filter(func(a: Dictionary) -> bool:
				return StringName(a.get("id", "")) != prey and boss.flat_distance(boss.position, a.get("position", Vector3.ZERO)) < 7.0)
			if not choices.is_empty():
				prey = StringName(boss.choose(choices).get("id", ""))
		hits_at = done
	else:
		hits_at = 0
	was_idle = boss.state == &"idle"
	if was_idle or plain:
		for actor: Dictionary in all:
			if StringName(actor.get("id", "")) == prey:
				return actor
	return player


func fade(boss, dt: float) -> void:
	for key: StringName in habit:
		habit[key] = maxf(0.0, habit[key] - boss.settings.TUNE.habit.forget * dt)


func judge(boss, actor: Dictionary) -> float:
	if boss.entry.get("still", false) or boss.final_phase() < 1 or boss.aloft or boss.mounted():
		return 1.0
	var state := StringName(actor.get("state", ""))
	var key := StringName({&"attack": &"string", &"heavy": &"heavy", &"art": actor.get("art_id", &""),
		&"beam": actor.get("ray_id", &""), &"skill": &"skill"}.get(state, &""))
	if key == &"":
		return 1.0
	var now: float = actor.get("time", 0.0)
	var start: float = now - actor.get("age", 0.0)
	var same: bool = not use.is_empty() and use.key == key and (absf(use.at - start) < 0.02
		or (key == &"string" and actor.get("combo_index", 0) > 0 and now - use.seen < 1.2)
		or (state == &"art" and actor.get("extra", 0) > 0 and now - use.seen < 0.5))
	var settings: Dictionary = boss.settings.TUNE.habit
	if same:
		use.seen = now
	else:
		use = {"key": key, "at": start, "seen": now}
		var known: float = habit.get(key, 0.0)
		for other: StringName in habit:
			if other != key:
				habit[other] *= settings.other
		habit[key] = minf(settings.read[0] + 1.0, known + 1.0)
		moves.push_front(key)
		if moves.size() > 4:
			moves.pop_back()
		var distinct := {}
		for move: StringName in moves:
			distinct[move] = true
		gain = 1.0 + settings.fresh * (distinct.size() - 1)
		read_move = known >= settings.read[boss.stage()]
	if not read_move or boss.state != &"idle" or boss.invulnerable:
		return gain
	if not same:
		if not boss.huge() and boss.rng.randf() < settings.slip:
			boss.slip()
			boss.wait = boss.age + 0.3
			return 0.0
		if answer(boss, profile(boss).get("riposte", [])):
			boss.wait = boss.age + settings.answer
	elif boss.velocity.length() > 6.0:
		return 0.0
	boss.reactions.brace = 0.5
	boss.wait = minf(boss.wait, boss.age + settings.answer)
	boss.publish(&"habit_read", {"move": key, "push": -boss.direction(actor.get("yaw", 0.0)) * 3.0, "hitstop": 0.04})
	return 0.0
