class_name PlayerCombatState
extends RefCounted

signal event(kind: StringName, data: Dictionary)
signal flask_started(id: StringName)
signal fallen(id: StringName)

const Roster := preload("res://scripts/combat/actors/roster.gd")
const Duel := preload("res://scripts/combat/actors/duel_mechanics.gd")
const Forma := preload("res://scripts/combat/actors/forma_state.gd")
const Ultimate := preload("res://scripts/combat/actors/ultimates.gd")
const Tuning := preload("res://scripts/combat/actors/tuning.gd")
const DT := 1.0 / 120.0
const SAFE := [&"chase", &"ult", &"clash", &"rush", &"air", &"toss", &"suplex", &"melt", &"drop", &"plunge", &"choked"]
const LOCKED := [&"drink", &"hurt", &"fall", &"dead", &"downed", &"chase", &"ult", &"clash", &"rush", &"awaken", &"toss", &"suplex", &"melt", &"plunge", &"choked", &"zip"]
const START_SKILLS := {
	"shinkai": [&"indra", &"manto", &"passo"], "thomas": [&"chute", &"incons", &"esquivaD"],
	"mikhail": [&"hound", &"dandelion", &"windblade"], "kaizerluz": [&"alvorada", &"feixesol", &"graca"],
}
const START_TRAITS := {"shinkai": "katana", "thomas": "hatchet", "mikhail": "rubra", "kaizerluz": "aurora"}

var roster: Roster
var duel: Duel
var forma: Forma
var ultimate: Ultimate
var id: StringName
var hero: Dictionary
var attrs: Dictionary
var skills: Dictionary
var arts: Dictionary
var equipped: Array
var kit: Dictionary
var valid: bool
var position := Vector3.ZERO
var velocity := Vector3.ZERO
var yaw := 0.0
var clock := 0.0
var age := 0.0
var state: StringName = &"move"
var clip: StringName
var hp := 0.0
var max_hp := 0.0
var aura := 0.0
var stamina := 0.0
var posture := 0.0
var inv := 0.0
var riposte := 0.0
var flasks := 0
var sick := 0
var sick_time := 0.0
var buffs: Dictionary = {}
var cooldowns: Dictionary = {}
var zen := 0.0
var zen_ready := false
var allow_rise := true
var arena_radius := INF
var reserve: Array[StringName] = []
var target: Dictionary = {}

var _tune: Dictionary
var _rules: Dictionary
var _diff: Dictionary
var _combo := 0
var _combo_until := 0.0
var _delay_at := 0.0
var _light := 0
var _cancel := 0.0
var _rate := 1.0
var _charge := 0.0
var _level := 0
var _fired := 0
var _rest := 0.0
var _parry_at := -99.0
var _parry_ok := false
var _parry_window := 0.0
var _opened_at := -99.0
var _dodged_at := -99.0
var _dodge_row := 0
var _dodge_ok := false
var _direction := Vector3.ZERO
var _pending: Dictionary = {}
var _queued: Dictionary = {}
var _art: Dictionary = {}
var _art_id: StringName
var _art_event := 0
var _skill: Dictionary = {}
var _skill_id: StringName
var _skill_used: Dictionary = {}
var _grab_cool := 0.0
var _hold: Dictionary = {}
var _hazards: Array[Dictionary] = []
var _flask_heal := 0.0
var _flask_at := 0.0
var _flask_end := 0.0
var _buff_tick := 0.0
var _ray_charge := 0.0
var _ray_age := 0.0
var _ray_tick := 0.0
var _stored := 0
var _absorb := 0.0
var _surge := 0.0
var _foresee := false
var _skill_hold := false
var _alt_velocity := 0.0
var _veins := 0
var _ray_released := false
var _seeds := 0
var _hound_from := Vector3.ZERO
var _hound_to := Vector3.ZERO
var _hound_hit := false


func _init(hero_id: StringName = &"shinkai", data: Roster = null, loadout: Dictionary = {}, flask_upgrades: int = 0, seed_value: int = 0) -> void:
	roster = data if data != null else Roster.new()
	id = hero_id
	kit = loadout
	_tune = roster.tuning.TUNE
	_rules = roster.RULES
	_diff = roster.tuning.DIFF
	var sheet := roster.get_hero(id)
	valid = not sheet.is_empty() and _tune.has_all(["player", "aura", "hard"]) and _rules.has("stamina")
	if not valid:
		return
	var moves: StringName = loadout.get("moves", sheet.moves)
	hero = roster.tuning.MOVES.get(moves, roster.tuning.MOVES[sheet.moves]).duplicate()
	hero.merge(sheet if moves == StringName(sheet.moves) else sheet.tune, true)
	hero.merge(loadout.get("tune", {}), true)
	hero["moves"] = moves
	hero["trait"] = loadout.get("weapon", START_TRAITS.get(id, ""))
	attrs = sheet.attr
	for key in ["range", "stop"]:
		hero[key] *= attrs.reach
	hero.rate *= attrs.speed
	arts = roster.arts_of(id, moves)
	skills = roster.skills_of(id)
	equipped = loadout.get("skills", START_SKILLS.get(id, []))
	max_hp = roundf(_tune.player.hp * attrs.vigor)
	hp = max_hp
	aura = _tune.aura.start
	stamina = _rules.stamina.max
	flasks = int(_tune.hard.flask.n) + maxi(0, flask_upgrades)
	duel = Duel.new(roster, seed_value)
	forma = Forma.new(roster)
	ultimate = Ultimate.new(roster)
	duel.event.connect(_duel_event)
	forma.event.connect(_forma_event)
	ultimate.event.connect(_ultimate_event)


func queue_action(action: StringName) -> void:
	if valid:
		_queued[action] = clock + float(_tune.input.buffer)


func playback_rate(as_ally: bool = false) -> float:
	if as_ally:
		return float(hero.rate) if state == &"attack" and clip != &"heavy" else 1.0
	return _rate if state in [&"attack", &"heavy", &"art"] else 1.0


