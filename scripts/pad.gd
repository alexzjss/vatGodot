class_name Pad
extends Object
# o que a Godot não traz de fábrica para o controle nas telas: A confirma e B volta

static func bind() -> void:
	for pair: Array in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var e := InputEventJoypadButton.new()
		e.button_index = pair[1]
		e.device = -1
		if not InputMap.action_has_event(pair[0], e):
			InputMap.action_add_event(pair[0], e)

## presses the "Voltar" of the page, if it has one
static func back(box: Node) -> bool:
	for c in box.get_children():
		if c is Button and (c as Button).text == "Voltar":
			(c as Button).pressed.emit()
			return true
	return false

## the same page drawn again (an option cycled): the focus stays where it was
static func keep_focus(box: Node, at: int) -> void:
	var list := box.get_children().filter(func(c): return c is Button and not c.is_queued_for_deletion())
	if at < list.size() and not list[at].disabled:
		list[at].grab_focus()
