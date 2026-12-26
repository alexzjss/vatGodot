extends RefCounted

const BUSY := [&"phase", &"exec", &"execDown", &"air", &"blown", &"wall", &"down",
	&"held", &"clash", &"rush", &"burst", &"roused", &"felled", &"scene", &"yield",
	&"dying", &"kneel", &"depart", &"fly"]
const FREE := [&"move", &"attack", &"heavy", &"art", &"dodge", &"cdash", &"parry",
	&"charge", &"hurt", &"fall", &"skill", &"aim", &"beam"]

var used := false
var pending := false
var state: StringName
var time := 0.0
var plan: Array[Dictionary] = []
var facing := 0.0
var spoke := false
var card := false
var hits := 0
var ray := Vector3.ZERO
var ray_cd := 0.0
var landing := Vector3.ZERO


func reset() -> void:
	used = false
	pending = false
	state = &""
	time = 0.0
	plan.clear()
	spoke = false
	card = false
	ray_cd = 0.0


func hold(boss) -> bool:
	if used or boss.mode == &"training" or (boss.id == &"one" and not boss.half):
		return false
	if not boss.settings.LAST.has(String(boss.id)):
		return false
	pending = true
	return true


func ready(boss) -> bool:
	return boss.fight_ready and not boss.cinematic and not boss.task_busy and not boss.clinch and boss.state not in BUSY and boss.altitude < 0.1 and boss.player.get("altitude", 0.0) < 0.1 and StringName(boss.player.get("state", "move")) in FREE and not (boss.mounted() and boss.mount_progress > 0.0 and boss.mount_progress < 1.0)


func step(boss, dt: float) -> bool:
	if boss.over:
		if state != &"":
			stop(boss)
		return false
	if state == &"":
		if pending and ready(boss):
			_wake(boss)
		else:
			return false
	var key: StringName = &"azazel" if boss.id == &"headmaster" else boss.id
	var act: Dictionary = boss.settings.LAST[String(key)]
	var tune: Dictionary = boss.settings.TUNE.last
	var now := time + dt
	boss.velocity = Vector3.ZERO
	boss.invulnerable = true
	boss.posture = 0.0
	if state == &"wake":
		time = now
		boss.yaw = facing
		if not spoke and time > 0.35:
			spoke = true
			boss.publish(&"last_stand_line", {"who": act.who, "say": act.say})
		if not card and time > tune.wake - 0.9:
			card = true
			boss.publish(&"last_stand_card", {"name": act.name, "sub": act.sub})
		if time >= tune.wake:
			state = &"act"
			boss.cinematic = false
			time = 0.0
			_schedule(boss, key)
			boss.publish(&"last_stand_attack", {"id": key, "invulnerability": 0.6})
		return true
	time = now
	while not plan.is_empty() and plan[0].at <= time:
		var event: Dictionary = plan.pop_front()
		_fire(boss, key, event)
	_sustain(boss, key, dt)
	if time >= act.time:
		_spent(boss)
	return true


func _wake(boss) -> void:
	state = &"wake"
	time = 0.0
	spoke = false
	card = false
	hits = boss.player.get("hits_taken", 0)
	boss.clear_hazards()
	boss.cut_attack()
	boss.dead = false
	boss.cinematic = true
	boss.execution_ready = false
	boss.yaw = boss.to_target()
	facing = boss.yaw
	var key := "azazel" if boss.id == &"headmaster" else String(boss.id)
	boss.set_state(&"scene", StringName(boss.settings.LAST[key].clip))
	boss.publish(&"last_stand_wake", {"id": boss.id})


func _spent(boss) -> void:
	used = true
	pending = false
	_tidy(boss)
	boss.set_state(&"idle")
	boss.break_guard()
	boss.age = -boss.settings.TUNE.last.open
	var flawless: bool = boss.player.get("hits_taken", 0) == hits
	boss.publish(&"last_stand_spent", {"flawless": flawless,
		"aura": boss.settings.TUNE.parry.aura if flawless else 0.0})


