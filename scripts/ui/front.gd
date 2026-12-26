extends CanvasLayer

const UI := preload("res://scripts/ui/menu_ui.gd")
const Palco := preload("res://scripts/ui/palco.gd")
const KeyArt := preload("res://scripts/ui/keyart.gd")
const Equip := preload("res://scripts/ui/equip_panel.gd")
const Camp := preload("res://scripts/ui/camp_panel.gd")
const ControlsPanel := preload("res://scripts/ui/binds_panel.gd")
const Loading := preload("res://scripts/ui/loading_screen.gd")
const Options := preload("res://scripts/progress/options_store.gd")
const Binds := preload("res://scripts/progress/binds.gd")
const Campaign := preload("res://scripts/progress/campaign_progress.gd")
const GearData := preload("res://scripts/progress/gear.gd")

signal launch_requested(setup: Dictionary)
signal options_changed

var confirm: Button
var world: Button
var trio: Button
var tips: Label
var screen: StringName
var panel: Control
var device := "kb"
var _page: Control
var _palco: Control
var _opts := {}
var _menu_buttons: Array[Button] = []


func _ready() -> void:
	Binds.load_binds()
	open_screen(Session.route)


func open_screen(screen_name: StringName, opts := {}) -> void:
	if screen_name not in [&"title", &"menu", &"chars", &"stage", &"equip", &"controls", &"options", &"camp", &"loading", &"story", &"ending"]:
		return
	screen = screen_name
	_opts = opts.duplicate()
	if is_instance_valid(_page):
		remove_child(_page)
		_page.queue_free()
	panel = null
	_palco = null
	confirm = null
	tips = null
	_menu_buttons.clear()
	_page = Control.new()
	add_child(_page)
	_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = UI.INK
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_full(shade)
	match screen:
		&"title": _title()
		&"menu": _menu()
		&"chars": _chars()
		&"stage": _stage()
		&"equip": _equip()
		&"controls": _controls()
		&"options": _options()
		&"camp": _camp()
		&"loading": _loading()
		&"story": _story()
		&"ending": _ending()
	if screen != &"loading":
		tips = UI.label(_page, "", 24)
		tips.add_theme_color_override(&"font_shadow_color", Color.BLACK)
		tips.add_theme_constant_override(&"shadow_offset_y", 2)
		UI.rect(tips, 0.045, 0.94, 0.96, 0.99)
		_refresh_tips()


func _full(node: Control) -> void:
	_page.add_child(node)
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _stage_backdrop(centered: bool) -> void:
	_palco = Palco.new()
	_palco.centered = centered
	_palco.stage = _opts.get("stage_view")
	_full(_palco)


func _title() -> void:
	_stage_backdrop(true)
	var logo := UI.portrait(_page, UI.LOGO)
	UI.rect(logo, 0.28, 0.08, 0.72, 0.33)
	confirm = UI.button(_page, "Pressione para começar", Session.show_menu)
	UI.rect(confirm, 0.36, 0.81, 0.64, 0.87)
	confirm.grab_focus()


func _menu() -> void:
	_full(KeyArt.new())
	var logo := UI.portrait(_page, UI.LOGO)
	UI.rect(logo, 0.68, 0.055, 0.95, 0.26)
	var entries := UI.box(_page, false, 6)
	UI.rect(entries, 0.68, 0.32, 0.94, 0.88)
	_menu_item(entries, "História", Session.show_story)
	confirm = _menu_item(entries, "Duelo", Session.start_duel)
	trio = _menu_item(entries, "Duelo em trio", Session.start_trio_duel)
	world = _menu_item(entries, "Mundo Aberto", Session.start_world)
	_menu_item(entries, "Treino", open_screen.bind(&"chars", {"mode": &"training"}))
	_menu_item(entries, "Personagens", open_screen.bind(&"equip"))
	_menu_item(entries, "Controles", open_screen.bind(&"controls"))
	_menu_item(entries, "Opções", open_screen.bind(&"options"))
	if "shadow" in Campaign.cleared():
		_menu_item(entries, "O fim", open_screen.bind(&"ending"))
	confirm.grab_focus()


func _menu_item(parent: Control, words: String, run: Callable) -> Button:
	var button := UI.button(parent, words, run)
	button.flat = true
	button.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	button.add_theme_font_override(&"font", UI.font(true))
	button.add_theme_font_size_override(&"font_size", 37)
	button.set_meta(&"label", words)
	button.focus_entered.connect(_select_entry.bind(button))
	button.mouse_entered.connect(button.grab_focus)
	_menu_buttons.append(button)
	return button


func _select_entry(selected: Button) -> void:
	for button in _menu_buttons:
		button.text = button.get_meta(&"label") + ("   ›" if button == selected else "")


