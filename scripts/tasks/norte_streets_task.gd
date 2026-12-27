extends "squad_controller.gd"

const ORDER := [&"gangred", &"gangblue", &"ganggreen", &"gangyellow",
	&"gangyellow", &"ganggreen", &"gangred", &"gangblue"]
const STREET := {&"gangred": Vector3(12, 0, -3.4), &"gangblue": Vector3(12, 0, 3.4),
	&"ganggreen": Vector3(-12, 0, 3.4), &"gangyellow": Vector3(-12, 0, -3.4)}
const START := [Vector3(-3.6, 0, -5), Vector3(0, 0, -6), Vector3(3.6, 0, -5)]
const MOVES := [{"id": &"swing", "from": 2.9, "w": 3}, {"id": &"jab", "from": 3.1, "w": 2},
	{"id": &"slam", "from": 2.6, "w": 1}, {"id": &"ram", "from": 5.6, "w": 1}]

var next_leg := {}
var _sent := 0
var _down := 0
var _gap := 0.4
var _clear := 0.0
var _outro := -1.0


func setup(data: Dictionary = {}) -> void:
	super.setup(data.merged({"pool": ORDER.size(), "waves": [], "moves": MOVES}, true))
	next_leg = {}
	_sent = 0
	_down = 0
	_gap = 0.4
	_clear = 0.0
	_outro = -1.0
	hud.cinematic = false
	for at: Vector3 in START:
		_enlist(at, at)
	_update_objective()


func _on_step(dt: float) -> void:
	if suspended:
		return
	if _outro >= 0.0:
		var previous := _outro
		_outro += dt
		if previous <= 1.4 and _outro > 1.4:
			emit_feedback(&"dialogue", {"line": "Ninguém morreu. Os capangas ficam no chão, desacordados."})
		if _outro > 3.8:
			next_leg = {"boss": &"norte", "arena": &"cidadeNorte", "task": &"Porta", "last": true}
			emit_feedback(&"shift", next_leg)
			finish(&"exit")
		return
	super._on_step(dt)
	if _sent < ORDER.size() and live_count() < 3:
		_gap -= dt
		if _gap < 0.0:
			var at: Vector3 = STREET[ORDER[_sent]]
			_enlist(at, at * 0.5)
			_gap = 1.6
	if _down == ORDER.size():
		_clear += dt
		if _clear > 1.2:
			hud.cinematic = true
			_outro = 0.0
	_update_objective()


func strike(slot: int, amount: float, from: Vector3, heavy := false, quiet := false) -> float:
	var damage := super.strike(slot, amount, from, heavy, quiet)
	if damage > 0.0 and members[slot].state == &"blown":
		members[slot].state = &"yield"
		members[slot].velocity = Vector3.ZERO
		members[slot].altitude = 0.0
		_down += 1
		_gap = maxf(_gap, 0.8)
		emit_feedback(&"knockout", {"slot": slot, "target": members[slot].id})
		_update_objective()
	return damage


func _enlist(at: Vector3, goal: Vector3) -> void:
	var slot := spawn({"id": ORDER[_sent], "hp": 240, "from": at, "to": goal,
		"tune": {"block": 0.12, "beside": 0.7, "gap": [[0.3, 0.7]]}})
	if slot >= 0:
		members[slot].yaw = atan2(-at.x, -at.z)
		_sent += 1


func _update_objective() -> void:
	set_objective(&"waves", {"label": "Capangas", "total": ORDER.size(), "sent": _sent,
		"alive": live_count(), "remaining": ORDER.size() - _down, "progress": 1.0 - float(_down) / ORDER.size()})
