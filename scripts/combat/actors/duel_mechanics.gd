class_name DuelMechanics
extends RefCounted

signal event(kind: StringName, data: Dictionary)

const Roster := preload("res://scripts/combat/actors/roster.gd")
const BUTTONS := [&"light", &"heavy", &"dodge", &"parry", &"grab"]
const MIGHT := {
	"0.9": ["square", "blackring", "akademia", "lancer", "cultist", "castle", "muster", "camp", "colray", "colkung", "colallan", "colconnor"],
	"1.08": ["azazel", "mamon", "crono", "trovao", "kansas", "trent", "agouro", "alkor", "bruce", "depths", "shade", "reaper", "sirius", "gadreel", "colbowie", "colclint", "colgracie", "hooded", "guardian"],
	"1.15": ["cronos", "omega", "ritual", "one", "mamonfury", "headmaster", "fallen", "heart", "colazrael", "sata", "rhadamanthus"],
}
const GRADES := [[900, "Atemporal"], [620, "Lendário"], [400, "Selvagem"], [240, "Feroz"], [120, "Limpo"]]

var roster: Roster
var rng := RandomNumberGenerator.new()
var mode: StringName
var contest: Dictionary = {}
var stood := false
var cooldowns: Dictionary
var combo := {"n": 0, "dmg": 0.0, "t": 0.0, "best": 0}


func _init(data: Roster = null, seed_value: int = 0) -> void:
	roster = data if data != null else Roster.new()
	rng.seed = seed_value
	reset()


func reset() -> void:
	mode = &""
	contest = {}
	stood = false
	cooldowns = {"clash": 4.0, "rush": 8.0, "lock": 6.0}
	reset_combo()


func reset_combo() -> void:
	combo.merge({"n": 0, "dmg": 0.0, "t": 0.0}, true)


func combo_scale() -> float:
	var rules: Dictionary = roster.RULES.get("combo", {})
	return maxf(rules.get("least", 1.0), 1.0 - maxf(0.0, combo.n - rules.get("scaleFrom", 0)) * rules.get("scaleBy", 0.0))


func combo_hit(damage: float) -> void:
	combo.n += 1
	combo.dmg += damage
	combo.t = roster.RULES.get("combo", {}).get("keep", 0.0)
	combo.best = maxi(combo.best, combo.n)


static func might(boss_id: StringName) -> float:
	for strength in MIGHT:
		if String(boss_id) in MIGHT[strength]:
			return float(strength)
	return 1.0


static func rate(boss_id: StringName, base: float, top: float) -> float:
	return minf(top, base * might(boss_id))


func wrench(state: Dictionary) -> void:
	state.n += 1
	event.emit(&"wrench", {"n": state.n, "k": state.k, "shake": 0.035 + 0.05 * state.k})


func struggle(state: Dictionary, dt: float, seconds: float, presses: Array, opts: Dictionary = {}) -> float:
	var config: Dictionary = roster.tuning.TUNE.get("struggle", {})
	if config.is_empty() or seconds <= 0.0:
		return state.get("k", 0.0)
	var q: Dictionary = config.squeeze
	var boss_id := StringName(opts.get("boss_id", ""))
	if not state.has("clock"):
		state.merge({"clock": 0.0, "next": _interval(q.every), "squeeze": 0.0, "n": 0})
	state.clock += dt
	if state.clock > state.next:
		state.clock = 0.0
		state.next = _interval(q.every)
		state.squeeze = q["for"]
		event.emit(&"squeeze", {"time": state.squeeze})
	var tight: bool = state.squeeze > 0.0
	state.squeeze = maxf(0.0, state.squeeze - dt)
	var duty: float = q["for"] / ((q.every[0] + q.every[1]) * 0.5 + q["for"])
	var drain: float = opts.get("slip", 0.2) * config.slip
	var average := drain * (1.0 + (float(q.slip) - 1.0) * duty)
	var worth := (average * seconds + 1.0 - float(opts.get("k0", 0.0))) / (rate(boss_id, config.rate, config.top) * seconds) / (1.0 - (1.0 - float(q.press)) * duty)
	var progress: float = state.get("k", 0.0)
	for button in BUTTONS:
		if button in presses:
			progress += worth * (1.0 + float(config.tire) * (0.5 - progress)) * (float(q.press) if tight else 1.0)
			state.k = clampf(progress, 0.0, 1.0)
			wrench(state)
	state.k = clampf(progress - drain * (float(q.slip) if tight else 1.0) * dt, 0.0, 1.0)
	state.left = null if opts.get("open", false) else clampf(1.0 - float(opts.get("t", 0.0)) / seconds, 0.0, 1.0)
	return state.k


func start_lock(boss: Dictionary, altitude: float = 0.0) -> bool:
	var config: Dictionary = roster.tuning.TUNE.get("lock", {})
	if config.is_empty() or mode != &"" or cooldowns.lock > 0.0 or altitude > 0.15:
		return false
	if boss.get("st") != &"attack" or boss.get("big", false) or boss.get("huge", false) or boss.get("mounted", false) or boss.get("beast", false) or boss.get("inv", false):
		return false
	var attack: Dictionary = boss.get("atk", {})
	var hits: Array = boss.get("hits", attack.get("hits", []))
	for i in range(hits.size()):
		var hit: Dictionary = hits[i]
		if hit.get("kind") != &"p" or hit.get("fired", false) or i < int(boss.get("hits_done", 0)):
			continue
		if absf(float(hit.t) - float(boss.get("at", 0.0))) > config.meet:
			return false
		var strength := might(StringName(boss.get("id", "")))
		contest = {"k": 0.5, "t": 0.0, "u": 0.0, "used": false, "n": 0, "might": strength, "period": config.pulse / (1.0 + (strength - 1.0) * 0.6)}
		mode = &"lock"
		cooldowns.lock = config.cool
		event.emit(&"lock_started", {"hitstop": 0.14})
		return true
	return false