func stop(boss) -> void:
	_tidy(boss)
	if boss.state == &"scene":
		boss.recover(1.0)
	boss.publish(&"last_stand_stopped")


func _tidy(boss) -> void:
	state = &""
	time = 0.0
	plan.clear()
	boss.altitude = 0.0
	boss.vertical_speed = 0.0
	boss.invulnerable = false
	boss.cinematic = false
	boss.gone = false
	boss.clear_hazards()


func _at(at: float, event: StringName, data := {}) -> void:
	plan.append({"at": at, "event": event, "data": data, "order": plan.size()})


func _schedule(boss, key: StringName) -> void:
	match key:
		&"cronos":
			boss.blink(Vector3.ZERO)
			var a: float = boss.to_target()
			boss.add_beam(a + PI / 2.0, 0.0, 15.0, 0.8, true)
			boss.add_beam(a - PI / 2.0, 0.0, 15.0, 0.8, true)
			var bell := 0.1
			for i in 11:
				_at(bell, &"bell")
				bell += 0.52 - i * 0.018
			_at(5.6, &"behind", {"distance": 5.0})
			_at(6.25, &"blow", {"clip": &"lunge", "lead": 0.75, "dmg": 20, "fin": true})
		&"omega":
			boss.blink(Vector3.ZERO)
			for at: float in [0.5, 1.8, 3.1]:
				_at(at, &"ring", {"v": 7.5, "max": 17.0})
			_at(5.75, &"outside", {"r": 3.1, "dmg": 26})
		&"trovao":
			for i in 11:
				_at(0.3 + i * 0.36, &"rift", {"predict": 0.7 if i % 3 == 2 else 0.2, "r": 1.9, "delay": 0.8, "dmg": 11})
			_at(4.5, &"star", {"offset": 0.0})
			_at(5.6, &"star", {"offset": PI / 8.0})
		&"ritual":
			boss.blink(Vector3.ZERO)
			for pair: Array in [[0.4, 5.4], [1.9, 6.0], [3.3, 6.6], [4.5, 7.4], [5.6, 8.0]]:
				_at(pair[0], &"closing", {"v": pair[1]})
			for at: float in [1.3, 2.7, 4.0]:
				_at(at, &"serpent")
			_at(5.6, &"ring", {"v": 7.0, "max": 17.0})
		&"azazel":
			boss.blink(Vector3.ZERO)
			var radius: float = boss.arena_radius - 1.2
			var turn: float = boss.choose([-1.0, 1.0])
			var angle: float = boss.to_target() + 0.5 * turn
			for i in 6:
				var r := lerpf(radius, 2.6, i / 5.0)
				angle += turn * lerpf(0.5, 0.95, i / 6.0)
				_at(0.25 + i * 0.84, &"blood_ring", {"r": r, "yaw": angle})
			_at(6.3, &"behind", {"distance": 3.0})
			_at(6.6, &"blow", {"clip": &"claw", "lead": 0.85, "dmg": 20, "fin": true})
		&"reaper":
			boss.blink(Vector3.ZERO)
			var extent: Vector2 = boss.arena_data.get("room_extent", Vector2(7.6, 10.6))
			var point: Vector3 = boss.player.get("position", Vector3.ZERO)
			var x := clampf(point.x, -4.0, 4.0)
			for i in 8:
				x = clampf(x + float(boss.choose([-1.0, 1.0])) * boss.rng.randf_range(1.4, 2.6), -extent.x + 2.1, extent.x - 2.1)
				_at(0.2 + i * 0.62, &"blood_row", {"x": x, "z": (1.0 if point.z > 0.0 else -1.0) * (extent.y - 0.6) * (1.0 - i * 2.0 / 7.0)})
			_at(6.1, &"vanish")
			_at(6.85, &"behind", {"distance": 2.4})
			_at(6.85, &"blow", {"clip": &"claw", "lead": 0.9, "dmg": 20, "fin": true})
		&"one":
			_at(0.9, &"aim_ray")
			_at(5.3, &"land")
		&"shade":
			var angle: float = boss.rng.randf_range(0.0, TAU)
			var at := 0.25
			for i in 6:
				_at(at, &"around", {"distance": 2.6, "yaw": angle + i * TAU * 0.39})
				_at(at, &"blow", {"clip": &"combo", "lead": 0.62 - i * 0.03, "dmg": 9, "run": false})
				at += 0.92 - i * 0.05
			_at(5.75, &"around", {"distance": 3.0, "yaw": angle})
			_at(5.75, &"blow", {"clip": &"combo", "lead": 1.0, "dmg": 20, "fin": true})
		&"guardian":
			var posts: Array = boss.arena_data.get("posts", [])
			if not posts.is_empty():
				var k: int = boss.rng.randi_range(0, posts.size() - 1)
				for i in 6:
					_at(0.5 + i * 0.72, &"ring", {"position": posts[(k + i * (2 if i > 3 else 1)) % posts.size()], "v": 8.4, "max": 19.0})
			_at(5.2, &"rift", {"predict": 0.0, "r": 4.4, "delay": 1.35, "dmg": 24})
			_at(6.55, &"quake", {"scale": 4})
		&"crono":
			for i in 8:
				var lead := 0.82 - i * 0.02
				_at(0.2 + i * 0.66, &"rift" if i in [2, 4, 7] else &"fold",
					{"predict": 0.15, "r": 2.3, "delay": lead, "dmg": 12 if i in [2, 4, 7] else 10, "side": 1 if i % 2 else -1})
			_at(5.6, &"behind", {"distance": 3.0})
			_at(5.75, &"fold", {"delay": 0.85, "dmg": 20, "side": 0})
		&"mamon":
			boss.blink(Vector3.ZERO)
			var angle: float = boss.rng.randf_range(0.0, TAU)
			for i in 5:
				angle += PI / 2.0 if i % 2 else PI / 4.0
				_at(0.3 + i, &"slices", {"yaw": angle, "delay": 0.95 - i * 0.03})
			_at(5.75, &"behind", {"distance": 3.4})
			_at(5.75, &"blow", {"clip": &"rend", "lead": 1.05, "dmg": 22, "fin": true})
		&"gadreel":
			boss.dispatch(&"last_stand_clear_thicket", {})
			_at(0.2, &"cage")
			_at(2.2, &"gadreel_ray")
			_at(3.3, &"lash", {"delay": boss.tune.lash.delay})
			_at(3.6, &"lash", {"delay": 1.5})
			_at(4.5, &"gadreel_ray")
			_at(5.8, &"blow", {"clip": &"rush", "lead": 1.1, "dmg": 22, "fin": true, "r": 4.0})
		_:
			boss.dispatch(&"last_stand_pattern", {"id": key})
	plan.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.order < b.order if a.at == b.at else a.at < b.at)


