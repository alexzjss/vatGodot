extends RefCounted

const STATES := [&"stagger", &"crumple", &"air", &"blown", &"wall", &"down", &"held", &"daze", &"burst", &"scene", &"clash", &"rush"]
const FIXED := [&"phase", &"kneel", &"exec", &"execDown", &"yield", &"dying", &"depart", &"intro", &"burst", &"scene", &"clash", &"rush"]

var brace := 0.0
var poise := 0.0
var crush := 0.0
var iron := 0.0
var walled := 0.0
var juice := 0.0
var hang := 0.0
var spiked := 0.0
var skipped := false
var blew := false
var flipped := false
var trance := {}


func is_open(boss) -> bool:
	if boss.state != &"attack":
		return true
	var attack: Dictionary = boss.current_attack
	if attack.get("inv", false) or attack.get("center", false):
		return false
	var hits: Array = attack.hits
	var projectiles: Array = attack.get("proj", [])
	var last: float = attack.get("fan", {}).get("t", 0.0)
	for hit: Dictionary in hits + projectiles:
		last = maxf(last, hit.t)
	for t: float in attack.get("rifts", []):
		last = maxf(last, t)
	var first: float = hits[0].t if not hits.is_empty() else (projectiles[0].t if not projectiles.is_empty() else 9.0)
	return boss.attack_time > last + 0.06 or boss.attack_time < first - 0.34


func react(boss, kind: StringName, direction: Vector3, options := {}) -> bool:
	var state: StringName = boss.state
	if kind == &"" or boss.dead or boss.invulnerable or boss.huge() or state in FIXED:
		return false
	var loose := state in STATES
	var force: bool = options.get("force", false)
	var basic: bool = options.get("basic", false)
	var air := state in [&"air", &"blown"]
	if iron > 0.0 and not force and not loose and state != &"broken":
		return false
	if state == &"daze" and kind in [&"light", &"poke", &"pop"]:
		return false
	if kind == &"daze":
		trance = options.get("trance", {})
		if trance.is_empty():
			return false
		boss.cut_attack()
		boss.yaw = atan2(-direction.x, -direction.z)
		boss.set_state(&"daze", StringName(trance.get("clip", "stagA")))
		boss.velocity = Vector3.ZERO
		return true
	if kind in [&"break", &"trip"] and not force and crush > 0.0 and state != &"air":
		kind = &"light"
		basic = true
	if basic and kind == &"light" and poise > 0.0 and not loose:
		kind = &"poke"
	if basic or kind == &"poke":
		brace = 0.6
	if kind == &"poke":
		if state == &"air":
			kind = &"light"
		else:
			if not loose and state != &"broken":
				boss.velocity += direction * 0.5
			return false
	if state != &"broken":
		juice += 1.0 if kind == &"light" else 1.6
	if state == &"broken" and boss.age < 0.3 and not force:
		return false
	if kind in [&"light", &"pop"]:
		if state == &"air":
			boss.vertical_speed = 1.6 if kind == &"pop" else 2.4
			hang = 0.5
			return true
		if state in [&"broken", &"blown", &"wall", &"down"] or (not is_open(boss) and not force):
			return false
		if not boss.entry.get("still", false) and juice > boss.tune.burst:
			burst(boss)
			return false
		flipped = not flipped
		boss.cut_attack()
		if basic:
			poise = options.get("poise", boss.settings.reaction.poise)
		var blow: Dictionary = options.get("blow", {})
		var clip := &"stagA" if flipped else &"stagB"
		if blow.get("up", 0.0) > 0.0:
			clip = &"stagUp"
		elif blow.get("up", 0.0) < 0.0:
			clip = &"stagDown"
		elif blow.get("low", false):
			clip = &"stagLeg"
		elif blow.get("straight", false):
			clip = &"stagHead" if flipped else &"stagGut"
		elif blow.get("side", 0.0) != 0.0:
			clip = &"stagA" if blow.side > 0.0 else &"stagB"
		boss.set_state(&"stagger", clip)
		boss.velocity = direction * float(options.get("push", 2.6))
		return true
	if not is_open(boss) and not loose and not force and boss.posture < 45.0:
		return false
	if not boss.entry.get("still", false) and juice > boss.tune.burst and not force and not air:
		burst(boss)
		return false
	if kind == &"launch" and not force and not loose and state not in [&"broken", &"recoil"] and boss.posture < 40.0:
		return react(boss, &"break", direction, options)
	match kind:
		&"break":
			if state == &"broken" or air:
				return false
			_interrupt(boss, &"crumple", direction, 6.0)
			crush = boss.settings.reaction.crush
		&"launch":
			_interrupt(boss, &"air", direction, 1.2, &"airSpin")
			boss.vertical_speed = 9.4
			boss.altitude = maxf(boss.altitude, 0.1)
			hang = 0.0
		&"trip":
			if air:
				return false
			_interrupt(boss, &"down", direction, 3.0, &"trip")
			crush = boss.settings.reaction.crush
		&"spike":
			boss.cut_attack()
			boss.yaw = atan2(-direction.x, -direction.z)
			boss.set_state(&"air")
			boss.vertical_speed = -34.0
			hang = 0.0
			spiked = options.get("dmg", 40.0)
		&"blast", &"throw":
			var flat := Vector3(direction.x, 0, direction.z).normalized()
			_interrupt(boss, &"blown", flat, options.get("speed", 21.0))
			skipped = false
			boss.vertical_speed = 5.4
			boss.altitude = maxf(boss.altitude, 0.35)
			hang = 0.0
		_:
			return false
	return true


