class_name PauseMenu
extends CanvasLayer
# A pausa: continuar, lista de golpes, opções, reiniciar e sair. O jogo decide quando pausa
# (game.paused); isto só mostra e responde.

var game: Game
var root: Control
var box: VBoxContainer
var side: Control
var back_: Art
var head: Label
var info: Label
var page := ""          # "", root, moves, options
var hero := 0           # whose moves are listed
var list: ScrollContainer
var _pad := false

class Art extends Control:
	var menu: PauseMenu
	var t := 0.0

	func _draw() -> void:
		var s := size
		var e := 1.0 - pow(1.0 - clampf(t * 5.0, 0.0, 1.0), 3.0)
		draw_rect(Rect2(Vector2.ZERO, s), Color(UiKit.INK, 0.72 * e))
		var w := 1500.0 if menu.page == "moves" else 700.0
		draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w * e + 110, 0), Vector2(w * e - 110, s.y), Vector2(0, s.y)]), Color(UiKit.INK, 0.93))
		UiKit.stroke(self, Vector2(w * e + 124, -20), Vector2(w * e - 96, s.y + 20), 34.0, UiKit.RED)
		UiKit.stroke(self, Vector2(-40, 196), Vector2(620 * e, 178), 20.0, UiKit.RED)
		var hints: Array = [[Prompts.key("accept"), "escolher"], [Prompts.key("back"), "voltar"]]
		if menu.page == "moves":
			hints.append([Prompts.key("tabs"), "herói"])
		UiKit.hints(self, Vector2(90, s.y - 34), hints)

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UiKit.theme()
	add_child(root)
	back_ = Art.new()
	back_.menu = self
	back_.set_anchors_preset(Control.PRESET_FULL_RECT)
	back_.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(back_)
	var col := VBoxContainer.new()
	col.position = Vector2(90, 40)
	col.add_theme_constant_override("separation", 14)
	root.add_child(col)
	side = col
	head = _label(col, 110, UiKit.PAPER)
	head.add_theme_font_override("font", UiKit.title())
	head.custom_minimum_size = Vector2(0, 150)
	box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	col.add_child(box)
	info = _label(col, 25, Color(0.85, 0.8, 0.95))
	info.autowrap_mode = TextServer.AUTOWRAP_WORD
	info.custom_minimum_size = Vector2(520, 100)
	visible = false

