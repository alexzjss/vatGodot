extends RefCounted

const Catalog = preload("boss_catalog.gd")
const Mind = preload("boss_mind.gd")
const Reactions = preload("boss_reactions.gd")
const LastStand = preload("boss_last_stand.gd")
const Hour = preload("cronos_hour.gd")
const STEP := 1.0 / 120.0
const OFF_MOUNT := [&"broken", &"exec", &"execDown", &"kneel", &"yield", &"dying",
	&"stagger", &"crumple", &"air", &"blown", &"wall", &"down", &"held"]

signal feedback(kind: StringName, data: Dictionary)
signal finished(result: StringName)

var id: StringName
var entry: Dictionary
var settings: Dictionary
var tune: Dictionary
var rng := RandomNumberGenerator.new()
var mind := Mind.new()
var reactions := Reactions.new()
var last_stand := LastStand.new()
var hour := Hour.new()
var phase := 0
var hp := 0.0
var max_hp := 0.0
var posture := 0.0
var position := Vector3.ZERO
var velocity := Vector3.ZERO
var yaw := 0.0
var altitude := 0.0
var vertical_speed := 0.0
var leap_height := 0.0
var state := &"idle"
var clip := &"idle"
var age := 0.0
var wait := 1.0
var dead := false
var gone := false
var invulnerable := false
var execution_ready := false
var queue: Array = []
var current_attack: Dictionary = {}
var attack_id: StringName
var attack_time := 0.0
var fired := {}
var target := {}
var player := {}
var actors: Array[Dictionary] = []
var arena_radius := 20.0
var mode := &"duel"
var drill := false
var over := false
var cinematic := false
var below := false
var aloft := false
var squad := false
var floor_locked := false
var open_rim := false
var mount_progress := 1.0
var helpers := 0
var half := false
var chill_left := 0.0
var cold := false
var late := 0.0
var fight_ready := true
var task_busy := false
var clinch := false
var arena_data := {}
var receive_hit: Callable
var encounter_hook: Callable
var _attack_inv := false
var _phase_changed := false
var _executing_kill := false
var _side := 0.0
var _pressed := 0
var _leap_from := Vector3.ZERO
var _landing := Vector3.ZERO
var _hazards: Array[Dictionary] = []
var _beams: Array[Dictionary] = []
var _hazard_epoch := 0
var _attack_epoch := 0
var _cue_point := Vector3.ZERO
var _effect_events: Array[Dictionary] = []


func setup(catalog: Catalog, boss_id: StringName, seed := 0, starting_phase := 0) -> bool:
	var value := catalog.boss(boss_id)
	if value.is_empty() or catalog.phase(boss_id, starting_phase).is_empty():
		return false
	id = boss_id
	entry = value
	settings = catalog.tuning()
	tune = settings.TUNE.boss.duplicate(true)
	tune.merge(entry.get("tune", {}), true)
	rng.seed = seed
	reset(starting_phase)
	return true


func reset(starting_phase := 0) -> void:
	mind = Mind.new()
	reactions = Reactions.new()
	last_stand.reset()
	hour.reset()
	phase = clampi(starting_phase, 0, final_phase())
	max_hp = _max_for_phase()
	var steps: Array = tune.get("steps", [])
	hp = max_hp * steps[phase - 1] if phase > 0 and phase <= steps.size() else max_hp
	posture = 0.0
	velocity = Vector3.ZERO
	yaw = 0.0
	altitude = 0.0
	vertical_speed = 0.0
	cut_attack()
	clear_hazards()
	state = &"idle"
	clip = &"idle"
	age = 0.0
	wait = 1.0
	dead = false
	gone = false
	invulnerable = false
	execution_ready = false
	over = false
	queue.clear()
	attack_time = 0.0
	attack_id = &""
	chill_left = 0.0
	cold = false
	floor_locked = false
	late = 0.0
	_phase_changed = false
	_executing_kill = false
	_side = 0.0
	_pressed = 0
	_effect_events.clear()


func final_phase() -> int:
	return entry.phases.size() - 1


func stage() -> int:
	return 2 if phase > 0 and phase == final_phase() else phase


func mounted() -> bool:
	return not not entry.get("beast", false) and (state == &"depart" or (phase >= entry.get("rideFrom", INF)
		and state not in OFF_MOUNT and not (state == &"phase" and not _phase_changed)
		and not (state == &"attack" and current_attack.get("foot", false))))


func huge() -> bool:
	return mounted() or not not entry.get("big", false)


func _max_for_phase() -> float:
	return tune.hp if _shared_hp() else tune.phaseHp[mini(phase, tune.phaseHp.size() - 1)]


func _shared_hp() -> bool:
	return tune.get("hp", 0.0) > 0.0


func rate() -> float:
	return tune.rate[mini(phase, tune.rate.size() - 1)] * settings.TUNE.hard.rate * (0.74 if cold else 1.0) * target.get("hex_rate", 1.0)


static func direction(angle: float) -> Vector3:
	return Vector3(sin(angle), 0.0, cos(angle))


static func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func facing() -> Vector3:
	return direction(yaw)


func to_target() -> float:
	var point: Vector3 = target.get("position", position)
	return atan2(point.x - position.x, point.z - position.z)


