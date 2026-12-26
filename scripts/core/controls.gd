extends RefCounted

const DEADZONE := 0.18


static func install() -> void:
	var defaults := {
		&"move_forward": [KEY_W, KEY_UP], &"move_back": [KEY_S, KEY_DOWN],
		&"move_left": [KEY_A, KEY_LEFT], &"move_right": [KEY_D, KEY_RIGHT],
		&"light": [KEY_J], &"heavy": [KEY_E, KEY_K], &"parry": [KEY_L], &"dodge": [KEY_F],
		&"swap_next": [KEY_Q], &"flask": [KEY_R], &"skill": [KEY_U], &"forma": [KEY_G], &"ultimate": [KEY_H],
		&"charge": [KEY_C],
		&"lock_target": [KEY_TAB], &"pause_game": [KEY_ESCAPE, KEY_P],
		&"look_left": [], &"look_right": [], &"look_up": [], &"look_down": [],
	}
	for action in defaults:
		if not InputMap.has_action(action):
			InputMap.add_action(action, DEADZONE)
		for key in defaults[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)
	_mouse(&"light", MOUSE_BUTTON_LEFT)
	_mouse(&"heavy", MOUSE_BUTTON_RIGHT)
	_mouse(&"parry", MOUSE_BUTTON_MIDDLE)
	_button(&"light", JOY_BUTTON_X)
	_button(&"heavy", JOY_BUTTON_Y)
	_button(&"parry", JOY_BUTTON_B)
	_button(&"parry", JOY_BUTTON_LEFT_SHOULDER)
	_button(&"dodge", JOY_BUTTON_A)
	_button(&"swap_next", JOY_BUTTON_DPAD_RIGHT)
	_button(&"flask", JOY_BUTTON_DPAD_DOWN)
	_button(&"skill", JOY_BUTTON_RIGHT_SHOULDER)
	_button(&"pause_game", JOY_BUTTON_START)
	_button(&"lock_target", JOY_BUTTON_RIGHT_STICK)
	_axis(&"move_left", JOY_AXIS_LEFT_X, -1)
	_axis(&"move_right", JOY_AXIS_LEFT_X, 1)
	_axis(&"move_forward", JOY_AXIS_LEFT_Y, -1)
	_axis(&"move_back", JOY_AXIS_LEFT_Y, 1)
	_axis(&"look_left", JOY_AXIS_RIGHT_X, -1)
	_axis(&"look_right", JOY_AXIS_RIGHT_X, 1)
	_axis(&"look_up", JOY_AXIS_RIGHT_Y, -1)
	_axis(&"look_down", JOY_AXIS_RIGHT_Y, 1)


static func _mouse(action: StringName, button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	InputMap.action_add_event(action, event)


static func _button(action: StringName, button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	InputMap.action_add_event(action, event)


static func _axis(action: StringName, axis: JoyAxis, direction: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = direction
	InputMap.action_add_event(action, event)