func _fire(boss, key: StringName, event: Dictionary) -> void:
	var data: Dictionary = event.data
	var point: Vector3 = boss.player.get("position", Vector3.ZERO)
	var velocity: Vector3 = boss.player.get("velocity", Vector3.ZERO)
	match event.event:
		&"behind", &"around":
			if key == &"cronos":
				boss.clear_beams()
			boss.gone = false
			var a: float = data.get("yaw", boss.player.get("yaw", 0.0) + PI)
			boss.blink(point + boss.direction(a) * data.distance)
		&"blow":
			boss.last_blow(data)
		&"ring":
			boss.shockring(data.get("position", Vector3.ZERO), data.v, data.max)
		&"outside":
			if boss.flat_distance(point, Vector3.ZERO) > data.r:
				boss.deliver(boss.player, {"kind": &"r", "dmg": data.dmg, "heavy": true, "src": Vector3.ZERO})
		&"rift":
			boss.circle(point + velocity * data.predict, data.r, data.delay, data.dmg)
		&"star":
			var a: float = boss.rng.randf_range(0.0, TAU) + data.offset
			for i in 4:
				boss.lane(point, a + i * PI / 4.0, 1.3, 1.05, 14.0)
		&"closing":
			boss.shockring(Vector3.ZERO, -data.v, 0.5, 12.0, boss.arena_radius - 1.0)
		&"serpent":
			var a: float = atan2(point.x, point.z) + PI + boss.rng.randf_range(-0.5, 0.5)
			var p: Vector3 = boss.direction(a) * (boss.arena_radius - 1.5)
			boss.serpent(p, atan2(point.x - p.x, point.z - p.z))
		&"fold":
			var a: float = boss.to_target() + PI + data.side * (boss.rng.randf_range(0.4, 1.6) if data.side != 0 else 0.0)
			boss.tracking_hit(&"fold", data.delay / boss.rate() if data.side == 0 else data.delay, data.dmg, a)
		&"cage":
			var cage: Dictionary = boss.tune.cage
			for i in 9:
				boss.circle(point + boss.direction(i * TAU / 9.0) * cage.ring, cage.r, cage.delay, boss.tune.spike.dmg)
			boss.circle(point, cage.core, cage.delay + cage.after, boss.tune.spike.dmg)
		&"gadreel_ray":
			var a: float = boss.to_target()
			var spec: Dictionary = boss.tune.ray
			boss.yaw = a
			for offset: float in ([-0.34, 0.0, 0.34] if boss.phase == 2 else [0.0]):
				boss.lane(boss.position + boss.direction(a + offset) * 16.6, a + offset, spec.w, spec.delay, spec.dmg)
		&"lash":
			boss.tracking_hit(&"lash", data.delay, boss.tune.lash.dmg)
		&"blood_ring", &"blood_row":
			boss.last_blood(event.event, data)
		&"vanish":
			boss.gone = true
		&"aim_ray":
			ray = boss.position.lerp(point, 0.35)
			ray_cd = 0.0
		&"land":
			landing = point
			boss.circle(point, 3.8, 1.15, 22)
		&"slices":
			var side: Vector3 = boss.direction(data.yaw + PI / 2.0)
			var offset: float = boss.choose([-0.9, 0.9])
			for i in range(-4, 5):
				boss.lane(point + side * (offset + i * 3.3), data.yaw, 1.25, data.delay, 13)
		_:
			boss.dispatch(&"last_stand_event", {"id": key, "event": event.event, "data": data})


