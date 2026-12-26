extends "task_base.gd"

const DEFAULT_PARTS := {&"head": Vector3(0, 0.7, 2.55), &"clawL": Vector3(0.8, -1.1, 0.2),
	&"clawR": Vector3(-0.8, -1.1, 0.2), &"tail": Vector3(0, -1.0, -3.55),
	&"saddle": Vector3(0, 0.65, 0.1)}

var state := &"sky"
var position := Vector3.ZERO
var velocity := Vector3.ZERO
var yaw := 0.0
var mount_progress := 0.0
var rider: StringName
var pilot := Vector2.ZERO
var anchor := Vector3.ZERO
var target := {}
var parts := {}
var _flight := {}
var _breath := {}
var _owner := {}
var _sky_offset := Vector2.ZERO
var _sky_speed := Vector2.ZERO


func setup(data: Dictionary = {}) -> void:
	super.setup(data)
	state = &"sky"
	position = data.get("position", Vector3(0, 1.7, 0))
	anchor = position
	velocity = Vector3.ZERO
	yaw = data.get("yaw", 0.0)
	rider = &""
	mount_progress = 0.0
	pilot = Vector2.ZERO
	target = {}
	parts = DEFAULT_PARTS.duplicate()
	parts.merge(data.get("parts", {}), true)
	_flight = {}
	_breath = {}
	_owner = {}
	_sky_offset = Vector2.ZERO
	_sky_speed = Vector2.ZERO


func call_mount(actor: StringName, owner: Dictionary) -> bool:
	if actor == &"" or rider != &"" or is_finished():
		return false
	rider = actor
	_owner = owner.duplicate(true)
	yaw = owner.get("yaw", 0.0)
	position = Vector3(owner.get("position", Vector3.ZERO)) - _forward(yaw) * 15.0
	position.y = 17.0
	_flight.clear()
	_set_state(&"landing")
	return true


func update_rider(data: Dictionary) -> void:
	_owner = data.duplicate(true)


func unseat() -> void:
	if rider != &"":
		emit_feedback(&"unseated", {"rider": rider})
		rider = &""
		if state in [&"mount", &"landing"]:
			_set_state(&"sky")


func ground(point: Vector3) -> void:
	anchor = point
	_flight.clear()
	_breath.clear()
	unseat()
	_set_state(&"felled")


func takeoff(center: Vector3) -> void:
	anchor = center
	_sky_offset = Vector2.ZERO
	_sky_speed = Vector2.ZERO
	_set_state(&"aloft")


func dive(point: Vector3, heading: float, delay: float) -> bool:
	if delay < 0.0 or state not in [&"sky", &"aloft", &"mount"] or is_finished():
		return false
	_flight = {"point": point, "yaw": heading, "delay": delay, "t": 0.0, "hit": false, "return": state}
	_set_state(&"dive")
	return true


func breathe(actor: Dictionary, spec: Dictionary) -> bool:
	if not _breath.is_empty() or actor.is_empty() or state in [&"landing", &"felled"] or is_finished():
		return false
	target = actor.duplicate(true)
	var aim: Vector3 = spec.get("aim", actor.get("position", position))
	_breath = {"time": 0.0, "inhale": spec.get("inhale", 1.45), "burn": spec.get("burn", 2.3),
		"dmg": spec.get("dmg", 12.0), "radius": spec.get("r", 2.0),
		"speed": spec.get("v", [4.4, 5.4, 6.2]), "point": aim,
		"started": false, "hit": false}
	return true


func part(id_: StringName) -> Variant:
	if not parts.has(id_):
		return null
	var offset: Vector3 = parts[id_]
	return position + offset.rotated(Vector3.UP, yaw)