func distance() -> float:
	return position.distance_to(target.get("position", position))


func turn_toward(angle: float, amount: float) -> void:
	yaw += clampf(wrapf(angle - yaw, -PI, PI), -amount, amount)


func choose(values: Array) -> Variant:
	return values[rng.randi_range(0, values.size() - 1)]


func publish(kind: StringName, payload := {}) -> void:
	feedback.emit(kind, payload)


func set_state(next: StringName, animation := &"") -> void:
	if _attack_inv:
		invulnerable = false
		_attack_inv = false
	state = next
	age = 0.0
	clip = next if animation == &"" else animation
	publish(&"state", {"state": next, "clip": clip})


func cut_attack() -> void:
	_attack_epoch += 1
	_beams.clear()
	if state == &"broken":
		posture = 0.0
		execution_ready = false
	if _attack_inv:
		invulnerable = false
		_attack_inv = false
	current_attack = {}
	mind.wanted = &""
	leap_height = 0.0
	fired.clear()


func clear_hazards() -> void:
	_hazards.clear()
	_beams.clear()
	_hazard_epoch += 1
	publish(&"hazards_cleared")


func cornered() -> bool:
	return flat_distance(position, Vector3.ZERO) > arena_radius - settings.TUNE.mind.wall


func slip() -> void:
	var f := facing()
	var side := Vector3(f.z, 0, -f.x) * float(choose([-1, 1]))
	if flat_distance(position + side * 3.0, Vector3.ZERO) > arena_radius - 1.0:
		side = -side
	velocity = side * 21.0
	wait = maxf(wait, age + 0.35)
	publish(&"slip", {"clip": &"hop"})


func slip_out() -> bool:
	if mind.profile(self).is_empty() or huge() or dead or over or cinematic or task_busy or state != &"idle" or not cornered():
		return false
	var point: Vector3 = target.get("position", position)
	blink(point - Vector3(point.x, 0, point.z).normalized() * 3.2)
	velocity = Vector3.ZERO
	mind.answer(self, mind.profile(self).get("corner", []))
	wait = age + 0.22
	return true


func blink(point: Vector3) -> void:
	var start := position
	position = _clamp_point(point, 1.0)
	yaw = to_target()
	if entry.get("blade", false) or entry.get("shadow", false):
		velocity = Vector3.ZERO
	publish(&"blink", {"from": start, "position": position})


func _clamp_point(point: Vector3, margin: float) -> Vector3:
	var flat := Vector2(point.x, point.z).limit_length(maxf(0.0, arena_radius - margin))
	return Vector3(flat.x, point.y, flat.y)


func chill(seconds: float) -> void:
	chill_left = maxf(chill_left, seconds)


func tick(hero: Dictionary, allies := []) -> void:
	if entry.is_empty():
		return
	player = hero
	actors.assign([player])
	for actor: Dictionary in allies:
		if actor.get("hp", 0.0) > 0.0:
			actors.append(actor)
	target = player
	if not allies.is_empty() and not cinematic and not over and _beams.is_empty() and not squad and not entry.get("wings", false):
		target = mind.select_target(self, player, allies)
	else:
		mind.was_idle = state == &"idle"
	if id == &"cronos":
		hour.before_step(self, STEP)
	chill_left = maxf(0.0, chill_left - STEP)
	mind.fade(self, STEP)
	age += STEP
	reactions.alive(self, STEP)
	if state != &"broken":
		posture = maxf(0.0, posture - tune.postureDecay * STEP)
	if over and state not in [&"yield", &"dying", &"depart"] and state not in Reactions.STATES:
		if state == &"attack":
			cut_attack()
			set_state(&"idle")
		velocity *= exp(-6.0 * STEP)
	elif last_stand.step(self, STEP):
		pass
	elif state in Reactions.STATES:
		reactions.step(self, STEP)
	else:
		_step_state(STEP)
	if mode == &"training" and entry.get("still", false):
		velocity = Vector3.ZERO
		if hp < 900.0:
			hp = max_hp
	else:
		position = _clamp_point(position + velocity * STEP, 0.7)
	if id == &"cronos":
		hour.after_step(self)
	if not over:
		_step_beams(STEP)
		_step_hazards(STEP)


