class_name FormaState
extends RefCounted

signal event(kind: StringName, data: Dictionary)

const Roster := preload("res://scripts/combat/actors/roster.gd")
const TIMINGS := {
	"dourada": {"look": 1.35, "burst": 3.0, "held": 3.85, "end": 5.3},
	"prateada": {"look": 1.6, "burst": 3.2, "held": 4.0, "end": 5.5},
}

var roster: Roster
var id: StringName
var form: Dictionary = {}
var time := 0.0
var remaining := 0.0
var transforming := false
var used_low := false
var _burst := false


func _init(data: Roster = null) -> void:
	roster = data if data != null else Roster.new()


func forma_start(hero_id: StringName, hp: float, max_hp: float, aura: float) -> Dictionary:
	var forms := roster.forms_of(hero_id)
	var rules: Dictionary = roster.RULES.get("awake", {})
	if transforming or remaining > 0.0 or forms.is_empty() or rules.is_empty() or max_hp <= 0.0:
		return {}
	var low: bool = hp <= rules.low * 0.01 * max_hp and not used_low
	if not low and aura < 100.0:
		return {}
	id = forms.keys()[0]
	if not TIMINGS.has(id):
		return {}
	form = forms[id]
	used_low = used_low or low
	time = 0.0
	transforming = true
	_burst = false
	var result := {"aura": aura if low else 0.0, "safe": float(TIMINGS[id].end) + 0.9, "form": id}
	event.emit(&"forma_started", result)
	return result


func forma_step(dt: float, skip: bool = false, cinematic: bool = false) -> void:
	if remaining > 0.0 and not cinematic:
		remaining = maxf(0.0, remaining - dt)
		if remaining == 0.0:
			event.emit(&"forma_expired", {"form": id})
	if not transforming:
		return
	var limits: Dictionary = TIMINGS[id]
	time += dt
	if skip:
		if time > float(limits.look) * 0.6 and time < float(limits.burst) - 0.2:
			time = float(limits.burst) - 0.1
		elif time > float(limits.held) + 0.2 and time < float(limits.end) - 0.3:
			time = float(limits.end) - 0.05
	if not _burst and time >= limits.burst:
		_burst = true
		remaining = roster.RULES.awake.time
		event.emit(&"forma_burst", {"form": id, "reach": 5.5, "react": &"break"})
	if time > limits.end:
		transforming = false
		event.emit(&"forma_ended", {"form": id})


func active() -> Dictionary:
	return form if remaining > 0.0 else {}


func damage_multiplier() -> float:
	return roster.RULES.awake.dmg if remaining > 0.0 else 1.0


func rate_multiplier() -> float:
	return roster.RULES.awake.rate if remaining > 0.0 else 1.0


func forma_look() -> Dictionary:
	if not transforming:
		return {}
	var limits: Dictionary = TIMINGS[id]
	var amount := clampf((time - float(limits.look)) / (float(limits.burst) - float(limits.look)), 0.0, 1.0)
	var after: bool = time >= limits.burst
	if id == &"dourada":
		var catches: bool = time > limits.look and sin(time * (9.0 + 26.0 * amount)) + sin(time * 23.0) * 0.35 > 1.05 - 1.25 * amount
		var face := 0
		if time >= 0.55:
			face = 11 if time < float(limits.burst) - 0.12 else (9 if time < float(limits.held) + 0.1 else (0 if time < float(limits.held) + 0.6 else 10))
		return {"face": face, "hair": 1.0 if after else (0.9 if catches else 0.0), "eye": 0,
			"ki": (1.0 if time < limits.held else 0.8) if after else (0.75 if catches else 0.0),
			"close": time < limits.look or (time > float(limits.look) + 1.0 and time < float(limits.burst) - 0.2)}
	return {"face": 6 if time < float(limits.held) + 0.55 else 8,
		"hair": 1.0 if after else 0.6 * smoothstep(float(limits.look) + 0.2, limits.burst, time),
		"eye": 1 if after else 0, "ki": 0.55 if after else 0.3 * amount, "close": time < limits.look}


func forma_cam(pos: Vector3, yaw: float, head: Vector3, hand: Vector3) -> Dictionary:
	if not transforming:
		return {}
	var t := time
	var limits: Dictionary = TIMINGS[id]
	var forward := Vector3(sin(yaw), 0.0, cos(yaw))
	var side := Vector3(forward.z, 0.0, -forward.x)
	var shot := func(anchor: Vector3, ahead: float, across: float, up: float, fov: float, look_up: float = 0.04) -> Dictionary:
		return {"pos": anchor + forward * ahead + side * across + Vector3.UP * up,
			"look": anchor + Vector3.UP * look_up, "fov": fov, "kp": 400}
	var orbit := func(angle: float, radius: float, y: float, look: float, fov: float) -> Dictionary:
		var camera := pos + forward * cos(angle) * radius + side * sin(angle) * radius
		return {"pos": Vector3(camera.x, y, camera.z), "look": Vector3(pos.x, look, pos.z), "fov": fov, "kp": 60}
	if id == &"dourada":
		if t < 0.55:
			return shot.call(hand, 0.62 - 0.12 * t, 0.34, 0.08, 24.0, 0.0)
		if t < limits.look:
			var k := (t - 0.55) / (float(limits.look) - 0.55)
			return shot.call(head, 1.3 - 0.35 * k, 0.3 - 0.12 * k, -0.16, 30.0)
		if t < float(limits.look) + 1.0:
			var k := t - float(limits.look)
			return orbit.call(0.75 - 0.9 * k, 3.3 - 0.5 * k, 0.45, 1.05, 44.0)
		if t < float(limits.burst) - 0.2:
			return shot.call(head, 1.05 - 0.2 * (t - float(limits.look) - 1.0), -0.42, -0.08, 32.0)
		if t < float(limits.burst) + 0.4:
			return shot.call(head, 1.2 + 0.25 * (t - float(limits.burst)) / 0.4, 0.5, -0.12, 38.0, 0.03)
		if t < limits.held:
			var k := clampf((t - float(limits.burst) - 0.4) / (float(limits.held) - float(limits.burst) - 0.4), 0.0, 1.0)
			return orbit.call(0.55, 3.0 + 0.7 * k, 0.35, 1.25, 50.0 - 4.0 * k)
		return shot.call(head, 1.55 - 0.55 * smoothstep(limits.held, float(limits.end) - 0.25, t), 0.08, -0.07, 29.0, 0.03)
	if t < limits.look:
		var k := t / float(limits.look)
		return shot.call(head, 1.0 - 0.1 * k, 0.75 - 0.2 * k, 0.02, 30.0)
	if t < limits.burst:
		var k := (t - float(limits.look)) / (float(limits.burst) - float(limits.look))
		return orbit.call(-1.25 + 1.25 * k, 3.6 - 0.9 * k, 0.7 + 0.25 * k, 1.1, 40.0)
	if t < limits.held:
		var k := (t - float(limits.burst)) / (float(limits.held) - float(limits.burst))
		return orbit.call(0.0, 3.2 + 1.1 * smoothstep(0.0, 1.0, k), 0.4, 1.25, 50.0)
	return shot.call(head, 0.95 - 0.2 * smoothstep(limits.held, float(limits.end) - 0.25, t), 0.04, -0.01, 27.0, 0.02)