func _chars() -> void:
	var choices: Array = _opts.get("team", ["shinkai", "thomas", "mikhail"])
	var hero: String = _opts.get("hero", Options.load_options().hero)
	var gear := Equip.new()
	gear.mode = "view"
	gear.team = choices
	gear.hero_id = hero
	gear.standalone = false
	panel = gear
	_page.add_child(gear)
	UI.rect(gear, 0.03, 0.12, 0.97, 0.89)
	var nav := UI.box(_page, true)
	UI.rect(nav, 0.045, 0.035, 0.87, 0.10)
	UI.button(nav, "Voltar", _go_back)
	UI.button(nav, "Cenário   ›", _pick_stage)
	UI.button(nav, "Explorar", _explore)


func _explore() -> void:
	var selection := _opts.duplicate()
	selection.hero = panel.hero_id
	open_screen(&"camp", {"hero": selection.hero, "close": open_screen.bind(&"chars", selection)})


func _pick_stage() -> void:
	var next := _opts.duplicate()
	next.hero = panel.hero_id
	next.char_back = next.get("back", &"menu")
	next.erase("back")
	open_screen(&"stage", next)


func _stage() -> void:
	var column := UI.box(_page)
	UI.rect(column, 0.06, 0.12, 0.45, 0.86)
	var art := UI.portrait(_page, "fighters/%s/splash.webp" % _opts.get("hero", "shinkai"))
	UI.rect(art, 0.43, 0.06, 0.96, 0.93)
	UI.label(column, "Cenário", 53)
	confirm = UI.button(column, "Pátio em ruínas   ›", _choose_arena)
	confirm.grab_focus()
	UI.button(column, "Voltar", _go_back)


func _choose_arena() -> void:
	var setup := {"mode": _opts.get("mode", &"duel"), "party": [StringName(_opts.get("hero", "shinkai"))],
		"boss": &"cronos", "arena": &"courtyard"}
	if setup.mode == &"training":
		setup.boss = &"dummy"
		open_screen(&"loading", {"party": setup.party, "done": Session.start_duel.bind(setup), "back": &"stage"})
		return
	if _opts.has("chapter"):
		setup.chapter = _opts.chapter
	if setup.mode == &"duel" and setup.party[0] == &"shinkai":
		open_screen(&"loading", {"party": setup.party, "done": Session.start_duel, "back": &"stage"})
	else:
		launch_requested.emit(setup)
		if not is_inside_tree() or screen != &"stage":
			return
		confirm.text = "Luta indisponível nesta versão"


func _equip() -> void:
	var gear := Equip.new()
	gear.mode = _opts.get("mode", "view" if _opts.get("view", false) else "normal")
	gear.hero_id = _opts.get("hero", "shinkai")
	gear.team = _opts.get("team", gear.team)
	gear.tab = _opts.get("tab", 0)
	gear.closed.connect(_go_back)
	panel = gear
	_page.add_child(gear)
	UI.rect(gear, 0.03, 0.03, 0.97, 0.92)


func _controls() -> void:
	_stage_backdrop(false)
	var controls := ControlsPanel.new()
	panel = controls
	controls.bindings_changed.connect(_refresh_tips)
	_page.add_child(controls)
	UI.rect(controls, 0.045, 0.05, 0.56, 0.82)
	var back := UI.button(_page, "Voltar", _go_back)
	UI.rect(back, 0.045, 0.855, 0.16, 0.915)


func _options() -> void:
	_stage_backdrop(false)
	var options := Options.load_options()
	var column := UI.box(_page, false, 15)
	UI.rect(column, 0.05, 0.08, 0.48, 0.88)
	UI.label(column, "Opções", 53)
	_slider(column, "Tremor da câmera", "shake", options.shake, 0.25)
	for data in [["Clarões de impacto", "flash"], ["Câmera de impacto", "cuts"]]:
		var toggle := CheckButton.new()
		toggle.text = data[0]
		toggle.button_pressed = bool(options[data[1]])
		toggle.add_theme_font_size_override(&"font_size", 27)
		toggle.toggled.connect(_toggle.bind(data[1]))
		column.add_child(toggle)
	var row := UI.box(column, true)
	var quality_title := UI.label(row, "Resolução", 27)
	quality_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var quality := OptionButton.new()
	var values := ["Auto", "Low", "High"]
	for caption in ["Automática", "Baixa", "Alta"]:
		quality.add_item(caption)
	quality.add_theme_font_size_override(&"font_size", 25)
	quality.select(maxi(0, values.find(options.quality)))
	quality.item_selected.connect(func(index: int) -> void: Options.set_option("quality", values[index]))
	row.add_child(quality)
	_slider(column, "Volume dos efeitos", "sfx", options.sfx, 0.05)
	_slider(column, "Volume da música", "mus", options.mus, 0.05)
	UI.button(column, "Voltar", _go_back).grab_focus()