func _step_state(dt: float) -> void:
	match state:
		&"idle":
			if entry.get("still", false):
				velocity *= exp(-8.0 * dt)
				return
			turn_toward(to_target(), 6.0 * dt)
			var f := facing()
			if _side == 0.0:
				_side = choose([-1.0, 1.0])
			var v := f * mind.drift(self, distance()) + Vector3(f.z, 0, -f.x) * _side * (0.5 if reactions.brace > 0.0 else 1.7)
			if not mind.profile(self).is_empty() and cornered():
				v -= Vector3(position.x, 0, position.z).normalized() * 2.2
			mind.think(self, dt)
			velocity = velocity.lerp(v * (0.6 if chill_left > 0.0 else 1.0), 1.0 - exp(-6.0 * dt))
			if not cinematic and age > wait and not (mounted() and mount_progress < 1.0):
				var next := mind.pick_attack(self)
				if next != &"":
					_side = 0.0
					start_attack(next)
		&"attack":
			_step_attack(dt)
		&"phase":
			_step_phase(dt)
		&"broken":
			velocity *= exp(-7.0 * dt)
			if age > tune.brokenFor:
				execution_ready = false
				recover(0.1)
		&"recoil":
			velocity *= exp(-6.0 * dt)
			if age > 1.25:
				recover(0.15)
		&"exec":
			velocity *= exp(-9.0 * dt)
		&"execDown":
			velocity *= exp(-4.0 * dt)
			if age > 1.5:
				invulnerable = false
				recover(0.3)
		&"yield":
			velocity *= exp(-5.0 * dt)
			turn_toward(to_target(), 3.0 * dt)
			if not gone and age > 2.7:
				if entry.get("beast", false):
					set_state(&"depart")
				else:
					gone = true
		&"depart":
			velocity = Vector3.ZERO
			if age > 3.4:
				gone = true
		&"kneel":
			velocity = Vector3.ZERO
		&"dying":
			velocity *= exp(-4.0 * dt)
		_:
			velocity *= exp(-8.0 * dt)


func recover(extra := 0.0) -> void:
	_beams.clear()
	current_attack = {}
	leap_height = 0.0
	set_state(&"idle")
	var gap: Array = tune.gap[mini(phase, tune.gap.size() - 1)]
	wait = rng.randf_range(gap[0], gap[1]) * settings.TUNE.hard.gap * (1.4 if chill_left > 0.0 else 1.0) + extra + late
	late = 0.0
	if phase > 0 and not huge() and rng.randf() < 0.28 and distance() < 4.0 and not cinematic:
		velocity = -facing() * 13.0
		publish(&"hop", {"clip": &"hop"})


func start_attack(move: StringName) -> bool:
	var attack: Dictionary = entry.attacks.get(String(move), {})
	if attack.is_empty():
		return false
	_attack_epoch += 1
	_cue_point = Vector3.ZERO
	current_attack = attack
	attack_id = move
	attack_time = 0.0
	cold = chill_left > 0.0
	fired.clear()
	_pressed = 0
	var ride_clip := String(move) + "Ride"
	set_state(&"attack", StringName(ride_clip) if mounted() and entry.clips.has(ride_clip) else move)
	mind.bait(self)
	if attack.get("center", false):
		blink(Vector3.ZERO)
	publish(&"attack_started", {"id": move, "rate": rate()})
	return true


func _step_attack(dt: float) -> void:
	var speed := rate()
	var pace := mind.timing(self, dt)
	if pace == 0.0:
		return
	var start := attack_time
	attack_time += dt * speed * pace
	var time := attack_time
	var attack := current_attack
	var next := INF
	var hits: Array = attack.hits
	for i in hits.size():
		if not fired.has(i):
			next = hits[i].t
			break
	if is_inf(next):
		for projectile: Dictionary in attack.get("proj", []):
			if start <= projectile.t:
				next = projectile.t
				break
	if is_inf(next) and attack.has("fan") and start <= attack.fan.t:
		next = attack.fan.t
	if not is_inf(next):
		turn_toward(to_target(), (8.5 if time < next - 0.11 else 2.0) * dt)
	var moving := false
	for move: Array in attack.get("moves", []):
		if time >= move[0] and time < move[1]:
			var v := clampf((distance() - move[2]) / maxf((move[1] - time) / speed, dt), -2.0, move[3] * speed)
			velocity = direction(to_target()) * v
			moving = true
	if not moving:
		velocity *= exp(-13.0 * dt)
	var hero_position: Vector3 = target.get("position", position)
	var hero_yaw: float = target.get("yaw", 0.0)
	if attack.has("blink") and crossed(start, time, attack.blink):
		blink(hero_position + direction(hero_yaw + PI + rng.randf_range(-0.5, 0.5)) * 3.1)
	var blinks: Array = attack.get("blinks", [])
	for i in blinks.size():
		if crossed(start, time, blinks[i]):
			var angle := hero_yaw + (rng.randf_range(-0.7, 0.7) if i % 2 else PI + rng.randf_range(-0.6, 0.6))
			blink(hero_position + direction(angle) * 3.3)
	if attack.has("inv"):
		invulnerable = time >= attack.inv[0] and time < attack.inv[1]
		_attack_inv = invulnerable
	_attack_hazards(start, time, attack, hero_position)
	for i in attack.get("cues", []).size():
		var cue: Array = attack.cues[i]
		if crossed(start, time, cue[0]):
			_attack_cue(i, float(cue[0]), cue[1], hero_position)
			if state != &"attack" or current_attack != attack:
				return
	_step_attack_override(start, time)
	if state != &"attack" or current_attack != attack:
		return
	if attack.has("leap"):
		var a: float = attack.leap[0]
		var b: float = attack.leap[1]
		if crossed(start, time, a):
			_leap_from = position
		if time < a or time < b - 0.32:
			_landing = hero_position
		if time >= a and time < b:
			var progress := smoothstep(a, b, time)
			position = _leap_from.lerp(_landing, progress)
			leap_height = sin(progress * PI) * 3.0
		else:
			leap_height = 0.0
		if crossed(start, time, b):
			publish(&"leap_landed", {"position": position})
	for i in hits.size():
		var hit: Dictionary = hits[i]
		if fired.has(i) or time < hit.t:
			continue
		if time >= hit.t + 0.07 * speed:
			fired[i] = true
			continue
		if not hit.has("s"):
			fired[i] = true
			dispatch(&"attack_custom_hit", {"index": i, "hit": hit.duplicate(true)})
		elif inside(hit.s, hero_position, position, yaw):
			fired[i] = true
			var result := deliver(target, hit.merged({"boss": true, "src": position}))
			if result == &"perfect":
				parried(hit)
		if state != &"attack" or current_attack != attack:
			return
	for projectile: Dictionary in attack.get("proj", []):
		if crossed(start, time, projectile.t):
			var big: bool = not not projectile.get("big", false)
			wave(position + facing() * 1.3, yaw, attack.get("v", 17.0 if big else 15.0), big)
	if attack.has("fan") and crossed(start, time, attack.fan.t):
		var fan: Dictionary = attack.fan
		for i in int(fan.n):
			wave(position + facing() * 1.2, yaw + (float(i) / maxf(1.0, fan.n - 1.0) - 0.5) * fan.spread, 13.0, i == 2)
	for ring: Dictionary in attack.get("rings", []):
		if crossed(start, time, ring.t) and (not ring.get("p3", false) or phase == final_phase()):
			shockring(position, ring.v, ring.max)
	if attack.has("dial"):
		if crossed(start, time, attack.dial[0]):
			add_beam(to_target() + 1.5, 0.82, 15.0, 0.75)
			add_beam(to_target() - 1.5 + PI * 0.1, -0.52, 9.5, 1.05)
		if crossed(start, time, attack.dial[1]):
			clear_hazards()
	var duration: float = attack.get("dur", entry.clips.get(String(attack_id), {}).get("dur", 0.0))
	if duration > 0.0 and time >= duration:
		var move := attack_id
		var chain := phase == final_phase() and rng.randf() < 0.3 and move != &"dial"
		recover(-0.25 if chain else 0.0)
		mind.follow(self, move)