func step(dt: float = DT, wish: Vector3 = Vector3.ZERO, held: Dictionary = {}, boss: Dictionary = {}) -> void:
	if not valid or state == &"dead":
		return
	target = boss
	var direction := Vector3(wish.x, 0.0, wish.z).limit_length()
	clock += dt
	age += dt
	inv = maxf(0.0, inv - dt)
	riposte = maxf(0.0, riposte - dt)
	_grab_cool = maxf(0.0, _grab_cool - dt)
	var presses: Array = _presses()
	var contained := duel.mode != &"" or ultimate.active or forma.transforming or state == &"choked"
	duel.step(dt, presses if contained else [], ultimate.active or forma.transforming)
	forma.forma_step(dt, _skip_pressed(presses) if forma.transforming else false, contained)
	ultimate.step(dt, presses)
	if contained:
		if state == &"choked":
			_step_hold(dt, presses)
		_queued.clear()
		return
	_resources(dt)
	_actions(direction, held)
	match state:
		&"move":
			_on_foot(dt, direction)
		&"attack", &"heavy", &"art", &"riposte":
			_attacking(dt, held)
		&"dodge":
			_dodging(dt)
		&"toss":
			_toss_step(dt, direction)
		&"parry":
			_face(16.0 * dt)
			_brake(9.0, dt)
			if age > float(_tune.parry.recover) + (-0.06 if _parry_ok else 0.02):
				_transition(&"move")
		&"charge":
			_charge_aura(dt, held)
		&"drink":
			_drinking(dt, direction)
		&"cast", &"passo", &"beam", &"aim":
			_skill_step(dt, direction, held)
		&"cdash":
			velocity = _toward() * float(_rules.dash.speed)
			if age >= _rules.dash.time or _distance() <= _rules.dash.stop:
				_transition(&"move")
		&"hop":
			_on_foot(dt, direction)
			if age >= _tune.jump.coil and _fired == 0:
				_fired = 1
				_alt_velocity = _tune.jump.up
		&"hurt", &"fall":
			_brake(5.0 if state == &"fall" else 8.0, dt)
			if age > (0.95 if state == &"fall" else 0.34):
				_transition(&"move")
	if not _pending.is_empty():
		_pending.left -= dt
		if _pending.left <= 0.0:
			var hit := _pending
			_pending = {}
			_take_hit(hit)
	position += velocity * dt
	if _alt_velocity != 0.0 or position.y > 0.0:
		var jump: Dictionary = _tune.jump
		_alt_velocity = maxf(-jump.cap, _alt_velocity - (jump.rise if _alt_velocity > 0.0 else jump.fall) * dt)
		position.y = maxf(0.0, position.y + _alt_velocity * dt)
		if position.y <= 0.0 and _alt_velocity < 0.0:
			_alt_velocity = 0.0
			if state == &"hop":
				_transition(&"move")
	var flat := Vector2(position.x, position.z).limit_length(arena_radius)
	position.x = flat.x
	position.z = flat.y


func _presses() -> Array:
	var presses := []
	for action in _queued.keys():
		if _queued[action] < clock:
			_queued.erase(action)
		else:
			presses.append(action)
	return presses


func _take(action: StringName) -> bool:
	return _queued.erase(action)


func _skip_pressed(presses: Array) -> bool:
	return &"light" in presses or &"heavy" in presses or &"dodge" in presses


func _transition(next: StringName, animation: StringName = &"") -> void:
	state = next
	clip = animation
	age = 0.0
	_fired = 0
	if next != &"move" or animation != &"":
		event.emit(&"action", {"state": state, "clip": clip})


func _busy() -> bool:
	match state:
		&"attack", &"heavy", &"art":
			return age < _cancel
		&"riposte":
			return age < 0.55
		&"dodge":
			return age < _tune.dodge.cancel
		&"parry":
			return age < _tune.parry.recover and not _parry_ok
		&"cast", &"beam", &"aim":
			return true
		&"passo":
			return age < _skill.get("next", 0.0)
		&"cdash":
			return age < 0.06
	return false


func _actions(wish: Vector3, held: Dictionary) -> void:
	if state in LOCKED:
		return
	var busy := _busy()
	var defend: bool = not busy or state == &"attack" or (state == &"heavy" and age < 0.3) or (state == &"parry" and age > 0.12) or (state == &"dodge" and hero.get("element") == "Wind" and age > 0.2 and _dodge_row < 2)
	var spent: bool = (state == &"heavy" and _fired > 0) or (state == &"art" and _fired >= _art.get("hits", []).size() and age > 0.02)
	var can_cancel: bool = spent and (forma.remaining > 0.0 or aura >= _rules.cost.cancel)
	if (defend or can_cancel) and state != &"riposte" and _take(&"parry"):
		if not defend and forma.remaining <= 0.0:
			aura -= _rules.cost.cancel
		start_parry()
		return
	if state == &"dodge" and age > 0.015 and age < 0.32 and _lean(wish) in [&"none", &"fwd"] and _distance() > 2.9 and _take(&"dodge"):
		if tire(_rules.stamina.dash):
			_transition(&"cdash", &"cdash")
		return
	if (defend or can_cancel) and not (state == &"parry" and age < 0.06) and _take(&"dodge"):
		if start_dodge(wish) and not defend and forma.remaining <= 0.0:
			aura -= _rules.cost.cancel
		return
	if riposte > 0.0 and age > 0.06 and state != &"riposte" and (_take(&"light") or _take(&"heavy")):
		_queued.erase(&"heavy")
		riposte = 0.0
		_transition(&"riposte", &"riposte")
		return
	var free := not busy or state in [&"attack", &"parry"]
	if free and (_take(&"ult") or (held.get("charge", false) and _take(&"skill"))) and start_ultimate(kit.get("ult", &"")):
		return
	if free and (_take(&"awaken") or (hero.has("form") and held.get("charge", false) and _take(&"heavy"))) and start_forma():
		return
	if busy:
		return
	if _take(&"flask") and start_drink():
		return
	for i in range(equipped.size()):
		if _take(StringName("slot%d" % i)) and cast_skill(skill_at(i)):
			return
	if _take(&"skill") and cast_skill(skill_at(0)):
		return
	if position.y <= 0.0 and _take(&"jump") and tire(_rules.stamina.leap):
		_transition(&"hop", &"jumpCoil")
		return
	if _take(&"grab") and _grab_cool <= 0.0:
		_grab_cool = _rules.grab.cool
		start_art(&"grab", {"clip": "grab", "hits": [], "cancel": 0.7, "reach": 2.6, "grab": true})
		return
	if _take(&"heavy"):
		var count := _light + 1 if state == &"attack" else ((4 if _combo == 0 and _light == 3 else _combo) if clock < _combo_until else 0)
		var side := _lean(wish) in [&"side", &"back"]
		var next: StringName = [&"", &"brk", &"sweep" if side else &"launch", &"storm" if side else &"blast", &"finale"][count]
		if next != &"" and start_art(next):
			return
		_combo = 0
		_level = 0
		_charge = 0.0
		_rate = hero.get("slow", 1.0)
		_cancel = hero.heavy[2] / _rate
		_transition(&"heavy", &"heavy")
		return
	if _take(&"light"):
		if clock >= _combo_until:
			_combo = 0
		if state == &"cdash" and start_art(&"run"):
			return
		if _combo == 0 and state != &"attack":
			if (state == &"dodge" or clock - _dodged_at < float(_tune.dodge.time) + 0.16) and start_art(&"dodgeAtk"):
				return
			if _lean(wish) == &"back" and start_art(&"retreat"):
				return
			if _lean(wish) == &"fwd" and _distance() > 3.6 and velocity.length() > 4.0 and start_art(&"run"):
				return
		if _combo == 2 and _delay_at > 0.0 and clock >= _delay_at and start_art(&"delay"):
			return
		_light = _combo
		_rate = hero.rate * _haste()
		_cancel = hero.cancel[_light] / _rate
		_delay_at = clock + _cancel + 0.18 if _light == 1 else 0.0
		_combo = (_light + 1) % 4
		_combo_until = clock + _cancel + 0.42
		_transition(&"attack", StringName("l%d" % (_light + 1)))
		return
	if held.get("charge", false) and state != &"charge" and (aura < 100.0 or not zen_ready):
		_transition(&"charge", &"charge")