func _toggle(value: bool, key: String) -> void:
	Options.set_option(key, int(value))
	if key == "flash":
		_palco.set_flash(float(value))


func _slider(parent: Control, words: String, key: String, value: float, step: float) -> void:
	var row := UI.box(parent, true)
	var caption := UI.label(row, words, 27)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var slider := HSlider.new()
	slider.max_value = 1
	slider.step = step
	slider.value = value
	slider.custom_minimum_size = Vector2(210, 44)
	row.add_child(slider)
	var percent := UI.label(row, "%d%%" % roundi(value * 100.0))
	percent.custom_minimum_size.x = 62
	slider.value_changed.connect(func(amount: float) -> void:
		percent.text = "%d%%" % roundi(amount * 100.0)
		Options.set_option(key, amount)
		options_changed.emit())


func _camp() -> void:
	var camp := Camp.new()
	camp.page = _opts.get("page", "rest")
	camp.standalone = _opts.get("standalone", false)
	camp.hero_id = _opts.get("hero", "shinkai")
	camp.closed.connect(_go_back)
	var travel: Callable = _opts.get("travel", Callable())
	if travel.is_valid():
		camp.travel_requested.connect(travel)
	panel = camp
	_page.add_child(camp)
	UI.rect(camp, 0, 0, 1, 0.95)


func _loading() -> void:
	var loading := Loading.new()
	loading.party = _opts.get("party", loading.party)
	loading.device = device
	panel = loading
	_full(loading)
	var done: Callable = _opts.get("done", Callable())
	if done.is_valid():
		_after_loading(loading, done)


func _after_loading(loading: Control, done: Callable) -> void:
	await get_tree().create_timer(0.6).timeout
	if is_instance_valid(loading) and loading == panel and is_inside_tree():
		done.call()


func _story() -> void:
	var column := UI.box(_page)
	UI.rect(column, 0.08, 0.09, 0.92, 0.88)
	UI.label(column, "História", 53)
	var done := Campaign.cleared()
	var data := Session.read_data("data/chapters.json") if FileAccess.file_exists(Session.ASSETS + "data/chapters.json") else {}
	var rows := UI.scroll(column)
	for chapter in data.get("chapters", []):
		var id := str(chapter.get("id", ""))
		var caption: String = chapter.get("name", chapter.get("nome", id))
		UI.button(rows, ("✓   " if id in done else "›   ") + caption, _chapter.bind(id))
	UI.button(column, "Explorar a Natureza", open_screen.bind(&"camp", {"back": &"story"}))
	UI.button(column, "Voltar", _go_back).grab_focus()


func _chapter(id: String) -> void:
	open_screen(&"chars", {"mode": &"campaign", "chapter": id, "back": &"story"})


func _ending() -> void:
	var column := UI.box(_page)
	UI.rect(column, 0.25, 0.22, 0.75, 0.74)
	UI.label(column, "O fim", 75)
	UI.portrait(column, UI.LOGO).custom_minimum_size.y = 230
	UI.button(column, "Voltar ao menu", _go_back).grab_focus()


func _go_back() -> void:
	if is_instance_valid(panel) and panel.has_method("back") and panel.back():
		return
	var close: Callable = _opts.get("close", Callable())
	if close.is_valid():
		close.call()
		return
	if screen == &"menu":
		Session.show_title()
	elif screen != &"title":
		var destination: StringName = _opts.get("back", &"chars" if screen == &"stage" else &"menu")
		var next := _opts.duplicate()
		next.erase("back")
		if destination == &"chars" and next.has("char_back"):
			next.back = next.char_back
			next.erase("char_back")
		open_screen(destination, next if destination in [&"chars", &"stage"] else {})


func _input(event: InputEvent) -> void:
	var from := UI.device(event, device)
	if from != device:
		device = from
		_refresh_tips()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		_go_back()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed:
		var direction: Variant = {KEY_W: SIDE_TOP, KEY_A: SIDE_LEFT, KEY_S: SIDE_BOTTOM, KEY_D: SIDE_RIGHT}.get(event.physical_keycode)
		var focus := get_viewport().gui_get_focus_owner()
		if direction != null and focus != null:
			var next := focus.find_valid_focus_neighbor(direction)
			if next != null:
				next.grab_focus()
				get_viewport().set_input_as_handled()


func _refresh_tips() -> void:
	if tips == null:
		return
	var hints: Dictionary = Binds.LABELS[device]
	tips.text = "%s Confirmar    ·    %s Voltar    ·    %s Mover    ·    %s Golpe leve" % [
		hints.get("confirm", ""), hints.get("back", ""), hints.get("move", ""), hints.get("light", "")]