func _attack_cue(index: int, at: float, callback: Dictionary, point: Vector3) -> void:
	var cue := StringName(callback.get("$js") if callback.get("$js") != null else "")
	dispatch(&"attack_cue", {"index": index, "cue": cue, "time": at, "position": position,
		"yaw": yaw, "target_position": point})
	if state != &"attack":
		return
	match id:
		&"cronos":
			if attack_id == &"rewind":
				publish(&"rewind_started", {"snapshots": hour.past.duplicate(true), "owed": hour.owed})
		&"camp":
			if attack_id == &"plant":
				if index == 0:
					_cue_point = player.get("position", point)
				else:
					dispatch(&"cold_zone", {"position": _cue_point})
		&"guardian":
			if cue == &"crack":
				var spec: Dictionary = tune.crack
				_add_hazard({"type": &"forward_lane", "position": position, "yaw": yaw, "delay": .42 / rate(),
					"live": .1, "length": spec.len, "w": spec.w, "dmg": spec.dmg, "kind": &"r",
					"heavy": true, "attack_epoch": _attack_epoch})
		&"thunder":
			if attack_id == &"storm":
				var motion: Vector3 = player.get("velocity", Vector3.ZERO)
				var origin: Vector3 = player.get("position", point)
				for i in 4:
					var center := origin + motion * (.15 if i == 0 else .5)
					if i > 1:
						center += Vector3(rng.randf_range(-4.0, 4.0), 0, rng.randf_range(-4.0, 4.0))
					circle(center, 1.7, .85 + i * .24, 15.0)
		&"sirius":
			if cue == &"clutch" and flat_distance(point, position) <= 2.8:
				var result := deliver(target, {"kind": &"r", "dmg": 0.0, "grab": &"sirius_throw", "src": position})
				if result == &"hit":
					dispatch(&"sirius_throw", {"position": point})
			elif cue == &"shot":
				var eye := position + Vector3.UP * 1.7
				_add_hazard({"type": &"eye_shot", "position": eye, "speed": tune.beam.v,
					"heading": (point + Vector3.UP * 1.2 - eye).normalized(), "returning": false})
			elif cue == &"cross":
				var spec: Dictionary = tune.cross
				var heading := atan2(point.x - position.x, point.z - position.z)
				for i in int(spec.n):
					_add_hazard({"type": &"cross_track", "position": point, "delay": i * float(spec.gap),
						"yaw": heading + i * 1.25 + (i % 2) * .4, "w": spec.w, "lane_delay": spec.delay, "dmg": spec.dmg})


func _step_attack_override(from: float, to: float) -> void:
	if id != &"rhadamanthus":
		return
	if attack_id == &"echoes":
		for at in [.7, 2.3] if phase > 0 else [.7]:
			if crossed(from, to, at):
				dispatch(&"judge_echo", {"mirror": false})
				if state != &"attack":
					return
	elif attack_id == &"verdict" and crossed(from, to, .2):
		dispatch(&"judge_echo", {"mirror": true})