func _attacking(dt: float, held: Dictionary) -> void:
	match state:
		&"attack":
			var contact: float = hero.hits[_light] / _rate
			_approach(dt, contact, 2.6)
			if _fired == 0 and age >= contact:
				_fired = 1
				_settle(false)
				_combo_until = clock + _cancel - age + 0.42
				var last := _light == 3
				var shape: Dictionary = roster.SHAPE.get(hero.get("moves", roster.get_hero(id).moves), {})
				var detail: Dictionary = shape.get("l%d" % (_light + 1), {}).duplicate()
				detail.merge({"heavy": last, "react": &"light" if last else &"poke"})
				if strike(hero.light[_light], 5.0 if last else 2.4, detail) and forma.active().get("twice", false):
					strike(hero.light[_light], 0.0, {"echo": true, "range": hero.range})
			if age > _cancel + 0.18:
				_transition(&"move")
		&"heavy":
			var contact: float = hero.heavy[1] / _rate
			if age >= 0.25 and age < contact - 0.06 and held.get("heavy", false) and _charge < _rules.heavy.max:
				age -= dt
				_charge += dt
				var levels: Array = _rules.heavy.levels
				if _level < levels.size() and _charge >= levels[_level]:
					_level += 1
					event.emit(&"heavy_charge", {"level": _level})
				_brake(14.0, dt)
				return
			_approach(dt, contact, 4.0)
			if _fired == 0 and age >= contact:
				_fired = 1
				_settle(true)
				if _distance() < 3.8 and duel.start_lock(target, position.y):
					_transition(&"clash", &"parry")
					_pending = {}
					return
				var hit := strike(hero.heavy[0] * _rules.heavy.dmg[_level], 11 + _level * 5, {"heavy": true, "range": hero.range + 0.5, "react": &"break"})
				if not hit:
					_cancel = maxf(_cancel, 0.86 / _rate + _tune.whiff)
					velocity += Vector3(sin(yaw), 0.0, cos(yaw)) * 2.2
			if age > _cancel + 0.18:
				_transition(&"move")
		&"riposte":
			_approach(dt, 0.13, 7.0)
			if _fired == 0 and age >= 0.14:
				_fired = 1
				strike(95.0, 12.0, {"heavy": true, "range": 6.0, "hs": _tune.hitstop.riposte})
			if _fired == 1 and age >= 0.44:
				_fired = 2
				strike(55.0, 6.0, {"heavy": true, "range": 6.0, "hs": 0.08})
			if age > 0.85:
				_transition(&"move")
		&"art":
			_art_step(dt)


func start_art(art_id: StringName, data: Dictionary = {}) -> bool:
	_art = arts.get(art_id, {}) if data.is_empty() else data
	if _art.is_empty():
		return false
	_art_id = art_id
	_art_event = 0
	_rate = float(_art.get("rate", 1.0)) * _haste()
	_cancel = float(_art.get("cancel", 0.8)) / _rate
	_combo = _art.get("next", 0)
	_combo_until = clock + _cancel + 0.42 if _combo > 0 else 0.0
	_delay_at = 0.0
	_transition(&"art", StringName(_art.get("clip", art_id)))
	return true


func _art_step(dt: float) -> void:
	var hits: Array = _art.get("hits", [])
	var timeline: Array = _art.get("ev", [])
	var local_time := age * _rate
	if _art_id == &"hound":
		_hound_step(dt, local_time)
		if age > _cancel:
			_transition(&"move")
		return
	var contact: float = hits[0].t if not hits.is_empty() else (0.2 if _art.has("grab") else 0.3)
	var reach: float = _art.get("reach", 0.0)
	var rush: Array = _art.get("rushIn", [])
	if rush.size() >= 4 and local_time >= rush[0] and local_time < rush[1]:
		_face(16.0 * dt)
		velocity = _toward() * clampf((_distance() - float(rush[3])) * 14.0, 0.0, rush[2])
	elif _art.has("back") and local_time > 0.06 and local_time < contact:
		_brake(14.0, dt)
		velocity -= _toward() * float(_art.back) * 9.0 * dt
	else:
		_approach(dt, contact / _rate, reach, 0.62 if _art.has("grab") else 1.0)
	while _art_event < timeline.size() and local_time >= float(timeline[_art_event][0]):
		event.emit(&"art_effect", {"id": _art_id, "index": _art_event, "at": timeline[_art_event][0]})
		_art_event += 1
	while _fired < hits.size() and local_time >= float(hits[_fired].t):
		var hit: Dictionary = hits[_fired]
		_fired += 1
		strike(float(hit.get("dmg", 0.0)), float(hit.get("post", 0.0)), hit)
	if _art.has("grab") and _fired == 0 and local_time >= 0.2:
		_fired = 1
		if not target.is_empty() and _distance() <= _rules.grab.range and target.get("hittable", true):
			if not target.get("movable", not target.get("huge", false)) or target.get("airborne", false) or (target.get("st") == &"attack" and not target.get("open", false)):
				velocity = -_toward() * 9.0
				_transition(&"hurt", &"hurt")
				event.emit(&"grab_refused", {"id": _art_id})
			else:
				target.st = &"held"
				event.emit(&"grab_connected", {"id": _art_id, "grab": _art.grab})
				_transition(&"toss", &"toss")
			return
	if age > _cancel + 0.12:
		_transition(&"move")


