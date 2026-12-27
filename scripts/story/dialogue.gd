extends CanvasLayer

signal closed

const Stage := preload("res://scripts/story/stage.gd")
const Style := preload("res://scripts/story/style.gd")
const Voice := preload("res://scripts/story/voice.gd")
const Ink := preload("res://scripts/story/ink.gd")
const HOLD := .9

var catalog
var chapter: Dictionary
var lines: Array[Dictionary]
var arena_factory: Callable
var actor_factory: Callable
var stage: Stage
var index := -1
var ended := false
var _holding: InputEvent
var _elapsed := 0.0
var _ignore_release := false
var _dip: ColorRect
var _back: TextureRect
var _speaker: Label
var _words: Label
var _ink: Ink
var _meter: ProgressBar
var _cut: Tween
var _fade: Tween


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	var page := Control.new()
	add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var view := SubViewportContainer.new()
	view.stretch = true
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.add_child(viewport)
	stage = Stage.new()
	stage.catalog = catalog
	stage.arena_factory = arena_factory
	stage.actor_factory = actor_factory
	viewport.add_child(stage)

	_back = TextureRect.new()
	_back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_back.modulate = Color(.32, .29, .32)
	_back.texture = Style.texture(catalog.art(chapter))
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(_back)
	_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dip = ColorRect.new()
	_dip.color = Color("#100b12")
	_dip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(_dip)
	_dip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0, .30, 1])
	gradient.colors = PackedColorArray([Color(.047, .031, .055, 0), Color(.047, .031, .055, .60), Color(.047, .031, .055, .94)])
	var fill := GradientTexture2D.new()
	fill.gradient = gradient
	fill.fill_to = Vector2.DOWN
	var background := TextureRect.new()
	background.texture = fill
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(background)
	Style.place(background, 0, .69, 1, 1)
	_ink = Ink.new()
	_ink.talk = true
	_ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(_ink)
	Style.place(_ink, 0, .69, 1, 1)
	_speaker = Style.label("", &"title", 43)
	_speaker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(_speaker)
	Style.place(_speaker, .22, .719, .86, .77)
	_words = Style.label("", &"words", 36)
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(_words)
	var actions := HBoxContainer.new()
	page.add_child(actions)
	Style.place(actions, .79, .92, .975, .975)
	actions.alignment = BoxContainer.ALIGNMENT_END
	for button: Button in [Style.button("Pular", skip), Style.button("Continuar  ◆", advance)]:
		button.flat = true
		button.focus_mode = Control.FOCUS_NONE
		actions.add_child(button)
	_meter = ProgressBar.new()
	_meter.show_percentage = false
	_meter.max_value = HOLD
	_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(_meter)
	Style.place(_meter, .83, .973, .975, .978)
	_meter.hide()
	page.gui_input.connect(_page_input)
	advance()


func advance() -> void:
	if ended:
		return
	index += 1
	if index >= lines.size():
		skip()
		return
	var line := lines[index]
	var new_arena: bool = stage.arena_id != line.where
	if new_arena:
		_back.visible = not stage.set_arena(line.where) and _back.texture != null
	var new_cast := stage.cast(line.left, line.right)
	var who := StringName(line.get("quem", ""))
	stage.speak(who)
	if new_arena or new_cast:
		if _cut:
			_cut.kill()
		_dip.modulate.a = 1
		_cut = create_tween()
		_cut.tween_property(_dip, "modulate:a", 0.0, .55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var narration := who == &""
	_speaker.visible = not narration
	_speaker.text = catalog.actor(who).get("name", String(who))
	_ink.speaking = not narration
	_ink.tint = Voice.tint_of(who)
	_ink.seed_value = index * 7 + 2
	_ink.queue_redraw()
	_words.text = line.texto
	_words.add_theme_font_override(&"font", Style.font(&"narration" if narration else &"words"))
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if narration else HORIZONTAL_ALIGNMENT_LEFT
	Style.place(_words, .14 if narration else .22, .783, .86, .93)
	if _fade:
		_fade.kill()
	_words.modulate.a = 0
	_fade = create_tween()
	_fade.tween_property(_words, "modulate:a", 1.0, .35)


func skip() -> void:
	if not ended:
		ended = true
		closed.emit()
		queue_free()


func hold_step(dt: float) -> void:
	if _holding != null:
		_elapsed += dt
		_meter.value = _elapsed
		if _elapsed >= HOLD:
			skip()


func _process(dt: float) -> void:
	hold_step(dt)


func _input(event: InputEvent) -> void:
	if ended:
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause_game"):
		get_viewport().set_input_as_handled()
		skip()
	elif event.is_action_pressed(&"ui_accept") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_start_hold(event, true)
	elif _holding != null and event.is_released() and _holding.is_match(event):
		get_viewport().set_input_as_handled()
		_holding = null
		_meter.hide()
		if not _ignore_release:
			advance()


func _page_input(event: InputEvent) -> void:
	if ended:
		return
	if (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT) or event is InputEventScreenTouch:
		if event.is_pressed():
			_start_hold(event, false)
		get_viewport().set_input_as_handled()


func _start_hold(event: InputEvent, immediately: bool) -> void:
	if _holding != null:
		return
	_holding = event
	_elapsed = 0
	_ignore_release = immediately
	_meter.value = 0
	_meter.show()
	if immediately:
		advance()
