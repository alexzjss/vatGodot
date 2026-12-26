extends "task_base.gd"

const LENGTH := 132.0
const GAPS := [[24.0, 2.7], [41.0, 2.9], [59.0, 2.9], [70.0, 2.7], [87.0, 3.1], [100.0, 2.8], [113.0, 3.1]]
const PILLARS := [[33.0, 1], [49.0, -1], [53.5, 1], [65.0, -1], [78.0, 1], [82.0, -1], [94.0, -1], [107.0, 1], [121.0, -1]]

var player := {}
var position := Vector3.ZERO
var altitude := 0.0
var collapse := -10.0
var _safe := 0.0
var _pit := {}
var _leap := {}
var _pillars: Array[Dictionary] = []
var _cast: Array[Dictionary] = []
var _stones: Array[Dictionary] = []
var _rain := 3.0
var _portal_time := -1.0
var _rng := RandomNumberGenerator.new()


func setup(data: Dictionary = {}) -> void:
	super.setup(data)
	player = {}
	position = Vector3.ZERO
	altitude = 0.0
	collapse = -10.0
	_safe = 0.0
	_pit.clear()
	_leap.clear()
	_pillars.clear()
	_cast.clear()
	_stones.clear()
	_rain = 3.0
	_portal_time = -1.0
	_rng.seed = int(data.get("seed", 0))
	for ally: StringName in data.get("party", []):
		if ally == StringName(data.get("player", "")) or ally == &"kaiser" or ally in data.get("down", []) or _cast.size() >= 2:
			continue
		var lead := 7.5 + _cast.size()
		_add_companion(ally, 2.3 if _cast.is_empty() else -2.3, lead)
	_add_companion(&"kaiser", 1.1, 8.4)
	for pillar: Array in PILLARS:
		_pillars.append({"s": pillar[0], "side": pillar[1], "time": 0.0, "active": false, "hit": false})
	hud.cinematic = true
	set_objective(&"portal", {"title": "O portal", "progress": 0.0})


func _on_step(dt: float) -> void:
	if _portal_time >= 0.0:
		_step_portal(dt)
		return
	_step_companions(-position.z, dt)
	_step_stones()
	if elapsed >= 1.6 and hud.cinematic:
		hud.cinematic = false
		emit_feedback(&"run")
	_safe = maxf(0.0, _safe - dt)
	hud.prompt = &""
	if not _pit.is_empty():
		_pit.time += dt
		if _pit.time >= 0.85:
			position = Vector3(0, 0, -_pit.to)
			collapse = minf(collapse, _pit.to - 7.0)
			_pit.clear()
			_safe = 1.5
			emit_feedback(&"pit_hit", {"damage": 10, "position": position})
		return
	position = player.get("position", position)
	position.x = clampf(position.x, -4.0, 4.0)
	position.z = minf(position.z, 1.0)
	var s := -position.z
	var attack: StringName = player.get("art", &"")
	var state: StringName = player.get("state", &"move")
	var jump := state in [&"hop", &"dodge", &"cdash"] or (state == &"art" and attack in [&"hound", &"ventania"])
	var movement: Vector3 = player.get("velocity", Vector3.ZERO)
	for gap: Array in GAPS:
		var near: float = gap[0] - s
		if near >= 5.0 or s >= gap[0] + gap[1] + 0.1:
			continue
		if near < 4.4 and near > -0.1 and not jump:
			hud.prompt = &"jump"
		if jump and near < 2.5 and _leap.is_empty() and (movement.z < 0.0 or state == &"cdash"):
			_leap = {"from": s, "to": maxf(gap[0] + gap[1] + 0.7, s + 1.2)}
		if _leap.is_empty() and s > gap[0] + 0.15 and s < gap[0] + gap[1] - 0.15:
			_pit = {"time": 0.0, "to": gap[0] + gap[1] + 0.9}
			emit_feedback(&"pit")
			return
		break
	if not _leap.is_empty():
		var progress := clampf((s - _leap.from) / (_leap.to - _leap.from), 0.0, 1.0)
		altitude = sin(PI * progress)
		if progress >= 1.0:
			_leap.clear()
		else:
			position.z -= 8.6 * dt
			_safe = maxf(_safe, 0.05)
	var lead := s - collapse
	if elapsed > 1.7:
		collapse += (6.0 * 1.035 + maxf(0.0, lead - 9.5) * 1.4) * dt
	if lead < 0.9 and _safe <= 0.0 and not player.get("invulnerable", false):
		_safe = 0.9
		collapse -= 6.0
		emit_feedback(&"collapse_hit", {"damage": 11})
	for q in _pillars:
		var distance: float = q.s - s
		if not q.active and distance < 13.0 and distance > 0.0:
			q.active = true
		if q.active:
			q.time = minf(1.05, q.time + dt)
			if q.time >= 1.05 and not q.hit and absf(distance) < 0.6 and position.x * q.side > -0.1 and _leap.is_empty():
				q.hit = true
				emit_feedback(&"pillar_hit", {"damage": 9, "side": q.side, "position": position})
	if elapsed >= 3.0 and s <= LENGTH - 9.0:
		_rain -= dt
		if _rain <= 0.0:
			_schedule_rain(s, movement.z)
	set_objective(&"portal", {"title": "O portal", "progress": clampf(s / LENGTH, 0.0, 1.0)})
	if s > LENGTH - 0.8:
		_stones.clear()
		_portal_time = 0.0
		hud.cinematic = true
		emit_feedback(&"portal_enter")