func strike(damage: float, guard_damage: float, hit: Dictionary = {}) -> bool:
	var reach: float = hit.get("range", hero.range)
	var heavy: bool = bool(hit.get("heavy", false))
	var ranged := reach >= Tuning.FAR
	var raw: bool = hit.get("raw", false)
	var echo: bool = hit.get("echo", false)
	var plain := not raw and not echo and not ranged and state not in [&"skill", &"ult", &"suplex", &"melt", &"wakaze", &"beam"] and not (state == &"art" and bool(_art.get("special", false)))
	if target.is_empty() or not target.get("hittable", true):
		return false
	var infusion := &"indra" if on(&"indra") else (&"graca" if on(&"graca") else &"")
	if infusion != &"":
		reach += skills[infusion].reach
		damage *= skills[infusion].dmg
		guard_damage *= skills[infusion].post
	if not raw and _distance() > reach + 0.75:
		return false
	guard_damage *= hero.get("post", 1.0)
	if plain:
		var player := _trait_state()
		var modifier := roster.tuning.trait_blow(player, target, {"d": _distance(), "range": reach, "heavy": heavy})
		_opened_at = player.openedAt
		damage *= modifier.dmg
		guard_damage *= modifier.post
	if not raw:
		damage *= attrs.ranged if ranged else attrs.power
		if not ranged:
			guard_damage *= attrs.post
		damage *= duel.combo_scale()
	damage *= forma.damage_multiplier() * _boost()
	if on(&"tsukuyomi"):
		damage *= skills.tsukuyomi.hurt
		guard_damage *= skills.tsukuyomi.post
	duel.combo_hit(damage)
	_deal(target, damage, guard_damage, hit)
	if plain:
		gain(_tune.aura.heavy if heavy else _tune.aura.light)
		var player := _trait_state()
		roster.tuning.trait_landed(player, target, {"heavy": heavy})
		hp = player.hp
		aura = player.energy
		_on_blow(heavy)
	return true


func _trait_state() -> Dictionary:
	return {"H": {"trait": hero.get("trait"), "attr": attrs}, "time": clock, "openedAt": _opened_at, "dodgedAt": _dodged_at,
		"st": state, "lvl": _level, "hp": hp, "maxHp": max_hp, "energy": aura, "pos": position,
		"g": {"combo": duel.combo, "boss": target, "addHaz": _add_hazard}}


func _add_hazard(value: Dictionary) -> void:
	_hazards.append(value)


func _deal(boss: Dictionary, damage: float, guard_damage: float, hit: Dictionary) -> void:
	var callback: Callable = boss.get("damage", Callable())
	if callback.is_valid():
		callback.call(damage, guard_damage, hit)
	else:
		if boss.has("hp"):
			boss.hp = maxf(0.0, boss.hp - damage)
		boss.posture = minf(100.0, boss.get("posture", 0.0) + guard_damage)
		if boss.posture >= 100.0 and boss.get("st") != &"broken":
			boss.st = &"broken"
			event.emit(&"guard_broken", {"id": boss.get("id", &"")})
	event.emit(&"hit", {"damage": damage, "posture": guard_damage, "id": id, "hit": hit})


func start_parry() -> void:
	var rules: Dictionary = _tune.parry
	_parry_window = rules.perfect * attrs.window * _diff.win
	if on(&"clareza"):
		_parry_window *= skills.clareza.window
	if clock - _parry_at < rules.spamWindow and not _parry_ok:
		_parry_window *= rules.spamScale
	_parry_at = clock
	_parry_ok = false
	_transition(&"parry", &"parry")
	if not _pending.is_empty():
		var hit := _pending
		_pending = {}
		if hit.get("kind") == &"p":
			_perfect(hit)
		else:
			_take_hit(hit)


func perfect_window() -> float:
	return _parry_window


func receive(hit: Dictionary) -> StringName:
	if not valid or state in [&"dead", &"downed"]:
		return &"none"
	var kind: StringName = hit.get("kind", &"p")
	if kind == &"r" and on(&"tsukuyomi"):
		kind = &"p"
	if state == &"dodge" and iframe():
		if not _dodge_ok:
			_dodge_ok = true
			var reflex := _reflex()
			var dodge: Dictionary = _tune.dodge
			if age <= float(dodge.slip) * reflex * minf(1.0, pow(dodge.again.guard, _dodge_row)):
				_opened_at = clock
				event.emit(&"perfect_dodge", {"slow": dodge.perfectSlow, "time": dodge.perfectSlowFor})
			if forma.active().has("late"):
				target.late = forma.active().late
			_dodge_row = -1
		return &"dodge"
	if iframe():
		if state == &"art" and _art_id == &"hound":
			if not _hound_hit:
				_hound_hit = true
				_opened_at = clock
			return &"dodge"
		return &"none"
	if (kind == &"p" and state == &"parry" and clock - _parry_at <= _parry_window) or (kind == &"r" and _absorb > 0.0 and target.get("storm", false)):
		_perfect(hit)
		return &"perfect"
	if kind == &"p" and state == &"parry" and clock - _parry_at <= _tune.parry.guard:
		hp = maxf(1.0, hp - float(hit.get("dmg", 0.0)) * _tune.parry.chip * _diff.dmg)
		_knock(hit, 0.5)
		event.emit(&"guard", {"hitstop": 0.07})
		return &"guard"
	if _foresee:
		_foresee = false
		return &"dodge"
	if _pending.is_empty():
		_pending = hit.duplicate()
		_pending.kind = kind
		_pending.left = _tune.parry.late
	return &"hit"


