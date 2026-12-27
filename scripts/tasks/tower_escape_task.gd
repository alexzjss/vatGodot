extends "task_base.gd"

const END := 3.3 * TAU
const MID := 11.4
const GAPS := [3.1, 6.0, 8.7, 11.2, 13.4, 15.5, 17.5, 19.2]
const BARS := [[4.6, 1], [7.4, -1], [9.9, 1], [10.35, -1], [12.4, -1],
	[14.5, 1], [16.4, -1], [16.8, 1], [18.4, 1]]

var player := {}
var next_leg := {}
var position := Vector3.ZERO
var altitude := 0.0
var radius := MID
var angle := 0.1
var hp := 100.0
var _blood := 0.0
var _fall := {}
var _leap := {}
var _bars: Array[Dictionary] = []
var _stones: Array[Dictionary] = []
var _rain := 0.0
var _inv := 0.0
var _out := 0.0
var _age := 0.0
var _rng := RandomNumberGenerator.new()


func setup(data: Dictionary = {}) -> void:
	super.setup(data)
	player = {}
	next_leg = {}
	angle = 0.1
	radius = MID
	position = _point(angle, radius) if id == &"Escape" else Vector3(0, 0, -26)
	altitude = 0.0
	hp = float(data.get("hp", 100.0))
	_blood = angle - 9.0 / MID
	_fall.clear()
	_leap.clear()
	_bars.clear()
	for bar: Array in BARS:
		_bars.append({"angle": bar[0], "side": bar[1], "up": false, "hit": false})
	_stones.clear()
	_rain = 2.2
	_inv = 0.0
	_out = 0.0
	_age = 0.0
	_rng.seed = int(data.get("seed", 0))
	hud.cinematic = true
	hud.pace = 0.98 if id == &"Escape" else 0.0
	_objective()


func _on_step(dt: float) -> void:
	var before := _age
	_age += dt
	if id == &"Refuge":
		_refuge(before)
		return
	if _out > 0.0:
		var previous := _out
		_out += dt
		angle = minf(END + 0.5, angle + 6.0 * dt / radius)
		position = _point(angle, radius)
		if previous <= 0.28 and _out > 0.28:
			emit_feedback(&"portal_enter")
		if previous <= 0.4 and _out > 0.4:
			emit_feedback(&"darken")
		if _out > 1.3:
			next_leg = {"boss": &"azazel", "arena": &"bunker", "task": &"Refuge", "last": true, "hp": hp}
			emit_feedback(&"shift", next_leg)
			finish(&"exit")
		return
	if before < 0.1 and _age >= 0.1:
		emit_feedback(&"dialogue", {"who": "Azazel", "line": "Corram, cordeirinhos."})
	if before < 1.5 and _age >= 1.5:
		hud.cinematic = false
		emit_feedback(&"phase_card", {"title": "A torre está desabando", "line": "Corra"})
	if before < 3.4 and _age >= 3.4:
		emit_feedback(&"dialogue", {})
	_inv = maxf(0.0, _inv - dt)
	_step_stones()
	if is_finished():
		return
	if not _fall.is_empty():
		_fall.age += dt
		if _fall.age >= 0.85:
			angle = _fall.to
			position = _point(angle, radius)
			_blood = minf(_blood, angle - 6.0 / MID)
			_fall.clear()
			_inv = 1.5
			_hurt(&"pit_hit", 14.0, true)
		_objective()
		return
	var velocity: Vector3 = player.get("velocity", Vector3.ZERO) if not hud.cinematic else Vector3.ZERO
	_hold(position + velocity * dt)
	if _gaps(velocity, dt):
		_objective()
		return
	_chase(dt)
	_step_bars()
	_schedule_rain(velocity, dt)
	if angle > END + 0.34 and not is_finished():
		_out = dt
		hud.cinematic = true
		_stones.clear()
	_objective()


func _gaps(velocity: Vector3, dt: float) -> bool:
	var state: StringName = player.get("state", &"move")
	var jump: bool = state in [&"hop", &"dodge", &"cdash"] or (state == &"art"
		and player.get("art") in [&"hound", &"ventania"])
	hud.prompt = ""
	for i in GAPS.size():
		var start: float = GAPS[i]
		var width := 0.25 + (i % 3) * 0.015
		if angle >= start + width + 0.02 or angle <= start - 0.55:
			continue
		var near := (start - angle) * MID
		if near < 4.6 and near > -0.1 and not jump:
			hud.prompt = "jump|Saltar"
		if _leap.is_empty() and jump and near < 2.4 and (velocity.dot(_direction()) > 0.0 or state == &"cdash"):
			_leap = {"from": angle, "to": maxf(start + width + 0.06, angle + 0.12)}
		if _leap.is_empty() and angle > start + 0.012 and angle < start + width - 0.012:
			_fall = {"age": 0.0, "to": start + width + 0.07}
			emit_feedback(&"fall")
			return true
		break
	if not _leap.is_empty():
		var u := clampf((angle - _leap.from) / (_leap.to - _leap.from), 0.0, 1.0)
		if u >= 1.0:
			_leap.clear()
			altitude = 0.0
		else:
			_hold(position + _direction() * (8.6 * dt))
			altitude = sin(u * PI) * 0.95
			_inv = maxf(_inv, 0.05)
	return false