func _attack_hazards(start: float, time: float, attack: Dictionary, point: Vector3) -> void:
	var hero_velocity: Vector3 = target.get("velocity", Vector3.ZERO)
	for at: float in attack.get("rifts", []):
		if crossed(start, time, at):
			var data: Dictionary = tune.rift
			for i in (2 if phase == final_phase() else 1):
				circle(point + hero_velocity * (0.75 if i else 0.22), data.r, data.delay + i * 0.18, data.dmg)
	if attack.has("lanes"):
		var lanes: Dictionary = attack.lanes
		var data: Dictionary = tune.lane
		for i in int(lanes.n):
			if crossed(start, time, lanes.t + i * lanes.gap):
				var angle := i * 2.4 + rng.randf_range(-0.3, 0.3)
				lane(point + hero_velocity * 0.2, angle, data.w, data.delay, data.dmg)
				if i % 3 == 2:
					lane(point, angle + PI / 2.0, data.w, data.delay, data.dmg)
	if attack.has("bolts"):
		var bolts: Dictionary = attack.bolts
		var data: Dictionary = tune.bolt
		for i in int(bolts.n):
			if crossed(start, time, bolts.t + i * bolts.gap):
				var p := point + hero_velocity * (0.5 if i % 2 else 0.15)
				lane(p, atan2(p.x - position.x, p.z - position.z), data.w, data.delay, data.dmg)
	for at: float in attack.get("dives", []):
		if crossed(start, time, at):
			var p := point + hero_velocity * 0.25
			var from: Vector3 = arena_data.get("mount_position", position)
			var angle := atan2(p.x - from.x, p.z - from.z)
			lane(p, angle, tune.dive.w, tune.dive.delay, tune.dive.dmg)
			dispatch(&"mount_dive", {"position": p, "yaw": angle, "delay": tune.dive.delay})
	for at: float in attack.get("serpents", []):
		if crossed(start, time, at - 0.42):
			dispatch(&"tome_spit", {"position": point})
			serpent(position + facing() * 1.3, to_target())


static func crossed(from: float, to: float, at: float) -> bool:
	return from < at and to >= at


static func inside(shape: Dictionary, point: Vector3, origin: Vector3, angle: float) -> bool:
	if flat_distance(point, origin) >= shape.r:
		return false
	if shape.type == "circle":
		return true
	var delta := point - origin
	return absf(wrapf(atan2(delta.x, delta.z) - angle, -PI, PI)) < deg_to_rad(shape.a)


func dispatch(kind: StringName, data: Dictionary) -> void:
	var payload := data.merged({"boss": id, "attack": attack_id, "target": target.get("id", &"")})
	_effect_events.append({"kind": kind, "data": payload.duplicate(true)})
	if encounter_hook.is_valid():
		encounter_hook.call(kind, payload)
	publish(kind, payload)


func drain_feedback() -> Array[Dictionary]:
	var events := _effect_events
	_effect_events = []
	return events


func deliver(actor: Dictionary, payload: Dictionary) -> StringName:
	var hit := payload.duplicate(true)
	hit.kind = StringName(hit.get("kind", ""))
	var receiver := StringName(actor.get("id", ""))
	var result := StringName(receive_hit.call(receiver, hit)) if receive_hit.is_valid() else &"none"
	if hit.get("boss", false):
		mind.study(result)
	publish(&"hit", {"target": receiver, "hit": hit, "result": result})
	return result


func react(kind: StringName, direction_: Vector3, options := {}) -> bool:
	return reactions.react(self, kind, direction_, options)


func parried(hit: Dictionary) -> void:
	var final_hit: bool = hit.get("fin", false)
	posture += 26.0 if final_hit else 13.0
	if player.get("element", &"") == &"Lightning":
		damage(14.0, 0.0)
		if state in [&"kneel", &"phase", &"yield"]:
			return
	if posture >= 100.0:
		break_guard()
	elif final_hit:
		cut_attack()
		clear_hazards()
		set_state(&"recoil")
		velocity = -facing() * 6.0
	else:
		velocity *= -0.3


func break_guard() -> void:
	cut_attack()
	clear_hazards()
	posture = 100.0
	execution_ready = true
	set_state(&"broken")
	velocity = -facing() * 5.0
	publish(&"guard_broken", {"hitstop": 0.2})


