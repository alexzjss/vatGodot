class_name Menu
extends Node3D
# title, duel (any opponent, any stage) and campaign (the chapters, one opponent after another)

var bosses := {}
var chapters: Array = []
var arenas := {}
var heroes := ["shinkai", "mikhail", "thomas"]
var hero := 0
var stage_pick := ""
var cam: Camera3D
var box: VBoxContainer
var head: Label
var info: Label
var spin := 0.0

var backdrop: Backdrop
var model: Fighter
var glow: OmniLight3D
var shown_hero := -1

func _ready() -> void:
	bosses = _json("bosses")
	chapters = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/chapters.json"))
	arenas = _json("arenas")
	Prompts.watch()
	add_child(Arena.new())
	cam = Camera3D.new()
	cam.fov = 55
	add_child(cam)
	glow = OmniLight3D.new()
	glow.position = Vector3(-1.4, 2.0, -0.8)
	glow.light_energy = 4.0
	glow.omni_range = 6.0
	add_child(glow)
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiKit.theme()
	layer.add_child(root)
	backdrop = Backdrop.new()
	root.add_child(backdrop)
	var side := VBoxContainer.new()
	side.position = Vector2(70, 26)
	side.size = Vector2(680, 990)
	side.add_theme_constant_override("separation", 14)
	root.add_child(side)
	head = _label(side, 80, UiKit.PAPER)
	head.add_theme_font_override("font", UiKit.title())
	head.add_theme_constant_override("line_spacing", -18)
	head.custom_minimum_size = Vector2(0, 205)
	head.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(680, 660)
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(scroll)
	# room for the lean of the buttons, which would otherwise be cut off
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 20)
	pad.add_theme_constant_override("margin_right", 20)
	pad.add_theme_constant_override("margin_top", 4)
	scroll.add_child(pad)
	box = VBoxContainer.new()
	box.custom_minimum_size = Vector2(620, 0)
	box.add_theme_constant_override("separation", 10)
	pad.add_child(box)
	info = _label(side, 25, Color(0.85, 0.8, 0.95))
	info.autowrap_mode = TextServer.AUTOWRAP_WORD
	info.custom_minimum_size = Vector2(620, 90)
	Snd.music("menu")
	main_menu()
	_show_hero()
	if not TitleScreen.seen:
		var title := TitleScreen.new()
		root.modulate.a = 0.0   # the name is alone on the screen
		title.closed.connect(func():
			create_tween().tween_property(root, "modulate:a", 1.0, 0.25)
			_focus_first())
		add_child(title)

func _focus_first() -> void:
	for c in box.get_children():
		if c is Button and not c.disabled:
			c.grab_focus()
			return

## the chosen hunter stands on the right of the screen
func _show_hero() -> void:
	shown_hero = hero
	if model:
		model.queue_free()
	var color: Color = Game.ROSTER[hero][1]
	model = Fighter.make(heroes[hero], color)
	add_child(model)
	glow.light_color = color

## B or Esc is the page's own "Voltar"
func _unhandled_input(e: InputEvent) -> void:
	if not e.is_action_pressed("ui_cancel") or Transition.busy():
		return
	for c in box.get_children():
		if c is Button and c.text == "Voltar" and not c.is_queued_for_deletion():
			get_viewport().set_input_as_handled()
			c.pressed.emit()
			return

func _json(n: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/%s.json" % n))

func _label(to: Node, size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.04, 0.0, 0.07))
	l.add_theme_constant_override("outline_size", 10)
	to.add_child(l)
	return l

func _page(title: String) -> void:
	if head.text != title:
		backdrop.flash()
		_enter.call_deferred()
	head.text = title
	info.text = ""
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()

func _button(text: String, action: Callable, hint := "", enabled := true) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.disabled = not enabled
	b.add_theme_font_size_override("font_size", 32)
	b.pressed.connect(func():
		Snd.play("ui_ok", 0.6, 0.0)
		var at := b.get_index()
		var page := head.text
		action.call()
		_keep_focus(at, page))
	b.focus_entered.connect(func():
		info.text = hint
		Snd.play("ui", 0.4, 0.0))
	b.mouse_entered.connect(b.grab_focus)
	box.add_child(b)
	if enabled and box.get_viewport().gui_get_focus_owner() == null:
		b.grab_focus()
	return b

## a button that only changes its own text leaves the cursor where it was
func _keep_focus(at: int, page: String) -> void:
	if is_queued_for_deletion() or head.text != page or at < 0 or at >= box.get_child_count():
		return
	var b := box.get_child(at)
	if b is Button and not b.disabled:
		b.grab_focus()

## the buttons of a new page arrive one after the other
func _enter() -> void:
	var i := 0
	for c: Control in box.get_children():
		c.modulate.a = 0.0
		var tw := c.create_tween()
		tw.tween_interval(minf(i, 10) * 0.035)
		tw.tween_property(c, "modulate:a", 1.0, 0.14)
		i += 1