func _chase(dt: float) -> void:
	var gap := (angle - _blood) * MID
	if _age >= 0.2 and (_age > 1.6 or gap > 5.0):
		_blood += (6.3 * 1.035 + maxf(0.0, gap - 10.0) * 1.4) * dt / MID
	if gap < 1.1 and _inv <= 0.0 and not player.get("invulnerable", false):
		_inv = 0.9
		_blood -= 6.0 / MID
		_hurt(&"collapse_hit", 14.0, true)


func _step_bars() -> void:
	for bar: Dictionary in _bars:
		var distance: float = (bar.angle - angle) * MID
		if not bar.up and distance < 13.0 and distance > 0.0:
			bar.up = true
			emit_feedback(&"bar_rises", {"angle": bar.angle, "side": bar.side})
		if bar.up and not bar.hit and absf(distance) < 0.55 and (radius - MID) * bar.side > -0.1 and _leap.is_empty():
			bar.hit = true
			_hurt(&"bar_hit", 11.0)


func _schedule_rain(velocity: Vector3, dt: float) -> void:
	if _age < 2.2 or angle > END - 0.5:
		return
	_rain -= dt
	if _rain > 0.0:
		return
	var progress := clampf(angle / END, 0.0, 1.0)
	_rain = lerpf(1.5, 0.8, progress) * _rng.randf_range(0.8, 1.2)
	var speed := maxf(0.0, velocity.dot(_direction()))
	var lane := radius + _rng.randf_range(-0.6, 0.6) if _rng.randf() < 0.6 else _rng.randf_range(9.4, 13.5)
	_stone(angle + (speed + _rng.randf_range(-1.0, 2.2)) / MID, lane)
	if progress > 0.45:
		_stone(angle + (speed + _rng.randf_range(2.0, 6.0)) / MID, _rng.randf_range(9.4, 13.5))


func _stone(at: float, lane: float) -> void:
	var center := _point(at, lane)
	_stones.append({"point": center, "land": _age + 1.0})
	emit_feedback(&"stone_falling", {"position": center, "delay": 1.0, "radius": 1.5})


func _step_stones() -> void:
	for i in range(_stones.size() - 1, -1, -1):
		var stone := _stones[i]
		if _age >= stone.land:
			_stones.remove_at(i)
			var center: Vector3 = stone.point
			emit_feedback(&"stone_impact", {"position": center})
			if Vector2(center.x - position.x, center.z - position.z).length() < 1.5 and _leap.is_empty() and _fall.is_empty():
				_hurt(&"stone_hit", 11.0)


func _hurt(kind: StringName, amount: float, unavoidable := false) -> void:
	if is_finished() or (not unavoidable and (_inv > 0.0 or player.get("invulnerable", false))):
		return
	var damage := amount * 1.25
	hp = maxf(0.0, hp - damage)
	emit_feedback(kind, {"damage": damage, "position": position, "hp": hp})
	if hp <= 0.0:
		finish(&"defeat")


func _refuge(before: float) -> void:
	var z := lerpf(-26.0, -12.5, _age / 2.1) if _age < 2.1 else lerpf(-12.5, -11.0, smoothstep(2.1, 2.7, _age))
	position = Vector3(0, 0, z)
	hud.vault = pow(smoothstep(2.5, 3.35, _age), 1.6)
	hud.yaw = PI * smoothstep(2.7, 3.1, _age)
	for beat: Array in [[1.7, &"tentacles"], [2.5, &"vault_hinge"], [3.35, &"vault_slam"], [4.3, &"win"]]:
		if before < beat[0] and _age >= beat[0]:
			emit_feedback(beat[1])
	if before < 4.6 and _age >= 4.6:
		emit_feedback(&"phase_card", {"title": "A porta aguenta", "line": "Refúgio"})
	if _age >= 7.4:
		finish(&"exit")


func _hold(at: Vector3) -> void:
	angle = clampf(angle + clampf(wrapf(atan2(at.x, at.z) - angle, -PI, PI), -0.2, 0.2), -0.45, END + 0.5)
	radius = clampf(Vector2(at.x, at.z).length(), 8.95, 14.15)
	position = _point(angle, radius)


func _direction() -> Vector3:
	return Vector3(cos(angle), 0, -sin(angle))


func _point(at: float, lane: float) -> Vector3:
	return Vector3(sin(at) * lane, -clampf(at, 0.0, END) / TAU * 8.6, cos(at) * lane)


func _objective() -> void:
	if id == &"Escape":
		set_objective(&"escape", {"label": "Fuga", "progress": clampf(angle / END, 0.0, 1.0),
			"state": &"close" if (angle - _blood) * MID < 5.5 else &"run", "hp": hp})


func get_state() -> Dictionary:
	return super.get_state().merged({"position": position, "altitude": altitude, "hp": hp, "next": next_leg.duplicate(true)})