func _perfect(hit: Dictionary) -> void:
	_parry_ok = true
	_opened_at = clock
	if _absorb > 0.0:
		_stored = mini(int(skills.get("absorve", {}).get("max", 0)), _stored + 1)
	gain(_tune.parry.aura)
	stamina = minf(_rules.stamina.max, stamina + _rules.stamina.perfect)
	_transition(&"parry", &"parryHit")
	age = 0.1
	var finisher: bool = bool(hit.get("fin", false))
	if finisher:
		riposte = _tune.parry.riposteWindow
	if on(&"clareza"):
		_foresee = true
	var counter: Callable = target.get("parried", Callable())
	if counter.is_valid():
		counter.call(hit)
	elif not target.is_empty():
		var lightning: bool = hero.get("element") == "Lightning"
		_deal(target, 14.0 if lightning else 0.0, 26.0 if finisher else 13.0, {"parry": true})
	event.emit(&"perfect_parry", {"finisher": finisher, "hitstop": _tune.hitstop.perfectFinisher if finisher else _tune.hitstop.perfect})


func _take_hit(hit: Dictionary) -> void:
	if inv > 0.0:
		return
	if hit.get("grab") is Dictionary:
		start_grapple(hit.grab)
		return
	var damage: float = float(hit.get("dmg", 0.0)) * _diff.dmg
	if state == &"charge":
		damage *= _rules.charge.extraDamage
	if on(&"dente") and _distance() < skills.dente.r:
		damage *= skills.dente.ward
	hp = maxf(0.0, hp - damage)
	_combo = 0
	_combo_until = 0.0
	riposte = 0.0
	duel.reset_combo()
	_knock(hit, 1.0)
	if state == &"drink":
		event.emit(&"flask_interrupted", {"id": id})
	event.emit(&"hurt", {"damage": damage, "hitstop": _tune.hitstop.hurt})
	if hit.has("post"):
		posture = minf(100.0, posture + float(hit.post))
		if posture >= 100.0:
			posture = 0.0
			hit = hit.duplicate()
			hit.heavy = true
			event.emit(&"guard_broken", {"id": id})
	if hp > 0.0 and on(&"incons") and state != &"drink":
		inv = _tune.player.hurtInv
		return
	if hp <= 0.0:
		if duel.start_rise(StringName(target.get("id", "")), position.y, allow_rise, kit.get("relic", "") == "aureola"):
			_transition(&"downed", &"die")
			inv = 99.0
			velocity = Vector3.ZERO
		else:
			_die()
	elif hit.get("heavy", false):
		_transition(&"fall", &"fall")
		inv = 1.35
	else:
		_transition(&"hurt", &"hurt")
		inv = _tune.player.hurtInv


func _knock(hit: Dictionary, amount: float) -> void:
	var source: Vector3 = hit.get("src", target.get("pos", position))
	var away := position - source
	away.y = 0.0
	velocity = away.normalized() * float(_tune.knock.heavy if hit.get("heavy", false) else _tune.knock.light) * amount


func _die() -> void:
	hp = 0.0
	_transition(&"dead", &"die")
	fallen.emit(id)


func iframe() -> bool:
	if inv > 0.0 or state in SAFE or ultimate.active:
		return true
	if state == &"passo":
		return age <= _skill.get("safe", 0.0)
	if state == &"art" and _art.get("inv") is Array:
		return age * _rate >= _art.inv[0] and age * _rate <= _art.inv[1]
	if state == &"dodge":
		var d: Dictionary = _tune.dodge
		var window := maxf(d.again.least, d.iEnd * pow(d.again.guard, maxi(0, _dodge_row)) * _diff.slip)
		window *= (1.12 if hero.get("element") == "Wind" else 1.0) * _reflex()
		return age >= d.iStart and age <= window
	return false


func start_dodge(wish: Vector3) -> bool:
	var config: Dictionary = _tune.dodge.again
	var row := 0 if clock - _dodged_at >= config.rest else mini(config.max, _dodge_row + 1)
	if not tire(_rules.stamina.dodge * attrs.dodge * (1.0 + float(config.cost) * row)):
		return false
	var forward := Vector3(sin(yaw), 0.0, cos(yaw))
	_direction = wish.normalized() if wish.length_squared() >= 0.05 else -forward
	var a := _direction.dot(forward)
	var b := _direction.dot(Vector3(forward.z, 0.0, -forward.x))
	var animation := (&"dodgeF" if a > 0.0 else &"dodgeB") if absf(a) > absf(b) else (&"dodgeL" if b > 0.0 else &"dodgeR")
	_dodge_row = row
	_dodge_ok = false
	_dodged_at = clock
	_pending = {}
	_transition(&"dodge", animation)
	return true


func _dodging(dt: float) -> void:
	var d: Dictionary = _tune.dodge
	var k := clampf(age / float(d.time), 0.0, 1.0)
	var coil: float = d.coil
	var speed := 0.25 if k < coil else (0.955 - 0.25 * coil) / (1.0 - coil) * 2.5 * pow(1.0 - (k - coil) / (1.0 - coil), 1.5)
	velocity = _direction * float(d.dist) / float(d.time) * speed
	_face(10.0 * dt)
	if age >= d.time:
		_transition(&"move")


func start_drink(shared: bool = false, quick: float = 1.0, heal: float = -1.0) -> bool:
	var ready := state == &"move" or (state == &"attack" and age >= _cancel) or (state == &"dodge" and not _busy()) or (state == &"parry" and age > 0.2)
	if not valid or not ready or position.y > 0.1 or hp >= max_hp or hp <= 0.0 or quick <= 0.0 or (not shared and flasks <= 0):
		return false
	var flask: Dictionary = _tune.hard.flask
	_flask_heal = flask.heal if heal < 0.0 else heal
	_flask_at = flask.at * quick
	_flask_end = flask.time * quick
	if not shared:
		flasks -= 1
	_combo = 0
	_combo_until = 0.0
	_transition(&"drink", &"drink")
	flask_started.emit(id)
	return true


func _drinking(dt: float, wish: Vector3) -> void:
	velocity = velocity.lerp(wish * float(_tune.hard.flask.pace), 1.0 - exp(-6.0 * dt))
	_face(8.0 * dt)
	if _fired == 0 and age >= _flask_at and _pending.is_empty():
		_fired = 1
		hp = minf(max_hp, hp + max_hp * _flask_heal)
		event.emit(&"flask_healed", {"id": id, "hp": hp})
	if age >= _flask_end:
		_transition(&"move")