func damage(amount: float, guard: float, options := {}) -> float:
	if dead or gone or invulnerable or state in [&"dying", &"phase", &"kneel", &"yield"]:
		return 0.0
	var heavy: bool = options.get("heavy", false)
	var stop_rewind := id == &"cronos" and heavy and hour.interruptible(self)
	var counter: Array = entry.get("counter", [])
	if not counter.is_empty() and not floor_locked and state == &"idle":
		_pressed += 1
		if _pressed > 6 and rng.randf() < 0.45:
			_pressed = 0
			queue.push_front(choose(counter.slice(0, phase + 2)))
			wait = 0.0
	var multiplier: float = tune.brokenDmg if state in [&"broken", &"exec"] else (1.25 if state == &"recoil" else 1.0)
	var dealt: float = amount * options.get("hex_hurt", player.get("hex_hurt", 1.0)) * multiplier
	if not squad:
		dealt /= 1.0 + settings.TUNE.hard.team * helpers
	hp -= dealt
	if entry.get("still", false):
		hp = maxf(1.0, hp)
	if state not in [&"broken", &"exec"]:
		posture += guard * options.get("hex_post", player.get("hex_post", 1.0)) * tune.strikePosture
	publish(&"damage", {"damage": dealt, "heavy": heavy})
	var scripted: bool = floor_locked or clinch or (state == &"exec" and player.get("state", &"") == &"exec" and player.get("fired", 0) < 3)
	if _shared_hp():
		var steps: Array = tune.get("steps", [])
		var end: float = tune.get("winAt", 0.0) * max_hp
		if hp <= end:
			if scripted or last_stand.hold(self):
				hp = end + 1.0
			else:
				hp = end
				_yield()
		elif not scripted and phase < final_phase() and phase < steps.size() and hp <= steps[phase] * max_hp:
			_begin_phase()
	elif hp <= 0.0:
		if scripted:
			hp = 1.0
		elif phase < final_phase():
			hp = 0.0
			_begin_phase()
		elif last_stand.hold(self):
			hp = 1.0
		elif entry.get("spared", false):
			hp = 0.0
			_yield()
		else:
			hp = 0.0
			_kneel()
	elif posture >= 100.0 and state not in [&"broken", &"exec", &"execDown"] and (state not in Reactions.STATES or state in [&"stagger", &"crumple"]):
		break_guard()
	if _shared_hp() and state not in [&"phase", &"yield"] and hp > tune.get("winAt", 0.0) * max_hp and posture >= 100.0:
		if state not in [&"broken", &"exec", &"execDown"] and (state not in Reactions.STATES or state in [&"stagger", &"crumple"]):
			break_guard()
	if stop_rewind and state == &"attack":
		hour.stop(self)
	return dealt


func take_strike(actor: Dictionary, amount: float, guard: float, options := {}) -> float:
	var multiplier := mind.judge(self, actor)
	return damage(amount * multiplier, guard, options) if multiplier > 0.0 else 0.0


func _begin_phase() -> void:
	cut_attack()
	clear_hazards()
	execution_ready = false
	_phase_changed = false
	velocity = Vector3.ZERO
	set_state(&"phase")
	publish(&"phase_started", {"index": phase + 1})


func _step_phase(dt: float) -> void:
	turn_toward(to_target(), 4.0 * dt)
	velocity *= exp(-6.0 * dt)
	if not _phase_changed and age >= 1.35:
		_phase_changed = true
		phase += 1
		posture = 0.0
		if not _shared_hp():
			hp = 1.0
			max_hp = _max_for_phase()
		var delta: Vector3 = player.get("position", position) - position
		delta.y = 0.0
		var push := Vector3.ZERO
		if delta.length() < 9.0 and player.get("state", &"") != &"exec":
			push = delta.normalized() * 16.0 * (1.0 - delta.length() / 12.0)
		publish(&"phase_changed", {"index": phase, "stage": stage(), "card": entry.phases[phase], "push": push})
	if _phase_changed and not _shared_hp():
		hp = minf(max_hp, hp + max_hp * dt / 1.2)
	if age > 3.1:
		if not _shared_hp():
			hp = max_hp
		mind.count = 0
		var openers: Array = entry.get("opener", [])
		queue = openers[phase].duplicate() if phase < openers.size() else []
		recover(0.1)


func _kneel() -> void:
	cut_attack()
	clear_hazards()
	execution_ready = true
	set_state(&"kneel", &"die")
	publish(&"kneel")


func _yield() -> void:
	cut_attack()
	clear_hazards()
	execution_ready = false
	invulnerable = true
	dead = true
	set_state(&"yield")
	velocity = -facing() * 9.0
	_victory()


func begin_execution() -> bool:
	if not execution_ready:
		return false
	execution_ready = false
	_executing_kill = state == &"kneel"
	set_state(&"exec")
	posture = 0.0
	yaw = to_target()
	return true


func end_execution() -> void:
	if _executing_kill:
		_executing_kill = false
		dead = true
		set_state(&"dying", &"die")
		velocity = -facing() * 7.0
		_victory()
	elif state == &"exec":
		set_state(&"execDown", &"execHit")
		velocity = -facing() * 11.0


func _victory() -> void:
	if not over:
		over = true
		finished.emit(&"victory")


func circle(point: Vector3, radius: float, delay: float, dmg: float, live := 0.09, kind := &"r") -> void:
	_add_hazard({"type": &"circle", "position": _clamp_point(point, 0.5), "r": radius,
		"delay": delay, "live": live, "dmg": dmg, "kind": kind})


func last_blow(data: Dictionary) -> void:
	clip = data.clip
	publish(&"state", {"state": state, "clip": clip})
	_add_hazard({"type": &"last_blow", "delay": data.lead, "position": position,
		"dmg": data.dmg, "kind": &"p", "r": data.get("r", 3.5), "fin": data.get("fin", false), "run": data.get("run", true)})


