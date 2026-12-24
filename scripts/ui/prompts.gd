class_name Prompts
extends Node
# Sabe se o último comando veio do teclado ou de um controle e diz o nome de cada botão.
# Use: Prompts.watch() uma vez; depois Prompts.pad e Prompts.key("light").

## true while the last thing touched was a gamepad
static var pad := false
static var _one: Prompts

## action: [keyboard, gamepad]
const KEYS := {
	"move": ["WASD", "Analógico E"], "camera": ["Mouse", "Analógico D"],
	"light": ["J", "X"], "heavy": ["K", "Y"], "dodge": ["Espaço", "A"], "parry": ["L", "B"],
	"skill": ["Q", "RB"], "skill2": ["F", "LT"], "skill3": ["G", "RT"], "tool": ["H", "▲"], "ult": ["V", "▼"], "awaken": ["X", "R3"],
	"swap": ["Tab", "◄ ►"], "pause": ["Esc", "Start"], "restart": ["Enter", "Start"], "menu": ["M", "Select"],
	"accept": ["Enter", "A"], "back": ["Esc", "B"], "tabs": ["Q E", "LB RB"],
}

static func key(action: String) -> String:
	return KEYS[action][1 if pad else 0]

static func watch() -> void:
	UiKit.bind()
	if _one != null and is_instance_valid(_one):
		return
	_one = Prompts.new()
	_one.process_mode = Node.PROCESS_MODE_ALWAYS
	pad = not Input.get_connected_joypads().is_empty()
	(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_one)

## what an event says about the device in use: 1 pad, 0 keyboard and mouse, -1 nothing
static func device_of(e: InputEvent) -> int:
	if e is InputEventJoypadButton and e.pressed:
		return 1
	if e is InputEventJoypadMotion and absf(e.axis_value) > 0.5:
		return 1
	if (e is InputEventKey or e is InputEventMouseButton) and e.pressed:
		return 0
	if e is InputEventMouseMotion and e.relative.length() > 3.0:
		return 0
	return -1

func _input(e: InputEvent) -> void:
	var d := device_of(e)
	if d >= 0:
		pad = d == 1