func tire(amount: float) -> bool:
	amount *= _swift().get("tire", 1.0)
	if stamina < amount:
		event.emit(&"winded", {})
		return false
	stamina -= amount
	_rest = _rules.stamina.delay
	return true


func gain(amount: float) -> void:
	aura = minf(100.0, aura + amount * attrs.aura)


func _resources(dt: float) -> void:
	if state not in [&"dodge", &"cdash"]:
		if _rest > 0.0:
			_rest -= dt
		else:
			var bonus: float = _rules.stamina.idle if (state == &"move" and velocity.length_squared() < 1.0) or forma.remaining > 0.0 else 1.0
			stamina = minf(_rules.stamina.max, stamina + _rules.stamina.regen * dt * bonus * _swift().get("regen", 1.0))
	for key in buffs.keys():
		buffs[key] = maxf(0.0, buffs[key] - dt)
	if _seeds > 0 and not on(&"dandelion"):
		_burst_seeds()
	for key in cooldowns.keys():
		cooldowns[key] = maxf(0.0, cooldowns[key] - dt)
	_absorb = maxf(0.0, _absorb - dt)
	if sick > 0:
		var illness := roster.ILL
		if hp > illness.floor:
			hp = maxf(illness.floor, hp - illness.drain * sick * dt)
		sick_time -= dt
		if sick_time <= 0.0:
			sick -= 1
			sick_time = illness.heal
			event.emit(&"illness", {"stage": sick})
	if aura < 100.0:
		zen = 0.0
	elif state != &"charge":
		zen = maxf(0.0, zen - dt / _rules.zenith.drain)
	if zen <= 0.0:
		zen_ready = false
	var current: Dictionary = forma.active().get("current", {})
	if not current.is_empty():
		_buff_tick += dt
		if _buff_tick >= current.every:
			_buff_tick -= current.every
			strike(current.dmg, 0.0, {"range": current.r, "echo": true})
	else:
		_buff_tick = 0.0
	for index in range(_hazards.size() - 1, -1, -1):
		var hazard := _hazards[index]
		if not hazard.step.call(dt):
			_hazards.remove_at(index)


func _charge_aura(dt: float, held: Dictionary) -> void:
	if not held.get("charge", false):
		_transition(&"move")
		return
	_brake(14.0, dt)
	_face(8.0 * dt)
	if age > _rules.charge.wind:
		if aura < 100.0:
			gain(_rules.charge.rate * dt)
		else:
			zen = minf(1.0, zen + dt / _rules.zenith.fill)
			if zen >= 1.0 and not zen_ready:
				zen_ready = true
				event.emit(&"zenith", {})


func _face(amount: float) -> void:
	var wanted := _toward()
	if wanted != Vector3.ZERO:
		yaw = rotate_toward(yaw, atan2(wanted.x, wanted.z), amount)


func _on_foot(dt: float, wish: Vector3) -> void:
	var rules: Dictionary = _tune.player
	var speed: float = rules.run * attrs.run * _swift().get("run", 1.0)
	if on(&"dandelion"):
		speed *= skills.dandelion.run
	var heft := sqrt(float(_tune.mass.get(hero.get("moves", ""), 1.0)))
	var current := Vector2(velocity.x, velocity.z).length()
	var moving := wish.length_squared() > 0.05
	var blend := 1.0 - exp(-(float(rules.accel) if moving else float(rules.brake)) / heft * dt)
	if moving and current > rules.curveFrom:
		var angle := rotate_toward(atan2(velocity.x, velocity.z), atan2(wish.x, wish.z), rules.curve / heft * dt)
		var length := lerpf(current, minf(1.0, wish.length()) * speed, blend)
		velocity = Vector3(sin(angle) * length, 0.0, cos(angle) * length)
	else:
		velocity = velocity.lerp(wish * speed, blend)
	if moving:
		yaw = rotate_toward(yaw, atan2(wish.x, wish.z), lerpf(rules.turn, rules.turnRun, clampf(current / rules.run, 0.0, 1.0)) * dt)
	elif kit.get("lock", false):
		_face(rules.turn * dt)


func _approach(dt: float, contact: float, reach: float, stop: float = 1.0) -> void:
	if age >= contact or reach <= 0.0:
		_brake(12.0, dt)
	else:
		_face(14.0 * dt)
		var direction := _toward()
		var speed := clampf((_distance() - float(hero.stop) * stop) / maxf(contact - age, 0.06), 0.0, reach * 4.0)
		velocity = velocity.lerp(direction * speed, 1.0 - exp(-16.0 * dt))


func _settle(heavy: bool) -> void:
	var tail := 1.0 - float(_tune.recover.heavy if heavy else _tune.recover.light) * float(_tune.mass.get(hero.get("moves", ""), 1.0))
	_cancel = age + maxf(0.0, _cancel - age) / tail


func _brake(amount: float, dt: float) -> void:
	velocity *= exp(-amount * dt)


func _toward() -> Vector3:
	var at: Vector3 = target.get("pos", position)
	return Vector3(at.x - position.x, 0.0, at.z - position.z).normalized()


func _distance() -> float:
	var at: Vector3 = target.get("pos", position)
	return position.distance_to(at) - float(target.get("girth", 0.0))


func _lean(wish: Vector3) -> StringName:
	if wish.length_squared() < 0.16:
		return &"none"
	var dot := wish.normalized().dot(_toward())
	return &"fwd" if dot > 0.55 else (&"back" if dot < -0.55 else &"side")


func on(skill_id: StringName) -> bool:
	return buffs.get(skill_id, 0.0) > 0.0


func _swift() -> Dictionary:
	for key in [&"raijin", &"manto"]:
		if on(key):
			return skills[key]
	return forma.active()


func _haste() -> float:
	var rate := forma.rate_multiplier() * float(_swift().get("haste", 1.0))
	return minf(1.28, rate * skills.dandelion.rate) if on(&"dandelion") else rate


func _reflex() -> float:
	return maxf(skills.cintila.reflex if on(&"cintila") else 1.0, forma.active().get("reflex", 1.0))


