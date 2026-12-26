extends "task_base.gd"

var position := Vector3.ZERO
var velocity := Vector3.ZERO
var yaw := 0.0
var speed := 0.0
var altitude := 0.0
var vertical_speed := 0.0
var stamina := 0.0
var rider: StringName
var controls := {}
var route := PackedVector3Array()
var waypoint := 0
var progress := 0.0
var pursuer := 0.0
var mode := &"ride"
var _pursuer_cd := 0.0


func setup(data: Dictionary = {}) -> void:
	super.setup(data)
	position = data.get("position", Vector3.ZERO)
	velocity = Vector3.ZERO
	yaw = data.get("yaw", 0.0)
	speed = 0.0
	altitude = 0.0
	vertical_speed = 0.0
	stamina = data.get("stamina", data.get("stamina_max", 100.0))
	rider = StringName(data.get("rider", ""))
	controls = {}
	route = PackedVector3Array(data.get("route", []))
	waypoint = 0
	progress = 0.0
	pursuer = data.get("pursuer", 0.0)
	_pursuer_cd = 0.0
	mode = StringName(data.get("mode", "ride"))


func mount(actor: StringName) -> bool:
	if rider != &"" or actor == &"" or is_finished():
		return false
	rider = actor
	emit_feedback(&"mounted", {"rider": rider})
	return true


func dismount() -> void:
	if rider != &"":
		emit_feedback(&"dismounted", {"rider": rider})
		rider = &""


func _on_step(dt: float) -> void:
	var wish: Vector3 = controls.get("wish", Vector3.ZERO)
	wish.y = 0.0
	if mode == &"escort" and waypoint < route.size():
		var offset := route[waypoint] - position
		offset.y = 0.0
		if offset.length() <= context.get("arrival", 0.8):
			waypoint += 1
			if waypoint == route.size():
				finish(&"victory")
			return
		wish = offset.normalized() if controls.get("escorted", true) else Vector3.ZERO
	elif rider == &"":
		wish = Vector3.ZERO
	var moving := wish.length_squared() > 0.06
	if moving:
		var off := wrapf(atan2(wish.x, wish.z) - yaw, -PI, PI)
		var turn: float = context.get("turn", 2.7) * (0.7 if speed > 11.0 else 1.0) * dt
		yaw += clampf(off, -turn, turn)
		if absf(off) > 2.2:
			speed = _damp(speed, 1.5, 5.0, dt)
	var drain: float = context.get("sprint_drain", 0.0)
	var fast: bool = moving and controls.get("sprint", false) and (drain <= 0.0 or stamina > 0.0)
	var top := 0.0
	if moving:
		top = context.get("gallop", 15.5) if fast else context.get("walk", 9.5) * minf(1.0, wish.length())
	speed = _damp(speed, top, context.get("acceleration", 1.5) if top > speed else context.get("brake", 2.8), dt)
	if (not moving and speed < 0.05) or (altitude <= 0.05 and controls.get("water_ahead", 0.0) > 0.95):
		speed = 0.0
	if fast:
		stamina = maxf(0.0, stamina - drain * dt)
	else:
		stamina = minf(context.get("stamina_max", 100.0), stamina + context.get("stamina_regen", 0.0) * dt)
	if altitude <= 0.0 and rider != &"" and controls.get("jump", false):
		controls.jump = false
		vertical_speed = context.get("jump", 9.0)
		altitude = 0.02
		emit_feedback(&"jump")
	if altitude > 0.0:
		vertical_speed -= (28.0 if vertical_speed > 0.0 else 44.0) * dt
		altitude = maxf(0.0, altitude + vertical_speed * dt)
		if altitude <= 0.0:
			vertical_speed = 0.0
			emit_feedback(&"landed")
	velocity = Vector3(sin(yaw), 0.0, cos(yaw)) * speed
	position += velocity * dt
	if mode in [&"escape", &"chase"]:
		_step_pursuit(dt)
	set_objective(&"travel", {"waypoint": waypoint, "total": route.size(), "progress": progress, "pursuer": pursuer})


func _step_pursuit(dt: float) -> void:
	var axis: Vector3 = context.get("axis", Vector3.FORWARD)
	progress += velocity.dot(axis.normalized()) * dt
	if mode == &"escape":
		var gap := progress - pursuer
		_pursuer_cd = maxf(0.0, _pursuer_cd - dt)
		if elapsed >= 0.2 and (elapsed > 1.6 or gap > 5.0):
			pursuer += (context.get("chase", 6.3) * 1.035 + maxf(0.0, gap - context.get("lead", 10.0)) * 1.4) * dt
		if elapsed >= 0.2 and gap < 1.1 and _pursuer_cd <= 0.0 and not controls.get("invulnerable", false):
			emit_feedback(&"pursuer_hit", {"damage": context.get("lash", 14.0)})
			pursuer -= context.get("back", 6.0)
			_pursuer_cd = 0.9
	else:
		var gap := pursuer - progress
		var pace: float = context.get("sprint", 9.4) if gap < context.get("near", 16.0) else (context.get("run", 6.2) if gap < context.get("far", 26.0) else context.get("wait", 3.0))
		if not controls.get("ambush", false):
			pursuer = minf(context.get("finish", INF), pursuer + pace * dt)
		if not controls.get("ambush", false) and gap > context.get("lost", 46.0):
			finish(&"defeat")
	if (mode == &"escape" and progress >= context.get("finish", INF)) or (mode == &"chase" and pursuer >= context.get("finish", INF) and pursuer - progress < 24.0):
		finish(&"victory")


func get_state() -> Dictionary:
	return super.get_state().merged({"position": position, "velocity": velocity, "yaw": yaw,
		"speed": speed, "altitude": altitude, "stamina": stamina, "rider": rider})


static func _damp(from: float, to: float, rate: float, dt: float) -> float:
	return lerpf(from, to, 1.0 - exp(-rate * dt))