func main_menu() -> void:
	_page("VÍNCULOS\nALÉM DO TEMPO")
	_button("Campanha", campaign, "Os capítulos, um oponente depois do outro.")
	_button("Duelo", duel, "Qualquer oponente, em qualquer arena.")
	_button("Mundo aberto", func():
		TitleScreen.seen = true
		get_parent().add_child(World.new())
		queue_free(), "Andar pela terra com os três: acampamentos, bandos, segredos e os grandes.")
	_button("Herói: %s" % heroes[hero].capitalize(), func():
		hero = (hero + 1) % 3
		main_menu(), "Quem você controla. Na luta, Tab troca.")
	_button("Equipe e habilidades", Screens.hub.bind(self), "Equipar, árvore de habilidades e atributos.")
	_button("Tutorial", tutorial, "Alguns minutos para aprender a lutar, jogando.")
	_button("Opções", options)
	_button("Sair", func(): get_tree().quit())

func options() -> void:
	_page("OPÇÕES")
	for o: Array in Settings.ROWS:
		_button("%s: %s" % [o[0], Settings.label(o[1])], func():
			Settings.cycle(o[1])
			options(), o[2])
	_button("Voltar", main_menu)

func campaign() -> void:
	_page("CAMPANHA")
	for c: Dictionary in chapters:
		var queue := _queue(c.foe)
		var names := queue.map(func(id): return Story.boss_name(id, bosses[id].name))
		var seen := Story.seen_count(c.id, queue)
		var mark := "  — concluído" if Story.chapter_done(c.id) else ""
		var hint := "%s\n%s%s" % [c.text, ", ".join(names) if queue else "Ainda não portado.", "\nCenas vistas: %d" % seen if seen else ""]
		_button(c.name + mark, _fight.bind(queue, "", "campaign", c.id), hint, not queue.is_empty())
	_button("Voltar", main_menu)

## the chapter's opponent and whoever follows it, keeping those that already exist here
func _queue(foe: String) -> Array:
	if not bosses.has(foe):
		return []
	var ids: Array = [foe]
	if AFTER.has(foe):
		ids.append_array(AFTER[foe])
	elif foe == "cell":
		# whoever waits under the trapdoor is one of the other two
		ids.append("sick_shinkai" if heroes[hero] == "thomas" else "sick_thomas")
	elif bosses[foe].get("gauntlet", false):
		ids = bosses[foe].then
	else:
		ids.append_array(bosses[foe].then)
	return ids.filter(func(id): return bosses.has(id))

## chapters whose list on the web also names who only appears inside the fight
const AFTER := {"rhadamanthus": ["royal", "headsman", "sirius"], "beast": ["heart"]}

func duel() -> void:
	_page("DUELO")
	_button("Arena: %s" % (Story.arena_name(stage_pick, arenas[stage_pick].title) if stage_pick else "a do oponente"), func():
		var keys: Array = [""] + arenas.keys()
		stage_pick = keys[(keys.find(stage_pick) + 1) % keys.size()]
		duel(), "Aperte para passar pelas arenas.")
	for id: String in bosses:
		var b: Dictionary = bosses[id]
		_button(Story.boss_name(id, b.name), _fight.bind([id], stage_pick, "duel"), Story.boss_title(id, str(b.title)))
	_button("Voltar", main_menu)

func _fight(queue: Array, arena_name: String, mode: String, chapter := "") -> void:
	var first: String = queue[0]
	if bosses[first].get("gauntlet", false):
		first = bosses[first].then[0]
	var info_: Dictionary = bosses[first]
	var place := str(info_.arena) if arena_name == "" or mode == "campaign" else arena_name
	_start({"queue": queue, "index": 0, "arena": arena_name, "hero": hero, "mode": mode, "chapter": chapter, "story": true},
		{"title": Story.boss_name(first, str(info_.name)), "sub": Story.boss_title(first, str(info_.get("title", ""))), "tip": Transition.tip(),
		"load": ["res://assets/fighters/%s.glb" % first, "res://assets/arenas/%s.glb" % place].filter(func(path): return ResourceLoader.exists(path))})

func tutorial() -> void:
	_start(Tutorial.setup(), {"title": "Tutorial", "sub": "O básico da luta, contra um Cronos paciente.", "tip": Transition.tip(0)})

## the fight is built behind the curtain, with a loading card up
func _start(setup: Dictionary, card: Dictionary) -> void:
	Transition.go(func():
		TitleScreen.seen = true
		Game.setup = setup
		get_parent().add_child(Game.new())
		queue_free(), card)

func _process(dt: float) -> void:
	spin += dt
	if hero != shown_hero:
		_show_hero()
	var a := sin(spin * 0.17) * 0.3
	cam.position = Vector3(sin(a) * 4.3, 1.35 + sin(spin * 0.23) * 0.12, cos(a) * 4.3)
	cam.look_at(Vector3(0, 1.15, 0), Vector3.UP)
	cam.h_offset = -1.35
	RenderingServer.global_shader_parameter_set("focus_point", Vector3(0, 1.0, 0))
	backdrop.hints = [[Prompts.key("accept"), "escolher"], [Prompts.key("back"), "voltar"]]