func _boost() -> float:
	var form_power := forma.damage_multiplier()
	var wind := minf(1.4, form_power * skills.dandelion.dmg) / form_power if on(&"dandelion") else 1.0
	return float(skills.incons.dmg if on(&"incons") else 1.0) * (1.0 + _surge) * wind


func _on_blow(heavy: bool) -> void:
	if on(&"veneno"):
		_veins += 1
		if _veins >= skills.veneno.every:
			_veins = 0
			fall_ill(1)
		_deal(target, float(skills.veneno.dmg), 0.0, {"poison": true})
	if on(&"dandelion"):
		_seeds = mini(skills.dandelion.seeds, _seeds + (2 if heavy else 1))


func _burst_seeds() -> bool:
	var count := _seeds
	_seeds = 0
	if count == 0 or target.is_empty() or not target.get("hittable", true):
		return false
	_deal(target, count * float(skills.dandelion.burst), 0.0, {"wind": true})
	event.emit(&"dandelion_burst", {"seeds": count})
	return true


func fall_ill(amount: int) -> void:
	if amount <= 0 or roster.ILL.is_empty():
		return
	sick = mini(roster.ILL.max, sick + amount)
	sick_time = roster.ILL.heal
	event.emit(&"illness", {"stage": sick})


func skill_at(index: int) -> StringName:
	var replacements: Array = forma.active().get("slots", [])
	if index < replacements.size():
		return StringName(replacements[index])
	return StringName(equipped[index]) if index < equipped.size() else &""


func cast_skill(skill_id: StringName) -> bool:
	var signature := roster.signature_of(id)
	var skill: Dictionary = signature.get(skill_id, skills.get(skill_id, {}))
	if skill_id == &"dandelion" and on(skill_id) and _seeds > 0:
		buffs[skill_id] = 0.0
		return _burst_seeds()
	if skill.is_empty() or aura < skill.cost or cooldowns.get(skill_id, 0.0) > 0.0 or _skill_used.has(skill_id):
		return false
	if skill.has("form") and forma.active().is_empty():
		return false
	if skill.has("gun") and skill.gun not in kit.get("acc", []):
		return false
	for member in skill.get("with", []):
		if member != id and member not in reserve:
			return false
	aura -= skill.cost
	_skill_id = skill_id
	_skill = skill
	if skill.get("once", false):
		_skill_used[skill_id] = true
	inv = maxf(inv, skill.get("inv", 0.0))
	cooldowns[skill_id] = skill.get("cool", 0.0)
	fall_ill(int(skill.get("sick", 0)))
	event.emit(&"skill_started", {"id": skill_id, "skill": skill})
	if skill_id == &"absorve":
		if _stored >= skill.max:
			_stored = 0
			return start_art(&"descarga", skill.full)
		_absorb = skill.window
		return true
	if skill_id == &"hound":
		_hound_hit = false
		return start_art(skill_id)
	if skill.has("dist"):
		_direction = _toward()
		_transition(&"passo", &"passo")
	elif skill.get("ray") is Dictionary:
		_ray_charge = 0.0
		_ray_age = 0.0
		_ray_tick = 0.0
		_ray_released = false
		_face(TAU)
		_transition(&"beam", StringName(skill.ray.clip))
	elif skill.has("art"):
		var art: Dictionary = skill.walls if skill_id == &"raijin" and on(skill_id) else skill.art
		if skill.has("time"):
			buffs[skill_id] = skill.time
		return start_art(skill_id, art)
	elif skill_id == &"windblade" or skill.has("gun"):
		event.emit(&"projectile", {"id": skill_id, "pos": position, "direction": _toward(), "skill": skill})
	else:
		_transition(&"cast", StringName(skill.get("clip", skill_id)))
	return true


func _skill_step(dt: float, wish: Vector3, held: Dictionary) -> void:
	match state:
		&"passo":
			if _direction == Vector3.ZERO:
				_direction = wish.normalized()
			var gone: Array = _skill.get("gone", [0.0, _skill.time])
			velocity = _direction * float(_skill.dist) / maxf(0.01, gone[1] - gone[0]) if age >= gone[0] and age < gone[1] else Vector3.ZERO
			if age >= _skill.time:
				_transition(&"move")
		&"beam":
			_beam_step(dt, wish, held)
		&"cast":
			_brake(12.0, dt)
			_face(10.0 * dt)
			if _fired == 0 and age >= _skill.get("at", 0.0):
				_fired = 1
				if _skill.has("time"):
					buffs[_skill_id] = _skill.time * (attrs.hold if _skill_id == &"dente" else 1.0)
				if _skill_id == &"tsukuyomi":
					cooldowns.clear()
				event.emit(&"skill_cast", {"id": _skill_id, "skill": _skill})
			if age >= _skill.get("end", 0.7):
				_transition(&"move")


func _beam_step(dt: float, wish: Vector3, held: Dictionary) -> void:
	var ray: Dictionary = _skill.ray
	if not _ray_released:
		_ray_charge = minf(1.0, _ray_charge + dt / ray.charge)
		var pressed: bool = held.get("skill", false)
		for i in range(equipped.size()):
			pressed = pressed or (skill_at(i) == _skill_id and held.get("slot%d" % i, false))
		if age < ray.hold or (pressed and age < float(ray.charge) + 1.4):
			velocity = wish * (0.0 if ray.get("lift", false) else 1.8)
			return
		_ray_released = true
		_ray_age = float(ray.hold) - float(ray.go)
		event.emit(&"beam_released", {"id": _skill_id, "charge": _ray_charge})
	_ray_age += dt
	if _ray_age < 0.0:
		return
	var duration := lerpf(ray.time[0], ray.time[1], _ray_charge)
	var direction := Vector3(sin(yaw), 0.0, cos(yaw))
	velocity = -direction * float(ray.get("recoil", 1.6)) if _ray_age < duration and not ray.get("lift", false) else Vector3.ZERO
	var at: Vector3 = target.get("pos", position) - position
	at.y = 0.0
	var reach := at.dot(direction)
	var in_ray: bool = reach > 0.0 and reach < 30.8 and (at - direction * reach).length() < lerpf(ray.w[0], ray.w[1], _ray_charge) * 0.6 + 0.1 + target.get("girth", 0.0)
	_ray_tick -= dt
	if _ray_tick <= 0.0 and _ray_age < duration:
		_ray_tick += ray.every
		if in_ray:
			strike(ray.dmg * (1.0 + ray.more * _ray_charge), ray.post, {"range": 99.0, "hs": 0.02})
	if _fired == 0 and _ray_age >= duration:
		_fired = 1
		if in_ray:
			strike(ray.end.dmg * (1.0 + ray.more * _ray_charge), ray.end.post, {"range": 99.0, "heavy": true, "hs": 0.12, "react": ray.end.react})
	if _ray_age >= duration + 0.3:
		_transition(&"move")


