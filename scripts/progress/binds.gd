class_name Binds
extends RefCounted

const Store := preload("res://scripts/progress/save_service.gd")
const KEY := "vat-binds"
const PLACES := {"kb": 3, "pad": 2}
const DEF := {
	"kb": {
		"goU": ["KeyW", "ArrowUp"], "goD": ["KeyS", "ArrowDown"],
		"goL": ["KeyA", "ArrowLeft"], "goR": ["KeyD", "ArrowRight"],
		"jump": ["Space"], "sprint": ["ShiftLeft"], "light": ["Mouse0", "KeyJ"],
		"heavy": ["KeyE", "KeyK", "Mouse1"], "parry": ["Mouse2", "KeyL"],
		"dodge": ["KeyF"], "skill": ["KeyQ", "KeyI"], "slot0": ["Digit1"],
		"slot1": ["Digit2"], "slot2": ["Digit3"], "aim": ["KeyZ"],
		"cycle": ["KeyB", "WheelDown"], "cycleBack": ["WheelUp"], "grab": ["KeyG"],
		"charge": ["KeyR"], "ult": ["KeyV"], "awaken": ["KeyT"], "assist0": ["KeyC"],
		"assist1": ["KeyX"], "lock": ["Tab"], "pause": ["KeyP"], "flask": ["KeyH"],
		"map": ["KeyM"],
	},
	"pad": {
		"jump": [10], "sprint": [], "light": [2], "heavy": [3], "parry": [1, 4],
		"dodge": [0], "skill": [5], "aim": [4], "cycle": [], "cycleBack": [], "grab": [7],
		"charge": [6], "ult": [13], "awaken": [12], "assist0": [14], "assist1": [15],
		"lock": [11], "pause": [9], "flask": [8], "map": [],
	},
}
const MENU_KEY := {
	"Enter": ["confirm"], "Space": ["confirm"], "Escape": ["back"], "ArrowUp": ["up"],
	"ArrowDown": ["down"], "ArrowLeft": ["left"], "ArrowRight": ["right"], "KeyW": ["up"],
	"KeyS": ["down"], "KeyA": ["left"], "KeyD": ["right"], "KeyQ": ["tab"], "Delete": ["clear"],
}
const MENU_PAD := {0: "confirm", 1: "back", 2: "clear", 5: "tab", 12: "up", 13: "down", 14: "left", 15: "right"}
const TAKEN := "^(Escape|F5|F11|F12|Meta.*|ContextMenu|PrintScreen)$"
const NAMES := {
	"Mouse0": "LMB", "Mouse1": "MMB", "Mouse2": "RMB", "Mouse3": "Mouse 4",
	"Mouse4": "Mouse 5", "WheelUp": "Roda ▲", "WheelDown": "Roda ▼", "ShiftLeft": "Shift",
	"ShiftRight": "R Shift", "ControlLeft": "Ctrl", "ControlRight": "R Ctrl", "AltLeft": "Alt",
	"AltRight": "AltGr", "ArrowUp": "▲", "ArrowDown": "▼", "ArrowLeft": "◀", "ArrowRight": "▶",
	"CapsLock": "Caps", "Backspace": "Backsp", "PageUp": "PgUp", "PageDown": "PgDn",
}
const PADS := {
	"xbox": ["A", "B", "X", "Y", "LB", "RB", "LT", "RT", "View", "Menu", "L3", "R3", "▲", "▼", "◀", "▶", "Guide"],
	"ps": ["✕", "○", "□", "△", "L1", "R1", "L2", "R2", "Share", "Options", "L3", "R3", "▲", "▼", "◀", "▶", "PS", "Touchpad"],
}
const MENU := {
	"xbox": {"confirm": "A", "back": "B", "tab": "RB", "clear": "X", "move": "LS", "look": "RS"},
	"ps": {"confirm": "✕", "back": "○", "tab": "R1", "clear": "□", "move": "LS", "look": "RS"},
	"kb": {"confirm": "Enter", "back": "Esc", "tab": "Q", "clear": "Del", "look": "Mouse"},
}
const ACTIONS := {
	"goU": &"move_forward", "goD": &"move_back", "goL": &"move_left", "goR": &"move_right",
	"lock": &"lock_target", "pause": &"pause_game", "cycleBack": &"cycle_back",
	"cycle": &"swap_next", "ult": &"ultimate", "awaken": &"forma",
}
const MOUSE := {
	"Mouse0": MOUSE_BUTTON_LEFT, "Mouse1": MOUSE_BUTTON_RIGHT, "Mouse2": MOUSE_BUTTON_MIDDLE,
	"Mouse3": MOUSE_BUTTON_XBUTTON1, "Mouse4": MOUSE_BUTTON_XBUTTON2,
	"WheelUp": MOUSE_BUTTON_WHEEL_UP, "WheelDown": MOUSE_BUTTON_WHEEL_DOWN,
}
const KEYS := {
	"ArrowUp": KEY_UP, "ArrowDown": KEY_DOWN, "ArrowLeft": KEY_LEFT, "ArrowRight": KEY_RIGHT,
	"ShiftLeft": KEY_SHIFT, "ShiftRight": KEY_SHIFT, "ControlLeft": KEY_CTRL,
	"ControlRight": KEY_CTRL, "AltLeft": KEY_ALT, "AltRight": KEY_ALT,
	"Backquote": KEY_QUOTELEFT, "Backslash": KEY_BACKSLASH, "BracketLeft": KEY_BRACKETLEFT,
	"BracketRight": KEY_BRACKETRIGHT, "Comma": KEY_COMMA, "Equal": KEY_EQUAL, "Minus": KEY_MINUS,
	"Period": KEY_PERIOD, "Quote": KEY_APOSTROPHE, "Semicolon": KEY_SEMICOLON, "Slash": KEY_SLASH,
	"IntlBackslash": KEY_LESS, "NumpadAdd": KEY_KP_ADD, "NumpadSubtract": KEY_KP_SUBTRACT,
	"NumpadMultiply": KEY_KP_MULTIPLY, "NumpadDivide": KEY_KP_DIVIDE,
	"NumpadDecimal": KEY_KP_PERIOD, "NumpadEnter": KEY_KP_ENTER,
}
const JOY_BUTTONS := {
	0: JOY_BUTTON_A, 1: JOY_BUTTON_B, 2: JOY_BUTTON_X, 3: JOY_BUTTON_Y,
	4: JOY_BUTTON_LEFT_SHOULDER, 5: JOY_BUTTON_RIGHT_SHOULDER, 8: JOY_BUTTON_BACK,
	9: JOY_BUTTON_START, 10: JOY_BUTTON_LEFT_STICK, 11: JOY_BUTTON_RIGHT_STICK,
	12: JOY_BUTTON_DPAD_UP, 13: JOY_BUTTON_DPAD_DOWN, 14: JOY_BUTTON_DPAD_LEFT,
	15: JOY_BUTTON_DPAD_RIGHT, 16: JOY_BUTTON_GUIDE, 17: JOY_BUTTON_TOUCHPAD,
	18: JOY_BUTTON_PADDLE1, 19: JOY_BUTTON_PADDLE2,
}
const DEADZONE := 0.18