func _on_step(dt: float) -> void:
	var from := position
	var point: Vector3 = _owner.get("position", anchor)
	var heading: float = _owner.get("yaw", yaw)
	mount_progress = move_toward(mount_progress, 0.0 if rider == &"" else 1.0, dt / (0.5 if rider == &"" else 0.75))
	match state:
		&"landing":
			position = position.lerp(point - _forward(heading) * 0.6 + Vector3.UP * 2.3, 1.0 - exp(-2.4 * dt))
			if mount_progress >= 1.0:
				_set_state(&"mount")
		&"mount":
			var air: float = _owner.get("air_up", 0.0)
			position = position.lerp(point + Vector3.UP * (1.92 - sin(elapsed * 5.4) * 0.06 + air), 1.0 - exp(-26.0 * dt))
		&"dive":
			_flight.t += dt
			var s: float = (_flight.t - _flight.delay) / 0.62
			var goal: Vector3 = _flight.point + _forward(_flight.yaw) * s * 15.0
			goal.y = 1.75 + pow(minf(absf(s), 2.4), 2.0) * 1.9
			var k := 5.0 if _flight.t < _flight.delay - 0.55 else 30.0
			position = position.lerp(goal, 1.0 - exp(-k * dt))
			heading = _flight.yaw
			if not _flight.hit and _flight.t >= _flight.delay:
				_flight.hit = true
				emit_feedback(&"dive_pass", {"position": _flight.point, "yaw": heading})
			if _flight.t > _flight.delay + 1.1:
				_set_state(_flight["return"])
				_flight.clear()
		&"felled":
			position = position.lerp(Vector3(anchor.x, 0.62, anchor.z), 1.0 - exp(-15.0 * dt))
		&"aloft":
			var speed: float = context.get("move", 11.5)
			_sky_speed = _sky_speed.lerp(pilot.limit_length() * Vector2(speed, speed * 0.82), 1.0 - exp(-6.5 * dt))
			_sky_offset += _sky_speed * dt
			var box: Vector2 = context.get("box", Vector2(8.5, 4.6))
			if absf(_sky_offset.x) > box.x:
				_sky_speed.x = 0.0
			if absf(_sky_offset.y) > box.y:
				_sky_speed.y = 0.0
			_sky_offset = _sky_offset.clamp(-box, box)
			position = anchor + Vector3(_sky_offset.x, _sky_offset.y, 0.0)
		_:
			var a := elapsed * 0.34
			position = position.lerp(Vector3(sin(a) * 19.0, 9.5 + sin(elapsed * 0.7) * 1.2, cos(a) * 19.0), 1.0 - exp(-2.6 * dt))
			heading = a + PI / 2.0
	yaw += wrapf(heading - yaw, -PI, PI) * (1.0 - exp(-5.6 * dt))
	velocity = (position - from) / dt
	_step_breath(dt)


func _step_breath(dt: float) -> void:
	if _breath.is_empty():
		return
	_breath.time += dt
	if _breath.time < _breath.inhale:
		return
	if not _breath.started:
		_breath.started = true
		emit_feedback(&"breath", {"origin": part(&"head"), "target": StringName(target.get("id", ""))})
	var point: Vector3 = target.get("position", position)
	var speeds: Variant = _breath.speed
	var speed: float = speeds[clampi(phase, 0, speeds.size() - 1)] if speeds is Array and not speeds.is_empty() else (0.0 if speeds is Array else speeds)
	var aim: Vector3 = _breath.point
	aim.x = move_toward(aim.x, point.x, speed * dt)
	aim.y = move_toward(aim.y, point.y, speed * dt * 0.6)
	_breath.point = aim
	var active := smoothstep(0.0, 0.2, _breath.time - _breath.inhale) * (1.0 - smoothstep(_breath.inhale + _breath.burn - 0.25, _breath.inhale + _breath.burn, _breath.time))
	var delta := aim - point
	if not _breath.hit and active > 0.7 and Vector2(delta.x, delta.y * 1.1).length() < _breath.radius and not target.get("invulnerable", false):
		_breath.hit = true
		emit_feedback(&"breath_hit", {"target": StringName(target.get("id", "")), "damage": _breath.dmg, "position": _breath.point})
	if _breath.time >= _breath.inhale + _breath.burn:
		_breath.clear()


func _set_state(next: StringName) -> void:
	if state != next:
		state = next
		emit_feedback(&"dragon_state", {"state": state})


func get_state() -> Dictionary:
	return super.get_state().merged({"state": state, "position": position, "velocity": velocity, "yaw": yaw,
		"rider": rider, "mount_progress": mount_progress})


static func _forward(heading: float) -> Vector3:
	return Vector3(sin(heading), 0.0, cos(heading))
