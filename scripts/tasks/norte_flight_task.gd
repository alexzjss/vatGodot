extends "task_base.gd"

const SEATS := [Vector2(0, 0), Vector2(1, 0), Vector2(0, -0.75)]

var controls := {}
var drakes: Array[Dictionary] = []
var riders: Array[Dictionary] = []
var next_leg := {}
var _held := 0.0
var _said := false


func setup(data: Dictionary = {}) -> void:
	super.setup(data)
	controls = {}
	drakes.clear()
	riders.clear()
	next_leg = {}
	_held = 0.0
	_said = false
	for i in 2:
		drakes.append({"id": &"dragaofogo" if i == 0 else &"dragaogelo",
			"position": _path(i, 0.0), "yaw": 0.0, "state": &"fly"})
	var party: Array = data.get("party", [])
	for i in party.size():
		riders.append({"id": StringName(party[i]), "seat": SEATS[i] if i < SEATS.size() else SEATS[0]})
	hud.cinematic = true
	set_objective(&"landing", {"progress": 0.0, "skip": 0.0})


func _on_step(dt: float) -> void:
	var u := clampf(elapsed / 8.0, 0.0, 1.0)
	for i in drakes.size():
		var drake := drakes[i]
		var at := _path(i, u)
		var ahead := _path(i, minf(1.0, u + 0.02)) - at
		drake.position = at
		if u < 0.97:
			drake.yaw = atan2(ahead.x, ahead.z)
		if u > 0.92:
			drake.state = &"idle"
	for rider in riders:
		var seat: Vector2 = rider.seat
		var drake := drakes[int(seat.x)]
		var heading: float = drake.yaw
		var offset: Vector3 = context.get("seat_offset", Vector3.ZERO)
		rider.position = drake.position + (offset + Vector3(0.0, -0.8, seat.y)).rotated(Vector3.UP, heading)
		rider.yaw = heading
	_held = _held + dt if controls.get("charge", false) else 0.0
	hud.prompt = &"continue" if elapsed > 1.0 else &""
	if elapsed > 2.2 and not _said:
		_said = true
		emit_feedback(&"dialogue", {"line": "Lá embaixo, a cidade ao pé do monte, dividida entre quatro gangues de cores."})
	set_objective(&"landing", {"progress": u, "skip": clampf(_held / 0.9, 0.0, 1.0)})
	if elapsed > 9.0 or (elapsed > 1.0 and controls.get("continue", false)) or _held >= 0.9:
		hud.prompt = &""
		next_leg = {"boss": &"gangred", "arena": &"cidadeNorte", "task": &"Ruas",
			"retry": "Tentar de novo a partir das ruas"}
		emit_feedback(&"shift", next_leg)
		finish(&"exit")


func _path(i: int, u: float) -> Vector3:
	var k := smoothstep(0.0, 1.0, u)
	return Vector3(lerpf(-26.0, 0.0, k) + (4.6 if i else -4.6),
		lerpf(15.0, 0.0, smoothstep(0.45, 1.0, u)), lerpf(34.0, -1.0, k) + (2.4 if i else 0.0))


func get_state() -> Dictionary:
	return super.get_state().merged({"drakes": drakes.duplicate(true), "riders": riders.duplicate(true),
		"next": next_leg.duplicate(true)})
