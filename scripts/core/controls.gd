extends RefCounted

const Binds := preload("res://scripts/progress/binds.gd")
const DEADZONE := 0.18


static func install() -> void:
	Binds.apply_to_input_map()
	_axis(&"look_left", JOY_AXIS_RIGHT_X, -1)
	_axis(&"look_right", JOY_AXIS_RIGHT_X, 1)
	_axis(&"look_up", JOY_AXIS_RIGHT_Y, -1)
	_axis(&"look_down", JOY_AXIS_RIGHT_Y, 1)


static func _axis(action: StringName, axis: JoyAxis, direction: float) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, DEADZONE)
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = direction
	InputMap.action_add_event(action, event)