static var BINDS := {"kb": {}, "pad": {}, "kbOf": {}}
static var LABELS := {
	"xbox": {}, "ps": {}, "kb": {},
	"touch": {
		"jump": "Pular", "sprint": "Correr", "slots": "Skills", "aim": "Mirar", "light": "Leve",
		"heavy": "Pesado", "dodge": "Esquiva", "parry": "Aparar", "skill": "Especial",
		"lock": "Travar", "pause": "Pausa", "move": "Direcional", "look": "Arraste",
		"confirm": "", "back": "", "tab": "", "clear": "", "charge": "Carregar", "grab": "Agarrar",
		"ult": "Supremo", "awaken": "Transformar", "assist0": "1", "assist1": "2",
		"flask": "Frasco", "map": "Mapa",
	},
}
static var _key_pattern := RegEx.create_from_string("^\\w{1,24}$")
static var _taken_pattern := RegEx.create_from_string(TAKEN)


static func load_binds() -> Dictionary:
	_load(Store.read_json(KEY, {}))
	apply_to_input_map()
	return BINDS


static func save_binds() -> void:
	_ensure_loaded()
	Store.write_json(KEY, {"kb": BINDS.kb, "pad": BINDS.pad})


static func restore(set_name: String) -> void:
	if not DEF.has(set_name):
		return
	_ensure_loaded()
	var saved := {"kb": BINDS.kb, "pad": BINDS.pad}
	saved[set_name] = DEF[set_name]
	_load(saved)
	_changed()