func start_forma() -> bool:
	var result := forma.forma_start(id, hp, max_hp, aura)
	if result.is_empty():
		return false
	aura = result.aura
	inv = maxf(inv, result.safe)
	velocity = Vector3.ZERO
	_pending.clear()
	_transition(&"awaken", &"awaken")
	return true


func start_ultimate(scene_id: StringName = &"") -> bool:
	if scene_id == &"" and id == &"mikhail" and not forma.active().is_empty():
		scene_id = &"wakazeG"
	if target.is_empty() or not ultimate.start(id, scene_id, aura, zen_ready, _distance(), target):
		return false
	aura -= _rules.ult.cost
	zen = 0.0
	zen_ready = false
	velocity = Vector3.ZERO
	_pending.clear()
	duel.reset_combo()
	_transition(&"ult", &"charge")
	return true


func start_clash(stage: int = 0) -> bool:
	if not duel.start_clash(StringName(target.get("id", "")), stage, kit.get("relic") == "aureola"):
		return false
	_pending.clear()
	velocity = Vector3.ZERO
	_transition(&"clash", &"charge")
	return true


func start_grapple(config: Dictionary) -> bool:
	if config.get("time", 0.0) <= 0.0 or iframe():
		return false
	_hold = config.duplicate()
	_hold.merge({"k": 0.0, "t": 0.0})
	_pending.clear()
	velocity = Vector3.ZERO
	_transition(&"choked", &"choked")
	event.emit(&"grapple_started", _hold)
	return true


func _step_hold(dt: float, presses: Array) -> void:
	_hold.t += dt
	var progress := duel.struggle(_hold, dt, _hold.time, presses, {"t": _hold.t, "slip": _hold.get("slip", 0.2), "boss_id": target.get("id", &"")})
	if progress >= 1.0 or _hold.t >= _hold.time:
		var won := progress >= 1.0
		var damage: float = _hold.get("dmg", 0.0)
		_hold.clear()
		_transition(&"move")
		if not won:
			_take_hit({"dmg": damage, "heavy": true})
		event.emit(&"grapple_ended", {"won": won})


func _toss_step(dt: float, wish: Vector3) -> void:
	_brake(14.0, dt)
	if _fired == 0:
		if wish.length_squared() > 0.1:
			yaw = rotate_toward(yaw, atan2(wish.x, wish.z), 7.0 * dt)
		var forward := Vector3(sin(yaw), 0.0, cos(yaw))
		target.pos = position + forward * (0.92 + age * 0.3) + Vector3.UP * minf(0.12, age)
		if age >= 0.32:
			_fired = 1
			target.st = &"idle"
			strike(46.0 * float(hero.get("toss", 1.0)), 10.0, {"heavy": true, "range": 4.0, "hs": 0.08, "react": &"throw", "direction": forward})
	if age > 0.8:
		_transition(&"move")


func _hound_step(dt: float, local_time: float) -> void:
	if local_time < 0.08:
		_face(20.0 * dt)
		_brake(14.0, dt)
		return
	if _fired == 0:
		_fired = 1
		_hound_from = position
		var at: Vector3 = target.get("pos", position)
		var distance := position.distance_to(at)
		var reach: float = 4.2 if target.get("mounted", false) else 1.85 + 1.2 * float(target.get("girth", 0.0))
		_hound_to = position + _toward() * 8.0 if distance > 10.0 else at + _toward() * reach
		_hound_to.y = 0.0
		event.emit(&"hound_shadow", {"from": _hound_from, "to": _hound_to})
	velocity = Vector3.ZERO
	position = _hound_from.lerp(_hound_to, smoothstep(0.08, 0.28, local_time))
	if local_time >= 0.30 and _hound_hit:
		riposte = 1.1
		_hound_hit = false
	_face(18.0 * dt)


func _duel_event(kind: StringName, info: Dictionary) -> void:
	match kind:
		&"rise_ended":
			if info.won:
				hp = maxf(1.0, roundf(max_hp * info.hp))
				inv = info.safe
				_transition(&"move")
			else:
				_die()
		&"lock_ended", &"clash_ended":
			_transition(&"move")
			if info.won:
				if kind == &"lock_ended":
					riposte = _tune.parry.riposteWindow
					duel.combo_hit(info.damage)
				_deal(target, info.damage, info.posture, {"heavy": true})
			else:
				_take_hit({"dmg": info.damage, "heavy": true})
	event.emit(kind, info)


func _forma_event(kind: StringName, info: Dictionary) -> void:
	if kind == &"forma_ended":
		_transition(&"move")
	elif kind == &"forma_burst" and not target.is_empty() and _distance() < info.reach:
		_deal(target, 0.0, 0.0, {"react": info.react})
	event.emit(kind, info)


func _ultimate_event(kind: StringName, info: Dictionary) -> void:
	if kind == &"ultimate_hit":
		_deal(target, info.dmg, 0.0, {"heavy": info.final, "hs": info.hitstop})
		var chill: Callable = target.get("chill", Callable())
		if info.chill > 0.0 and chill.is_valid():
			chill.call(info.chill)
	elif kind == &"ultimate_ended":
		inv = maxf(inv, info.safe)
		_transition(&"move")
	event.emit(kind, info)


func next_opponent(recovery: float = 0.0) -> void:
	if state == &"dead" and recovery > 0.0:
		hp = maxf(1.0, roundf(max_hp * recovery))
		_transition(&"move")
	duel.reset()
	_pending.clear()
	_queued.clear()
	_skill_used.clear()
	forma.used_low = false


func leave_control() -> void:
	_queued.clear()
	_pending.clear()
	_combo = 0
	_combo_until = 0.0
	riposte = 0.0
	duel.reset_combo()
	_transition(&"move")
