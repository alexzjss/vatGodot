extends RefCounted

const STEP := 1.0 / 120.0

var id: StringName
var elapsed := 0.0
var phase := 0
var result: StringName
var context := {}
var objectives := {}
var hud := {}
var _events: Array[Dictionary] = []


func setup(data: Dictionary = {}) -> void:
	context = data.duplicate(true)
	elapsed = 0.0
	phase = int(data.get("at", 0))
	result = &""
	objectives.clear()
	hud.clear()
	_events.clear()


func was_walked(key: StringName) -> bool:
	var walked: Variant = context.get("walked")
	return walked is Array and key in walked


func step(dt: float) -> void:
	if is_finished() or not is_equal_approx(dt, STEP):
		return
	elapsed += STEP
	_on_step(STEP)


func _on_step(_dt: float) -> void:
	pass


func on_damage(target: StringName, amount: float, details := {}) -> void:
	if not is_finished() and amount > 0.0:
		emit_feedback(&"damage", {"target": target, "amount": amount, "details": details})


func on_kill(target: StringName, details := {}) -> void:
	if not is_finished():
		emit_feedback(&"kill", {"target": target, "details": details})


func on_phase(index: int) -> void:
	if not is_finished() and index != phase:
		phase = index
		emit_feedback(&"phase", {"index": phase})


func set_objective(key: StringName, value: Dictionary) -> void:
	objectives[key] = value.duplicate(true)


func finish(outcome: StringName) -> void:
	if not is_finished() and outcome != &"":
		result = outcome
		emit_feedback(&"finished", {"result": result})


func is_finished() -> bool:
	return result != &""


func get_state() -> Dictionary:
	return {"id": id, "elapsed": elapsed, "phase": phase, "result": result,
		"objectives": objectives.duplicate(true), "hud": hud.duplicate(true)}


func emit_feedback(kind: StringName, payload := {}) -> void:
	_events.append({"kind": kind, "data": payload.duplicate(true)})


func drain_feedback() -> Array[Dictionary]:
	var events := _events
	_events = []
	return events