func _label(to: Node, size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", UiKit.INK)
	l.add_theme_constant_override("outline_size", 10)
	to.add_child(l)
	return l

func _process(_dt: float) -> void:
	var want: bool = game.paused and game.over == ""
	if want != visible:
		visible = want
		if want:
			back_.t = 0.0
			hero = game.active
			root_page()
		else:
			page = ""
	if not visible:
		return
	back_.t += 1.0 / 60.0   # the clock is stopped while paused
	var e := 1.0 - pow(1.0 - clampf(back_.t * 5.0, 0.0, 1.0), 3.0)
	side.position.x = 90.0 - (1.0 - e) * 500.0
	back_.queue_redraw()
	if _pad != Prompts.pad:
		_pad = Prompts.pad
		if page == "moves":
			moves()

func _page(n: String, title: String) -> void:
	page = n
	head.text = title
	info.text = ""
	list = null
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()

func _button(text: String, action: Callable, hint := "", focus := false) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(500, 0)
	b.add_theme_font_size_override("font_size", 34)
	b.pressed.connect(func():
		Snd.play("ui_ok", 0.6, 0.0)
		action.call())
	b.focus_entered.connect(func():
		info.text = hint
		Snd.play("ui", 0.4, 0.0))
	b.mouse_entered.connect(b.grab_focus)
	box.add_child(b)
	if focus:
		b.grab_focus()
	return b

func root_page(focus := 0) -> void:
	_page("root", "PAUSA")
	var all: Array = [
		_button("Continuar", game.set_paused.bind(false), "Volta para a luta."),
		_button("Lista de golpes", moves, "O que cada herói faz e com qual botão."),
		_button("Opções", options, "Som, qualidade e tela."),
	]
	if Game.setup.mode == "world":
		all.append(_button("Fugir da luta", func(): game.leave("menu"), "Volta para o mundo aberto."))
	else:
		all.append(_button("Reiniciar luta", func(): game.leave("again"), "Começa esta luta de novo."))
		all.append(_button("Sair para o menu", func(): game.leave("menu"), "A luta atual é perdida."))
	all[mini(focus, all.size() - 1)].grab_focus()

func options(focus := 0) -> void:
	_page("options", "OPÇÕES")
	var i := 0
	for o: Array in Settings.ROWS:
		var at := i
		_button("%s: %s" % [o[0], Settings.label(o[1])], func():
			Settings.cycle(o[1])
			options(at), o[2], i == focus)
		i += 1
	_button("Voltar", root_page.bind(2))

func moves() -> void:
	var id: String = game.heroes[hero].id
	_page("moves", "GOLPES")
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 18)
	box.add_child(tabs)
	for i in game.heroes.size():
		var l := _label(tabs, 36 if i == hero else 28, game.heroes[i].color if i == hero else Color(0.55, 0.5, 0.65))
		l.text = game.heroes[i].id.to_upper()
	list = ScrollContainer.new()
	list.custom_minimum_size = Vector2(1330, 640)
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(list)
	var rows := VBoxContainer.new()
	rows.custom_minimum_size = Vector2(1310, 0)
	rows.add_theme_constant_override("separation", 6)
	list.add_child(rows)
	for r: Array in MoveList.rows(id):
		if r[0] == "" and r[2] == "":
			_label(rows, 30, UiKit.RED.lerp(Color.WHITE, 0.25)).text = r[1]
			continue
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 20)
		rows.add_child(line)
		var key := _label(line, 24, UiKit.GOLD)
		key.text = r[0]
		key.custom_minimum_size = Vector2(280, 0)
		var name_ := _label(line, 26, UiKit.PAPER)
		name_.text = r[1]
		name_.custom_minimum_size = Vector2(350, 0)
		var text := _label(line, 21, Color(0.8, 0.76, 0.9))
		text.text = r[2]
		text.custom_minimum_size = Vector2(620, 0)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD
	var b := _button("Voltar", root_page.bind(1), "", true)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

func back() -> void:
	match page:
		"moves":
			root_page(1)
		"options":
			root_page(2)
		_:
			game.set_paused(false)

func _turn(by: int) -> void:
	hero = posmod(hero + by, game.heroes.size())
	Snd.play("ui", 0.6, 0.0)
	moves()

func _input(e: InputEvent) -> void:
	if not visible or e.is_echo() or Transition.busy():
		return
	# Esc and Start leave from the first page; deeper in they step back, as B does
	if (e.is_action_pressed("pause") and page != "root") or (e.is_action_pressed("ui_cancel") and not e.is_action_pressed("pause")):
		back()
		get_viewport().set_input_as_handled()
		return
	if page != "moves":
		return
	var by := 0
	if e is InputEventKey and e.pressed:
		by = -1 if e.physical_keycode == KEY_Q else 1 if e.physical_keycode == KEY_E else 0
	elif e is InputEventJoypadButton and e.pressed:
		by = -1 if e.button_index == JOY_BUTTON_LEFT_SHOULDER else 1 if e.button_index == JOY_BUTTON_RIGHT_SHOULDER else 0
	if by != 0:
		_turn(by)
		get_viewport().set_input_as_handled()
	# the list has no buttons of its own: up and down scroll it
	for d: Array in [["ui_up", -90], ["ui_down", 90]]:
		if e.is_action_pressed(d[0], true):
			list.scroll_vertical += d[1]
			get_viewport().set_input_as_handled()