func _sustain(boss, key: StringName, dt: float) -> void:
	var point: Vector3 = boss.player.get("position", Vector3.ZERO)
	if key == &"omega" and time > 0.8 and time < 5.75 and boss.player.get("state", &"") == &"move":
		var radius: float = boss.flat_distance(point, Vector3.ZERO)
		if radius > 0.5 and radius < boss.arena_radius - 1.0:
			boss.dispatch(&"player_push", {"delta": Vector3(point.x, 0, point.z).normalized() * (1.3 + 1.2 * minf(1.0, time / 5.6)) * dt})
	elif key == &"one":
		boss.yaw = boss.to_target()
		if time < 5.3:
			boss.altitude = lerpf(boss.altitude, 5.0, 1.0 - exp(-3.0 * dt))
			if time >= 0.9:
				var dist: float = boss.flat_distance(point, ray)
				ray = ray.move_toward(point, lerpf(3.6, 5.5, smoothstep(0.9, 5.0, time)) * dt)
				ray_cd -= dt
				if ray_cd < 0.0 and dist < 0.8 and boss.deliver(boss.player, {"kind": &"r", "dmg": 9, "src": ray}) != &"none":
					ray_cd = 0.7
		elif time < 6.45:
			var progress := (time - 5.3) / 1.15
			boss.position = boss.position.lerp(landing, 1.0 - exp(-6.0 * dt))
			boss.altitude = lerpf(boss.altitude, 7.0, 1.0 - exp(-4.0 * dt)) if progress < 0.75 else 7.0 * (1.0 - progress) / 0.25
		else:
			boss.altitude = 0.0
	elif key == &"crono":
		boss.yaw = boss.to_target()
	elif key == &"guardian":
		boss.turn_toward(boss.to_target(), 1.6 * dt)
