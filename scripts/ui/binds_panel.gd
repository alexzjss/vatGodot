class_name BindsPanel
extends Control

const UI := preload("res://scripts/ui/menu_ui.gd")
const Bindings := preload("res://scripts/progress/binds.gd")
const NAMES := {
	"jump": "Pular", "sprint": "Correr, segure", "goU": "Andar para frente", "goD": "Andar para trás",
	"goL": "Andar para a esquerda", "goR": "Andar para a direita", "light": "Golpe leve",
	"heavy": "Golpe pesado, segure para carregar", "parry": "Aparar", "dodge": "Esquiva, duas vezes avança",
	"skill": "Especial, segure para as skills", "slot0": "Skill 1", "slot1": "Skill 2", "slot2": "Skill 3",
	"aim": "Mirar ou usar a ferramenta em mãos", "cycle": "Próxima ferramenta", "cycleBack": "Ferramenta anterior",
	"grab": "Agarrar", "charge": "Carregar aura, segure", "ult": "Supremo, aura cheia", "awaken": "Transformar",
	"assist0": "Primeiro parceiro, segure para trocar", "assist1": "Segundo parceiro, segure para trocar",
	"lock": "Travar mira", "flask": "Beber do frasco (mundo aberto)", "map": "Mapa (mundo aberto)", "pause": "Pausa",
}

signal bindings_changed

var set_name := "kb"
var device := "xbox"
var action := ""
var place := -1
var listening := false
var _capture_cancelled := false
var rows: VBoxContainer
var preview: Label
var status: Label
var clear_button: Button
var restore_button: Button
var slots := {}
var _tab_buttons: Array[Button] = []


func _ready() -> void:
	Bindings.load_binds()
	var layout := UI.box(self)
	layout.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	UI.label(layout, "Controles", 49)
	var tabs := UI.box(layout, true)
	_tab_buttons.append(UI.button(tabs, "Teclado / Mouse", _select_tab.bind("kb")))
	_tab_buttons.append(UI.button(tabs, "Controle", _select_tab.bind("pad")))
	_tab_buttons[0].grab_focus()
	rows = UI.scroll(layout)
	status = UI.label(layout, "", 22)
	preview = UI.label(layout, "", 22)
	var footer := UI.box(layout, true)
	clear_button = UI.button(footer, "Limpar", clear_selected)
	restore_button = UI.button(footer, "Restaurar padrões", restore_defaults)
	_select_tab("kb")


func _select_tab(id: String) -> void:
	set_name = id
	action = ""
	place = -1
	listening = false
	status.text = ""
	UI.clear(rows)
	slots.clear()
	for key in Bindings.DEF[set_name]:
		var row := UI.box(rows, true)
		var name_label := UI.label(row, NAMES[key], 23)
		name_label.size_flags_horizontal = SIZE_EXPAND_FILL
		slots[key] = []
		for i in range(Bindings.PLACES[set_name]):
			var slot := UI.button(row, "", start_capture.bind(key, i))
			slot.custom_minimum_size.x = 104
			slots[key].append(slot)
	_refresh()


func start_capture(key: String, index: int) -> void:
	action = key
	place = index
	listening = true
	status.text = "Pressione um botão para %s · Esc cancela" % NAMES[key]
	_refresh()


func clear_selected() -> void:
	listening = false
	if action.is_empty():
		return
	var changed := Bindings.unbind(set_name, action, place)
	status.text = "Vínculo removido." if changed else "Não é possível remover este vínculo."
	_refresh()
	if changed:
		bindings_changed.emit()


func restore_defaults() -> void:
	listening = false
	Bindings.restore(set_name)
	status.text = "Padrões restaurados."
	_refresh()
	bindings_changed.emit()


