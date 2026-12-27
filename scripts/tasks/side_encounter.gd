extends "task_base.gd"

const Shift := preload("encounter_shift.gd")

var player := {}
var next_leg := {}
var transition := {}
var boss_id: StringName
var _outro := -1.0
var _outcome: StringName


static func load_data(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


func setup(data: Dictionary = {}) -> void:
	super.setup(data)
	player = data.get("player", {}).duplicate(true)
	boss_id = StringName(data.get("boss", ""))
	next_leg = {}
	transition = {}
	_outro = -1.0
	hud.cinematic = false


func _begin_exit(delay: float, leg := {}, outcome := &"win") -> void:
	_outro = delay
	_outcome = &"exit" if not leg.is_empty() else outcome
	next_leg = leg.duplicate(true)
	hud.cinematic = true


func _step_exit(dt: float) -> bool:
	if _outro < 0.0:
		return false
	_outro = maxf(0.0, _outro - dt)
	if _outro == 0.0:
		if not next_leg.is_empty():
			transition = Shift.new().shift(context.merged({"player": player}, true), next_leg)
			emit_feedback(&"shift", {"leg": next_leg, "transition": transition})
		finish(_outcome)
	return true


func get_state() -> Dictionary:
	return super.get_state().merged({"player": player.duplicate(true),
		"next_leg": next_leg.duplicate(true), "transition": transition.duplicate(true)})