func shove() -> bool:
	if mode != &"lock" or contest.t < 0.3:
		return false
	var config: Dictionary = roster.tuning.TUNE.lock
	var good: bool = not contest.used and contest.u >= config.from and contest.u <= config.to
	contest.used = true
	contest.n += 1
	contest.k += config.push if good else -float(config.miss)
	event.emit(&"lock_press", {"good": good, "hitstop": 0.05 if good else 0.0, "shift": 0.12 if good else -0.08})
	return good


func start_rise(boss_id: StringName, altitude: float = 0.0, enabled: bool = true, relic: bool = false) -> bool:
	if not enabled or stood or altitude >= 0.3 or not roster.tuning.TUNE.has("rise"):
		return false
	stood = true
	mode = &"rise"
	contest = {"k": 0.0, "t": 0.0, "boss_id": boss_id, "relic": relic}
	reset_combo()
	event.emit(&"rise_started", {})
	return true


func start_clash(boss_id: StringName, stage: int = 0, relic: bool = false) -> bool:
	var config: Dictionary = roster.tuning.TUNE.get("clash", {})
	if config.is_empty() or mode != &"" or cooldowns.clash > 0.0:
		return false
	mode = &"clash"
	cooldowns.clash = roster.RULES.clash.cool
	contest = {"k": 0.5, "t": 0.0, "clock": 0.0, "surge": 0.0, "n": 0, "stage": stage, "relic": relic,
		"next": _interval(config.surge.every), "rate": rate(boss_id, config.rate, config.top)}
	event.emit(&"clash_started", {})
	return true


func step(dt: float, presses: Array = [], cinematic: bool = false) -> void:
	for key in cooldowns:
		cooldowns[key] = maxf(0.0, cooldowns[key] - dt)
	if combo.n > 0 and not cinematic:
		combo.t -= dt
		if combo.t <= 0.0:
			for grade: Array in GRADES:
				if combo.n >= 5 and combo.dmg >= grade[0]:
					event.emit(&"combo_grade", {"n": combo.n, "damage": roundi(combo.dmg), "grade": grade[1]})
					break
			reset_combo()
	if mode == &"":
		return
	var kind := mode
	contest.t += dt
	match mode:
		&"lock":
			var config: Dictionary = roster.tuning.TUNE.lock
			contest.u += dt / contest.period
			if contest.u > config.to:
				contest.u -= config.to
				contest.used = false
			contest.k -= config.drift * contest.might * 1.15 * dt
			if &"light" in presses or &"heavy" in presses:
				shove()
			if contest.k >= 1.0 or contest.k <= 0.0 or contest.t > config.time:
				var won: bool = contest.k > 0.5
				_finish(kind, {"won": won, "damage": config.dmg if won else config.lose, "posture": config.posture if won else 0.0})
		&"rise":
			var config: Dictionary = roster.tuning.TUNE.rise
			if contest.t < config.wait:
				return
			var elapsed: float = contest.t - config.wait
			var progress := struggle(contest, dt, config.time, presses,
				{"t": elapsed, "slip": config.slip, "boss_id": contest.boss_id})
			if progress >= 1.0:
				_finish(kind, {"won": true, "hp": minf(1.0, config.hp * (1.5 if contest.relic else 1.0)), "safe": config.safe})
			elif elapsed > config.time:
				_finish(kind, {"won": false})
		&"clash":
			_step_clash(dt, presses)


func _step_clash(dt: float, presses: Array) -> void:
	var config: Dictionary = roster.tuning.TUNE.clash
	var rules: Dictionary = roster.RULES.clash
	var u: Dictionary = config.surge
	for button in [&"light", &"heavy", &"skill"]:
		if button in presses:
			contest.k += rules.press
			contest.n += 1
			event.emit(&"clash_press", {"k": contest.k, "n": contest.n})
	contest.clock += dt
	if contest.clock > contest.next:
		contest.clock = 0.0
		contest.next = _interval(u.every)
		contest.surge = u["for"]
		event.emit(&"clash_surge", {})
	var duty: float = u["for"] / ((u.every[0] + u.every[1]) * 0.5 + u["for"])
	var lunge: float = u.push if contest.surge > 0.0 else 1.0
	contest.surge = maxf(0.0, contest.surge - dt)
	contest.k -= (0.75 if contest.relic else 1.0) * rules.press * minf(config.top, contest.rate + config.stage * contest.stage) * (lunge / (1.0 + (u.push - 1.0) * duty) + config.creep * contest.t) * dt
	if contest.k >= 1.0 or contest.k <= 0.0 or contest.t > rules.time:
		var won: bool = contest.k > 0.5
		_finish(&"clash", {"won": won, "damage": rules.win if won else rules.lose, "posture": 20.0 if won else 0.0})


func _finish(kind: StringName, result: Dictionary) -> void:
	mode = &""
	contest = {}
	event.emit(StringName(String(kind) + "_ended"), result)


func _interval(limits: Array) -> float:
	return rng.randf_range(limits[0], limits[1])