static func bindable(set_name: String, value: Variant) -> bool:
	if set_name == "kb":
		return value is String and _key_pattern.search(value) != null and _taken_pattern.search(value) == null
	return set_name == "pad" and value is int and value >= 0 and value < 20


static func unbind(set_name: String, action: String, idx: int) -> bool:
	_ensure_loaded()
	if not _has_place(set_name, action, idx):
		return false
	var places: Array = BINDS[set_name][action]
	for i in range(places.size()):
		if i != idx and places[i] != null:
			places[idx] = null
			_changed()
			return true
	return false


static func rebind(set_name: String, action: String, idx: int, value: Variant) -> Dictionary:
	_ensure_loaded()
	if not _has_place(set_name, action, idx) or not bindable(set_name, value):
		return {}
	var layout: Dictionary = BINDS[set_name]
	var places: Array = layout[action]
	var old: Variant = places[idx]
	if old == value:
		return {}
	var own := places.find(value)
	if own != -1:
		places[own] = old
		places[idx] = value
		_changed()
		return {}
	var from: Variant = null
	var empty := false
	for other in layout:
		var other_places: Array = layout[other]
		var j := other_places.find(value)
		if other == action or j == -1 or _shared(set_name, action, other, idx, value):
			continue
		var back: Variant = old
		if other_places.has(old):
			back = null
		for third in layout:
			if third != action and third != other and layout[third].has(old) and not (set_name == "pad" and third == "aim"):
				back = null
				break
		other_places[j] = back
		from = other
		empty = other_places.count(null) == other_places.size()
	places[idx] = value
	_changed()
	return {"from": from, "empty": empty}


static func key_name(code: String) -> String:
	if NAMES.has(code):
		return NAMES[code]
	if code.begins_with("Key"):
		return code.substr(3)
	if code.begins_with("Digit"):
		return code.substr(5)
	if code.begins_with("Numpad"):
		return "Num " + code.substr(6)
	if code.begins_with("Mouse") and code.substr(5).is_valid_int() and not code.substr(5).begins_with("-"):
		return "Mouse " + str(int(code.substr(5)) + 1)
	return code


static func pad_name(btn: int, dev: String) -> String:
	var names: Array = PADS.get(dev, PADS.xbox)
	return names[btn] if btn >= 0 and btn < names.size() else "Botão " + str(btn)


static func name_of(val: Variant, dev: String) -> String:
	if val == null:
		return ""
	return key_name(val) if dev == "kb" else pad_name(val, dev)


static func pads(btn_idx: int) -> Array:
	_ensure_loaded()
	var actions := []
	for action in BINDS.pad:
		if BINDS.pad[action].has(btn_idx):
			actions.append(action)
	return actions


static func apply_to_input_map() -> void:
	_ensure_loaded()
	for id in DEF.kb:
		var action: StringName = ACTIONS.get(id, StringName(id))
		if not InputMap.has_action(action):
			InputMap.add_action(action, DEADZONE)
		InputMap.action_erase_events(action)
		for code in BINDS.kb[id]:
			if code == null:
				continue
			var event := _key_event(code)
			if event != null:
				InputMap.action_add_event(action, event)
		for btn in BINDS.pad.get(id, []):
			if btn != null:
				_add_pad(action, btn)
	var escape := InputEventKey.new()
	escape.physical_keycode = KEY_ESCAPE
	InputMap.action_add_event(&"pause_game", escape)
	_axis(&"move_left", JOY_AXIS_LEFT_X, -1)
	_axis(&"move_right", JOY_AXIS_LEFT_X, 1)
	_axis(&"move_forward", JOY_AXIS_LEFT_Y, -1)
	_axis(&"move_back", JOY_AXIS_LEFT_Y, 1)


static func _ensure_loaded() -> void:
	if BINDS.kb.is_empty():
		_load(Store.read_json(KEY, {}))


