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

func _ready() -> void:
	bosses = _json("bosses")
	chapters = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/chapters.json"))
	arenas = _json("arenas")
	add_child(Arena.new())
	cam = Camera3D.new()
	cam.fov = 55
	add_child(cam)
	var layer := CanvasLayer.new()
	add_child(layer)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.0, 0.05, 0.55)
	shade.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	shade.offset_right = 820
	layer.add_child(shade)
	var side := VBoxContainer.new()
	side.position = Vector2(90, 70)
	side.size = Vector2(660, 940)
	side.add_theme_constant_override("separation", 14)
	layer.add_child(side)
	head = _label(side, 56, Color(1.0, 0.82, 0.5))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(660, 700)
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(scroll)
	box = VBoxContainer.new()
	box.custom_minimum_size = Vector2(640, 0)
	box.add_theme_constant_override("separation", 8)
	scroll.add_child(box)
	info = _label(side, 24, Color(0.85, 0.8, 0.95))
	info.autowrap_mode = TextServer.AUTOWRAP_WORD
	info.custom_minimum_size = Vector2(660, 90)
	Snd.music("menu")
	main_menu()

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
	b.add_theme_font_size_override("font_size", 30)
	b.pressed.connect(func():
		Snd.play("ui_ok", 0.6, 0.0)
		action.call())
	b.focus_entered.connect(func():
		info.text = hint
		Snd.play("ui", 0.4, 0.0))
	b.mouse_entered.connect(b.grab_focus)
	box.add_child(b)
	if enabled and box.get_viewport().gui_get_focus_owner() == null:
		b.grab_focus()
	return b

func main_menu() -> void:
	_page("VÍNCULOS\nALÉM DO TEMPO")
	_button("Campanha", campaign, "Os capítulos, um oponente depois do outro.")
	_button("Duelo", duel, "Qualquer oponente, em qualquer arena.")
	_button("Mundo aberto", func():
		get_parent().add_child(World.new())
		queue_free(), "Andar pela terra com os três: acampamentos, bandos, segredos e os grandes.")
	_button("Herói: %s" % heroes[hero].capitalize(), func():
		hero = (hero + 1) % 3
		main_menu(), "Quem você controla. Na luta, Tab troca.")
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
	Game.setup = {"queue": queue, "index": 0, "arena": arena_name, "hero": hero, "mode": mode, "chapter": chapter, "story": true}
	get_parent().add_child(Game.new())
	queue_free()

func _process(dt: float) -> void:
	spin += dt * 0.08
	cam.position = Vector3(sin(spin) * 9.0, 3.2, cos(spin) * 9.0)
	cam.look_at(Vector3(0, 2.4, 0), Vector3.UP)
	cam.rotate_object_local(Vector3.UP, 0.33)
