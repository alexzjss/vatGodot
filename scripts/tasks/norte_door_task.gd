extends "task_base.gd"

const KNOCKS := [7, 2]
const NEXT := {"boss": &"norte", "arena": &"barVelas", "task": &"Cena", "last": true}

var controls := {}
var next_leg := {}
var _groups: Array[int] = []
var _count := 0
var _quiet := 0.0
var _held := 0.0
var _open := 0.0
var _wrong := 0.0


func setup(data: Dictionary = {}) -> void:
	super.setup(data)
	controls = {}
	next_leg = {}
	_groups.clear()
	_count = 0
	_quiet = 0.0
	_held = 0.0
	_open = 0.0
	_wrong = 0.0
	hud.cinematic = true
	emit_feedback(&"player_pose", {"position": Vector3(sin(0.62), 0.0, -cos(0.62)) * 14.5, "yaw": PI - 0.62})
	emit_feedback(&"dialogue", {"line": "A porta preta de ferro, com um visor. A senha: sete batidas, depois duas."})
	_update_objective()


func _on_step(dt: float) -> void:
	if _open > 0.0:
		var previous := _open
		_open += dt
		if previous <= 0.6 and _open > 0.6:
			emit_feedback(&"door_open")
		if _open > 3.0:
			next_leg = context.get("to", NEXT).duplicate(true)
			emit_feedback(&"shift", next_leg)
			finish(&"exit")
	elif _wrong > 0.0:
		_wrong = maxf(0.0, _wrong - dt)
		if _wrong == 0.0:
			emit_feedback(&"visor", {"open": false})
	else:
		_try_knocks(dt)
	controls.erase("light")
	controls.erase("heavy")
	_update_objective()


func _try_knocks(dt: float) -> void:
	_held = _held + dt if controls.get("charge", false) else 0.0
	hud.skip = clampf(_held / 0.9, 0.0, 1.0)
	if _held >= 0.9:
		_pass()
		return
	_quiet += dt
	for input: StringName in [&"light", &"heavy"]:
		if controls.get(input, false):
			_count += 1
			_quiet = 0.0
			emit_feedback(&"knock", {"groups": _groups, "count": _count})
	if _count > 0 and _quiet > 0.85:
		_groups.append(_count)
		_count = 0
	if _count == 0 and not _groups.is_empty() and (_quiet > 2.6 or _groups.size() >= KNOCKS.size()):
		var matches := _groups == KNOCKS
		_groups.clear()
		if matches:
			_pass()
		else:
			_wrong = 1.8
			emit_feedback(&"visor", {"open": true})
			emit_feedback(&"dialogue", {"speaker": "Voz atrás da porta", "line": "Senha errada."})


func _pass() -> void:
	_open = 0.01
	hud.skip = 0.0
	emit_feedback(&"visor", {"open": true})


func _update_objective() -> void:
	hud.prompt = &"knock" if elapsed > 0.8 and _wrong <= 0.0 and _open <= 0.0 else &""
	set_objective(&"door", {"groups": _groups, "current": _count, "denied": _wrong > 0.0, "open": _open > 0.6})