static func _load(saved: Dictionary) -> void:
	saved = saved.duplicate(true)
	var kb: Variant = saved.get("kb")
	if kb is Dictionary and kb.get("jump") == null:
		var dodge: Variant = kb.get("dodge")
		if dodge is Array:
			kb.dodge = dodge.filter(func(v: Variant) -> bool: return v != null and v != "" and v != "Space" and v != "ShiftLeft")
			if kb.dodge.is_empty():
				kb.erase("dodge")
		if kb.get("parry") is Array:
			kb.parry = kb.parry.map(func(v: Variant) -> Variant: return null if v == "KeyF" else v)
	for set_name in PLACES:
		var own: Variant = saved.get(set_name)
		if not own is Dictionary:
			own = {}
		var layout := {}
		var used := {}
		for action in DEF[set_name]:
			var source: Variant = own.get(action)
			if not source is Array:
				source = DEF[set_name][action]
			var places := []
			for i in range(PLACES[set_name]):
				var value: Variant = source[i] if i < source.size() else null
				if set_name == "pad" and value is float and value >= 0 and value < 20 and floorf(value) == value:
					value = int(value)
				if not bindable(set_name, value) or (set_name == "kb" and used.has(value)):
					value = null
				else:
					used[value] = true
				places.append(value)
			layout[action] = places
		BINDS[set_name] = layout
	_refresh()


static func _refresh() -> void:
	BINDS.kbOf = {}
	for action in BINDS.kb:
		for code in BINDS.kb[action]:
			if code != null:
				BINDS.kbOf[code] = action
	for dev in MENU:
		var layout: Dictionary = BINDS.kb if dev == "kb" else BINDS.pad
		var labels: Dictionary = LABELS[dev]
		labels.merge(MENU[dev], true)
		for action in layout:
			labels[action] = "–"
			for value in layout[action]:
				if value != null:
					labels[action] = name_of(value, dev)
					break
	var kb: Dictionary = LABELS.kb
	var dirs := [kb.goU, kb.goL, kb.goD, kb.goR]
	var compact := dirs.all(func(label: String) -> bool: return label.length() == 1)
	kb.move = ("" if compact else " ").join(dirs)
	kb.slots = " ".join([kb.slot0, kb.slot1, kb.slot2])
	if kb.pause == "–":
		kb.pause = "Esc"
	for dev in ["xbox", "ps"]:
		var labels: Dictionary = LABELS[dev]
		labels.slots = "%s + %s %s %s" % [labels.skill, labels.light, labels.heavy, labels.parry]


static func _changed() -> void:
	_refresh()
	save_binds()
	apply_to_input_map()


static func _has_place(set_name: String, action: String, idx: int) -> bool:
	return DEF.has(set_name) and DEF[set_name].has(action) and idx >= 0 and idx < PLACES[set_name]


static func _shared(set_name: String, action: String, other: String, idx: int, value: Variant) -> bool:
	if set_name != "pad" or (action != "aim" and other != "aim"):
		return false
	var places: Array = BINDS.pad[other if action == "aim" else action]
	for i in range(places.size()):
		if places[i] != null and places[i] != value and (action == "aim" or i != idx):
			return true
	return false


static func _key_event(code: String) -> InputEvent:
	if MOUSE.has(code):
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE[code]
		return mouse
	var keycode: Key = KEYS.get(code, KEY_NONE)
	if keycode == KEY_NONE:
		if code.length() == 4 and code.begins_with("Key"):
			keycode = OS.find_keycode_from_string(code.substr(3))
		elif code.length() == 6 and code.begins_with("Digit"):
			keycode = OS.find_keycode_from_string(code.substr(5))
		elif code.length() == 7 and code.begins_with("Numpad") and code.substr(6).is_valid_int():
			keycode = (KEY_KP_0 + int(code.substr(6))) as Key
		elif code in ["Enter", "Space", "Tab", "Backspace", "CapsLock", "Delete", "Insert",
				"Home", "End", "PageUp", "PageDown", "NumLock", "ScrollLock", "Pause"] or (
				code.begins_with("F") and code.substr(1).is_valid_int()):
			keycode = OS.find_keycode_from_string(code)
	if keycode == KEY_NONE:
		return null
	var key := InputEventKey.new()
	key.physical_keycode = keycode
	if keycode in [KEY_SHIFT, KEY_CTRL, KEY_ALT]:
		key.location = KEY_LOCATION_RIGHT if code.ends_with("Right") else KEY_LOCATION_LEFT
	return key


static func _add_pad(action: StringName, btn: int) -> void:
	if btn == 6 or btn == 7:
		_axis(action, JOY_AXIS_TRIGGER_LEFT if btn == 6 else JOY_AXIS_TRIGGER_RIGHT, 1)
	elif JOY_BUTTONS.has(btn):
		var event := InputEventJoypadButton.new()
		event.button_index = JOY_BUTTONS[btn]
		InputMap.action_add_event(action, event)


static func _axis(action: StringName, axis: JoyAxis, direction: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = direction
	InputMap.action_add_event(action, event)