func _refresh() -> void:
	var dev := "kb" if set_name == "kb" else device
	for key in slots:
		for i in range(slots[key].size()):
			slots[key][i].text = "…" if listening and key == action and i == place else Bindings.name_of(Bindings.BINDS[set_name][key][i], dev)
	var labels: Dictionary = Bindings.LABELS[dev]
	preview.text = "Leve  %s    Pesado  %s    Aparar  %s    Esquiva  %s" % [labels.light, labels.heavy, labels.parry, labels.dodge]
	clear_button.disabled = action.is_empty()


func consume_capture_cancelled() -> bool:
	var cancelled := _capture_cancelled
	_capture_cancelled = false
	return cancelled


func _input(event: InputEvent) -> void:
	var from := UI.device(event, device)
	if from in ["ps", "xbox"] and from != device:
		device = from
		_refresh()
	if not listening and event.is_pressed() and not event.is_echo():
		if (event is InputEventKey and event.physical_keycode == KEY_DELETE) or (
				event is InputEventJoypadButton and event.button_index == JOY_BUTTON_X):
			clear_selected()
			get_viewport().set_input_as_handled()
		elif (event is InputEventKey and event.physical_keycode == KEY_Q) or (
				event is InputEventJoypadButton and event.button_index == JOY_BUTTON_RIGHT_SHOULDER):
			var tab := 1 if set_name == "kb" else 0
			_select_tab("pad" if tab else "kb")
			_tab_buttons[tab].grab_focus()
			get_viewport().set_input_as_handled()
	if not listening or event.is_echo() or (not event.is_pressed() and not event is InputEventJoypadMotion):
		return
	if event is InputEventKey and (event.physical_keycode == KEY_ESCAPE or event.keycode == KEY_ESCAPE):
		listening = false
		_capture_cancelled = true
		status.text = "Captura cancelada."
		get_viewport().set_input_as_handled()
		_refresh()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		for button in [clear_button, restore_button] + _tab_buttons:
			if button.get_global_rect().has_point(get_global_mouse_position()):
				return
	var value: Variant = _binding_for(event)
	if value == null:
		return
	get_viewport().set_input_as_handled()
	if not Bindings.bindable(set_name, value):
		status.text = "Botão reservado. Tente outro."
		return
	Bindings.rebind(set_name, action, place, value)
	listening = false
	status.text = "Vínculo atualizado."
	_refresh()
	bindings_changed.emit()


func _binding_for(event: InputEvent) -> Variant:
	if set_name == "pad":
		if event is InputEventJoypadButton:
			return Bindings.JOY_BUTTONS.find_key(event.button_index)
		if event is InputEventJoypadMotion and event.axis_value >= 0.65:
			if event.axis == JOY_AXIS_TRIGGER_LEFT:
				return 6
			if event.axis == JOY_AXIS_TRIGGER_RIGHT:
				return 7
		return null
	if event is InputEventMouseButton:
		return Bindings.MOUSE.find_key(event.button_index)
	if not event is InputEventKey:
		return null
	var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if key in [KEY_SHIFT, KEY_CTRL, KEY_ALT]:
		var prefix: String = {KEY_SHIFT: "Shift", KEY_CTRL: "Control", KEY_ALT: "Alt"}[key]
		return prefix + ("Right" if event.location == KEY_LOCATION_RIGHT else "Left")
	if key >= KEY_A and key <= KEY_Z:
		return "Key" + char(key)
	if key >= KEY_0 and key <= KEY_9:
		return "Digit" + char(key)
	if key >= KEY_KP_0 and key <= KEY_KP_9:
		return "Numpad%d" % (key - KEY_KP_0)
	var name: Variant = Bindings.KEYS.find_key(key)
	if name != null:
		return name
	var key_text := OS.get_keycode_string(key)
	if key_text in ["Page Up", "Page Down"]:
		return key_text.replace(" ", "")
	if key_text.begins_with("F") and key_text.substr(1).is_valid_int() or key_text in [
		"Enter", "Space", "Tab", "Backspace", "CapsLock", "Delete", "Insert", "Home", "End", "NumLock", "ScrollLock", "Pause", "PrintScreen"]:
		return key_text
	return null