func _interrupt(boss, state: StringName, direction: Vector3, speed: float, clip := &"") -> void:
	boss.cut_attack()
	boss.yaw = atan2(-direction.x, -direction.z)
	boss.set_state(state, clip)
	boss.velocity = direction * speed


func burst(boss) -> void:
	boss.cut_attack()
	juice = 0.0
	iron = boss.settings.reaction.iron
	boss.set_state(&"burst")
	boss.velocity = Vector3.ZERO
	boss.invulnerable = true
	blew = false


func alive(boss, dt: float) -> void:
	poise = maxf(0.0, poise - dt)
	crush = maxf(0.0, crush - dt)
	brace = maxf(0.0, brace - dt)
	walled = maxf(0.0, walled - dt)
	iron = maxf(0.0, iron - dt)
	if boss.state not in STATES:
		if boss.altitude > 0.0:
			boss.vertical_speed = minf(0.0, boss.vertical_speed) - boss.settings.reaction.gravity * dt
			boss.altitude = maxf(0.0, boss.altitude + boss.vertical_speed * dt)
		juice = maxf(0.0, juice - (2.4 if boss.state == &"attack" else 1.4) * dt)
	elif boss.state in [&"down", &"wall"]:
		juice = maxf(0.0, juice - 0.8 * dt)


func step(boss, dt: float) -> void:
	var state: StringName = boss.state
	var time: float = boss.age
	if state in [&"air", &"blown"]:
		if hang > 0.0:
			hang -= dt
			boss.vertical_speed *= exp(-9.0 * dt)
		else:
			boss.vertical_speed -= (13.0 if state == &"blown" else float(boss.settings.reaction.gravity)) * dt
		boss.altitude += boss.vertical_speed * dt
		if state == &"air":
			boss.velocity *= exp(-3.0 * dt)
		if boss.altitude <= 0.0 and boss.vertical_speed < 0.0:
			if state == &"blown" and spiked == 0.0 and not skipped and boss.velocity.length_squared() > 40.0:
				skipped = true
				boss.altitude = 0.02
				boss.vertical_speed = 3.1
				boss.velocity *= 0.62
			else:
				land(boss)
			return
		if state == &"blown" and boss.flat_distance(boss.position, Vector3.ZERO) > boss.arena_radius - 0.85 and boss.position.dot(boss.velocity) > 0.0:
			crash(boss)
		return
	boss.velocity *= exp(-(9.0 if state == &"crumple" else 7.0) * dt)
	var recovery := minf(1.0, 1.1 - 0.09 * juice)
	match state:
		&"stagger":
			if time > 0.7 * maxf(0.5, recovery):
				stand(boss, 0.12)
		&"crumple":
			if time > maxf(0.5, recovery):
				stand(boss, 0.1)
		&"wall":
			boss.altitude = maxf(0.0, boss.altitude - 3.0 * dt)
			if time > 1.15 * maxf(0.7, recovery):
				stand(boss, 0.1)
		&"down":
			if time > 1.08 * maxf(0.7, recovery):
				stand(boss, 0.05)
		&"held":
			if time > 2.0:
				stand(boss, 0.0)
		&"daze":
			if time > trance.get("time", 0.0):
				stand(boss, 0.15)
		&"burst":
			if not blew and time > 0.46:
				blew = true
				boss.publish(&"burst")
				for actor: Dictionary in boss.actors:
					if boss.flat_distance(actor.get("position", Vector3.ZERO), boss.position) < 4.3:
						boss.deliver(actor, {"kind": &"r", "dmg": 9, "heavy": true, "src": boss.position})
			if time > 1.0:
				boss.invulnerable = false
				stand(boss, -0.2)


func land(boss) -> void:
	boss.altitude = 0.0
	boss.vertical_speed = 0.0
	var damage := spiked
	spiked = 0.0
	if damage > 0.0:
		boss.damage(damage, 6.0, {"heavy": true})
		if boss.state not in STATES:
			return
	boss.set_state(&"down")
	if skipped:
		boss.age = 0.2
	skipped = false
	boss.velocity *= 0.0 if damage > 0.0 else 0.35


func stand(boss, extra: float) -> void:
	hang = 0.0
	boss.recover(extra)
	boss.wait = minf(boss.wait, 0.55) + maxf(0.0, extra)
	if boss.posture >= 100.0:
		boss.break_guard()
	else:
		boss.slip_out()


func crash(boss) -> void:
	if walled > 0.0 and not boss.mind.profile(boss).is_empty() and not boss.huge():
		boss.altitude = 0.0
		boss.vertical_speed = 0.0
		boss.velocity = Vector3.ZERO
		boss.damage(15.0, 0.0)
		if boss.state in STATES:
			boss.recover()
			if not boss.slip_out():
				boss.wait = 0.3
		return
	walled = boss.settings.reaction.wall
	boss.velocity = Vector3.ZERO
	if boss.open_rim:
		boss.altitude = 0.0
		boss.vertical_speed = 0.0
		boss.blink(boss.position * 0.55)
		boss.set_state(&"crumple")
	else:
		boss.yaw = atan2(-boss.position.x, -boss.position.z)
		boss.set_state(&"wall")
		skipped = false
	boss.damage(40.0, 8.0, {"heavy": true})