func last_blood(type: StringName, data: Dictionary) -> void:
	_add_hazard(data.merged({"type": type, "position": Vector3.ZERO, "dmg": 13,
		"kind": &"r", "delay": 0.95 if type == &"blood_ring" else 1.0, "live": 0.1}))


func lane(point: Vector3, angle: float, width: float, delay: float, dmg: float) -> void:
	_add_hazard({"type": &"lane", "position": point, "yaw": angle, "w": width,
		"delay": delay, "live": 0.1, "dmg": dmg, "kind": &"r"})


func shockring(point: Vector3, speed: float, limit: float, damage_ := 14.0, start := 1.2) -> void:
	_add_hazard({"type": &"ring", "position": point, "speed": speed, "r": start,
		"max": minf(limit, arena_radius) if open_rim or aloft else limit, "dmg": damage_, "kind": &"r"})


func wave(point: Vector3, angle: float, speed: float, big: bool, data := {}) -> void:
	_add_hazard({"type": &"wave", "position": point, "yaw": angle, "speed": speed, "big": big,
		"dmg": data.get("dmg", 17.0 if big else 12.0), "kind": &"p",
		"turn_for": data.get("turnFor", 0.5), "turn": data.get("turn", 0.55)})


func serpent(point: Vector3, angle: float) -> void:
	var data: Dictionary = settings.TUNE.ritual.serpent
	wave(point, angle, data.v, false, data)


func _add_hazard(hazard: Dictionary) -> void:
	hazard.time = 0.0
	hazard.done = false
	_hazards.append(hazard)
	publish(&"hazard", hazard.duplicate(true))


func add_beam(angle: float, speed: float, length: float, width: float, last := false) -> void:
	_beams.append({"yaw": angle, "speed": speed, "length": length, "w": width, "time": 0.0, "cd": 0.0, "last": last})


func clear_beams() -> void:
	_beams.clear()


func _step_beams(dt: float) -> void:
	var point: Vector3 = player.get("position", position)
	var delta := point - position
	var dist := flat_distance(point, position)
	for beam: Dictionary in _beams:
		beam.time += dt
		beam.cd -= dt
		var last: bool = beam.last
		if beam.time <= (0.9 if last else 0.85):
			continue
		var v: float = (0.95 + 1.65 * smoothstep(0.9, 5.4, beam.time)) if last else beam.speed * smoothstep(0.85, 1.6, beam.time)
		beam.yaw += v * dt
		if beam.cd > 0.0 or dist < (1.0 if last else 0.9) or (not last and dist > beam.length + 0.8):
			continue
		var rel := wrapf(atan2(delta.x, delta.z) - beam.yaw, -PI, PI)
		if absf(rel) < 1.0 and absf(sin(rel) * dist) < beam.w * 0.5 + (0.2 if last else 0.18):
			var result := deliver(player, {"kind": &"r", "dmg": 12 if last else 14, "src": position})
			if result != &"none":
				beam.cd = 0.8 if last else (0.5 if result == &"dodge" else 0.9)


func _step_hazards(dt: float) -> void:
	var epoch := _hazard_epoch
	var pending := _hazards
	_hazards = []
	for hazard: Dictionary in pending:
		hazard.time += dt
		if _step_hazard(hazard, dt) and epoch == _hazard_epoch:
			_hazards.append(hazard)
		if epoch != _hazard_epoch:
			break


func _step_hazard(h: Dictionary, dt: float) -> bool:
	var point: Vector3 = player.get("position", position)
	var dist := flat_distance(point, h.position)
	var live := false
	var keep := true
	match h.type:
		&"circle":
			live = dist < h.r and h.time >= h.delay
			keep = h.time < h.delay + h.live
		&"lane":
			var f := direction(h.yaw)
			var d: Vector3 = point - h.position
			live = absf(d.x * f.z - d.z * f.x) < h.w * 0.5 + 0.2 and h.time >= h.delay
			keep = h.time < h.delay + h.live
		&"forward_lane":
			if h.attack_epoch != _attack_epoch or state != &"attack":
				return false
			var forward := direction(h.yaw)
			var offset := Vector3(point.x - h.position.x, 0, point.z - h.position.z)
			var along := offset.dot(forward)
			live = h.time >= h.delay and along > .5 and along < h.length + .3 and absf(offset.cross(forward).y) < h.w * .5 + .15
			keep = h.time < h.delay + h.live
		&"ring":
			h.r += h.speed * dt
			live = absf(dist - h.r) < 0.5
			keep = h.r < h.max if h.speed > 0.0 else h.r > h.max
		&"closing":
			h.r -= h.speed * dt
			live = absf(dist - h.r) < 0.45
			keep = h.r > h.max
		&"blood_ring":
			live = h.time >= h.delay and absf(dist - h.r) < 1.15 and absf(wrapf(atan2(point.x, point.z) - h.yaw, -PI, PI)) > 1.75 / h.r
			keep = h.time < h.delay + h.live
		&"blood_row":
			live = h.time >= h.delay and absf(point.z - h.z) < 1.2 and absf(point.x - h.x) > 1.65
			keep = h.time < h.delay + h.live
		&"last_blow":
			yaw = to_target()
			var gap := flat_distance(point, position)
			var girth: float = entry.get("girth", 0.0)
			var stop: float = player.get("stop", 1.6) + girth
			if h.time < h.delay:
				if h.run and gap > stop:
					position = _clamp_point(position + facing() * minf(gap - stop, maxf(5.0, (gap - stop) / maxf(h.delay - h.time, 0.04)) * dt), 0.7)
				return true
			if gap < h.r + girth:
				deliver(player, {"kind": &"p", "dmg": h.dmg, "heavy": h.fin, "fin": h.fin, "src": position})
			return false
		&"lash", &"fold":
			return _step_tracking_hit(h, point)
		&"wave":
			return _step_wave(h, point, dt)
		&"eye_shot":
			return _step_eye_shot(h, point, dt)
		&"cross_track":
			if h.time < h.delay:
				return true
			var motion: Vector3 = player.get("velocity", Vector3.ZERO)
			lane(point + motion * .2, h.yaw, h.w, h.lane_delay, h.dmg)
			return false
	if live and not h.done:
		var payload := {"kind": h.kind, "dmg": h.dmg, "src": h.position}
		if h.get("heavy", false):
			payload.heavy = true
		h.done = deliver(player, payload) != &"none"
	return keep