func _schedule_rain(s: float, velocity_z: float) -> void:
	var k := clampf(s / LENGTH, 0.0, 1.0)
	_rain = lerpf(1.5, 0.85, k) * _rng.randf_range(0.8, 1.2)
	var ahead := s + maxf(0.0, -velocity_z)
	_stone(position.x + _rng.randf_range(-0.7, 0.7), ahead + _rng.randf_range(-1.0, 2.0))
	if k > 0.45:
		_stone(_rng.randf_range(-3.0, 3.0), ahead + _rng.randf_range(2.0, 6.0))


func _step_portal(dt: float) -> void:
	var previous := _portal_time
	_portal_time += dt
	var kaiser: Dictionary = _cast.back()
	if _portal_time < 0.7:
		position.z -= 6.0 * dt
	elif previous < 0.7:
		for ally in _cast:
			if ally.id != &"kaiser" and not ally.exited:
				ally.exited = true
				emit_feedback(&"companion_exit", {"id": ally.id})
		kaiser.position = Vector3(0.4, 0.0, 2.6 - LENGTH)
		kaiser.waiting = true
	if previous < 1.1 and _portal_time >= 1.1:
		emit_feedback(&"dialogue", {"speaker": &"kaiser", "line": "Vão. Eu fico."})
	if previous < 2.6 and _portal_time >= 2.6:
		emit_feedback(&"salute", {"id": &"kaiser"})
	if _portal_time > 5.6 and not kaiser.exited:
		kaiser.waiting = false
		kaiser.position.x *= exp(-2.0 * dt)
		kaiser.position.z -= 1.4 * dt
		if kaiser.position.z < 0.2 - LENGTH:
			kaiser.exited = true
			emit_feedback(&"companion_exit", {"id": &"kaiser"})
	if _portal_time > 9.4:
		finish(&"exit")


func _add_companion(actor: StringName, x: float, lead: float) -> void:
	_cast.append({"id": actor, "x": x, "lead": lead, "position": Vector3(x, 0, 2.0 - lead),
		"velocity": Vector3.ZERO, "waiting": false, "exited": false})


func _step_companions(s: float, dt: float) -> void:
	for ally in _cast:
		if ally.exited or ally.waiting:
			continue
		var kaiser: bool = ally.id == &"kaiser"
		var at: Vector3 = ally.position
		var current := -at.z
		var goal := minf(LENGTH - 2.6 if kaiser else LENGTH + 2.0, maxf(current, s + ally.lead))
		var speed := minf(9.5, (goal - current) * 3.0 + (1.0 if elapsed > 1.2 else 0.0))
		current += speed * dt
		var x: float = ally.x
		for pillar in _pillars:
			if pillar.time / 1.05 > 0.2 and pillar.s - current < 7.0 and pillar.s - current > -1.0:
				x = -pillar.side * (absf(x) * 0.5 + 1.2)
				break
		var y := 0.0
		for gap: Array in GAPS:
			if current > gap[0] - 0.9 and current < gap[0] + gap[1] + 0.9:
				y = sin(PI * clampf((current - gap[0] + 0.9) / (gap[1] + 1.8), 0.0, 1.0))
				break
		ally.position = Vector3(lerpf(at.x, x, 1.0 - exp(-5.0 * dt)), y, -current)
		ally.velocity = Vector3(0.0, 0.0, -speed)
		if kaiser and current > LENGTH - 2.7:
			ally.position = Vector3(2.1, 0.0, -current)
			ally.waiting = true
			emit_feedback(&"companion_wait", {"id": ally.id})
		elif current > LENGTH:
			ally.exited = true
			emit_feedback(&"companion_exit", {"id": ally.id})


func _stone(x: float, s: float) -> void:
	for gap: Array in GAPS:
		if s > gap[0] - 1.0 and s < gap[0] + gap[1] + 1.0:
			return
	var point := Vector3(clampf(x, -3.4, 3.4), 0.0, -s)
	_stones.append({"position": point, "impact": elapsed + 1.0, "radius": 1.4})


func _step_stones() -> void:
	for i in range(_stones.size() - 1, -1, -1):
		var stone := _stones[i]
		if elapsed < stone.impact:
			continue
		_stones.remove_at(i)
		var at: Vector3 = player.get("position", position)
		var delta: Vector3 = at - stone.position
		emit_feedback(&"stone_impact", {"position": stone.position})
		if _leap.is_empty() and _pit.is_empty() and Vector2(delta.x, delta.z).length() < stone.radius:
			emit_feedback(&"stone_hit", {"position": stone.position, "damage": 9})


func get_state() -> Dictionary:
	return super.get_state().merged({"position": position, "altitude": altitude,
		"collapse": collapse, "pillars": _pillars.duplicate(true), "falling": not _pit.is_empty(),
		"companions": _cast.duplicate(true), "stones": _stones.duplicate(true)})