func _step_eye_shot(h: Dictionary, point: Vector3, dt: float) -> bool:
	var back: bool = h.returning
	var goal := position + Vector3.UP * 1.25 if back else point + Vector3.UP * 1.2
	var delta := goal - Vector3(h.position)
	var speed := float(h.speed) * (1.5 if back else 1.0)
	if delta.length() < (.75 + speed * dt if not back else 1.1):
		if back:
			_sirius_struck_down()
			return false
		if deliver(player, {"kind": &"p", "dmg": tune.beam.dmg, "src": position}) == &"perfect":
			h.returning = true
			h.time = .1
			h.heading = (position + Vector3.UP * 1.25 - Vector3(h.position)).normalized()
			dispatch(&"projectile_reflected", {"position": h.position})
			return true
		return false
	if back or h.time < .5:
		h.heading = Vector3(h.heading).lerp(delta.normalized(), minf(1.0, (14.0 if back else 9.0) * dt)).normalized()
	h.position += h.heading * speed * dt
	return h.time < (3.0 if back else 2.5) and h.position.y >= .1


func _sirius_struck_down() -> void:
	if dead or over:
		return
	dispatch(&"boss_override", {"method": &"struckDown"})
	damage(tune.beam.back, 26.0, {"heavy": true})
	if state == &"attack":
		clear_hazards()
		cut_attack()
		set_state(&"recoil")


func tracking_hit(type: StringName, delay: float, damage_: float, angle := 0.0) -> void:
	_add_hazard({"type": type, "delay": delay, "dmg": damage_, "yaw": angle, "kind": &"p",
		"position": player.get("position", Vector3.ZERO) + (direction(angle) * 2.35 if type == &"fold" else Vector3.ZERO)})


func _step_tracking_hit(h: Dictionary, point: Vector3) -> bool:
	var folding: bool = h.type == &"fold"
	if h.time < h.delay - (0.15 if folding else 0.16):
		h.position = point + (direction(h.yaw) * 2.35 if folding else Vector3.ZERO)
	if h.time < h.delay:
		return true
	var delta := point - Vector3(h.position)
	var axis := -direction(h.yaw)
	var along := delta.dot(axis)
	var hit := (along > -0.2 and along < 2.75 and (delta - axis * along).length() < 0.85) if folding else flat_distance(point, h.position) < 1.25
	if hit:
		var result := deliver(player, {"kind": &"p", "heavy": not folding, "dmg": h.dmg, "src": h.position})
		if result == &"perfect":
			if folding:
				posture += 12.0
			else:
				damage(tune.lash.hurt, tune.lash.posture)
		if result != &"none":
			return false
	return folding and h.time < h.delay + 0.07


func _step_wave(h: Dictionary, point: Vector3, dt: float) -> bool:
	var back: bool = h.get("back", false)
	if not back and h.time < h.turn_for:
		var delta: Vector3 = point - h.position
		var angle := atan2(delta.x, delta.z)
		h.yaw += clampf(wrapf(angle - h.yaw, -PI, PI), -h.turn * dt, h.turn * dt)
	h.position += direction(h.yaw) * h.speed * (1.9 if back else 1.0) * dt
	if back:
		if flat_distance(h.position, position) < 1.2 and not dead and not invulnerable and not gone:
			damage(60.0 if h.big else 38.0, 18.0 if h.big else 11.0, {"heavy": true})
			return false
	elif not h.done and flat_distance(h.position, point) < (1.05 if h.big else 0.72) * 0.7 + 0.35:
		var result := deliver(player, {"kind": &"p", "dmg": h.dmg, "heavy": h.big, "src": h.position})
		if result == &"perfect":
			h.back = true
			h.time = 0.0
			var delta: Vector3 = position - h.position
			h.yaw = atan2(delta.x, delta.z)
		else:
			h.done = true
			if result in [&"hit", &"guard"]:
				h.kill_at = h.time + 0.05
	return h.time < h.get("kill_at", INF) and flat_distance(h.position, Vector3.ZERO) < arena_radius + 5.0
