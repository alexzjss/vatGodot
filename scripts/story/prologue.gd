extends CanvasLayer

signal closed

const Style := preload("res://scripts/story/style.gd")
const TRIO := [&"mikhail", &"shinkai", &"thomas"]
const BELLS := [.4, 3.0, 5.6]
const CONFIRM_AFTER := 3.5
const END := 9.2

var elapsed := 0.0
var _rang := 0
var _lines: Label
var _sky: Control
var _bell: AudioStreamPlayer
var _ended := false


class StarPanels extends Control:
	var time := 0.0
	const FRAGMENTS := [Vector2(-.55, .42), Vector2(-.18, .60), Vector2(.22, .55), Vector2(.58, .34)]

	func _draw() -> void:
		for i in 3:
			var width := size.x / 3
			var origin := Vector2(width * i, 0)
			var area := Vector2(width, size.y)
			for row in 48:
				draw_rect(Rect2(origin + Vector2(0, row * area.y / 48), Vector2(width, area.y / 48 + 1)),
					Color("#05060f").lerp(Color("#232a55"), row / 47.0))
			var rng := RandomNumberGenerator.new()
			rng.seed = 9 + i * 7
			for k in 110:
				var alpha := .25 + .6 * rng.randf() * (.7 + .3 * sin(time * 3 + k))
				draw_circle(origin + rng.randf() * area.x * Vector2.RIGHT + rng.randf() * area.y * .8 * Vector2.DOWN,
					2 if rng.randf() < .1 else 1, Color(.91, .93, 1, alpha))
			var from := Vector2(-.15 + i * .50, -.05)
			var at := Vector2(.5 + (i - 1) * .06, .34)
			if time > .8 and time < 3:
				var u := smoothstep(.8, 3, time)
				_trail(origin + from.lerp(at, maxf(0, u - .45)) * area, origin + from.lerp(at, u) * area, 34)
			elif time >= 3:
				var u := clampf((time - 3) / 2.4, 0, 1)
				var weight := 1 - pow(1 - u, 3)
				for fragment: Vector2 in FRAGMENTS:
					var to := at + fragment * weight
					_trail(origin + at.lerp(to, .55 * u) * area, origin + to * area, 17)
				if time < 3.6:
					draw_circle(origin + at * area, 110 * (time - 3) + 36, Color(1, .81, .44, .45 * (3.6 - time)), true, -1, true)
			draw_rect(Rect2(origin, Vector2(3, area.y)), Color("#04040a"))
		draw_rect(Rect2(0, size.y * .9, size.x, size.y * .1), Color("#04040a"))

	func _trail(a: Vector2, b: Vector2, radius: float) -> void:
		for j in 13:
			draw_line(a.lerp(b, j / 13.0), a.lerp(b, (j + 1) / 13.0), Color(1, .85, .54, j / 13.0), 2 + j * .45, true)
		for j in range(9, 0, -1):
			draw_circle(b, radius * j / 9.0, Color(1, .79, .35, .03 + (9 - j) * .011), true, -1, true)
		draw_circle(b, radius * .12, Color("#fff8df"), true, -1, true)


func _ready() -> void:
	layer = 51
	process_mode = Node.PROCESS_MODE_ALWAYS
	_sky = StarPanels.new()
	add_child(_sky)
	_sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in TRIO.size():
		var id: StringName = TRIO[i]
		var picture := TextureRect.new()
		picture.texture = Style.texture("fighters/%s/face.webp" % id)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.modulate = Color(.48, .45, .56)
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(picture)
		Style.place(picture, i / 3.0 + .03, .52, (i + 1) / 3.0 - .03, .88)
		var name := Style.label(String(id).capitalize(), &"title", 42)
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(name)
		Style.place(name, i / 3.0, .83, (i + 1) / 3.0, .9)
	_lines = Style.label("", &"narration", 35)
	_lines.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_lines)
	Style.place(_lines, .06, .92, .94, .99)
	_bell = AudioStreamPlayer.new()
	var resource := Style.ASSETS + "sounds/bell_0.mp3"
	if ResourceLoader.exists(resource, "AudioStreamMP3"):
		_bell.stream = load(resource)
	add_child(_bell)


func _process(delta: float) -> void:
	elapsed += delta
	_sky.time = elapsed
	_sky.queue_redraw()
	while _rang < BELLS.size() and elapsed > BELLS[_rang]:
		_rang += 1
		if _bell.stream:
			_bell.play()
	if elapsed > 5.4:
		_lines.text = "O Sino de Sete Além badala só para jovens de certa idade."
	elif elapsed > 3.2:
		_lines.text = "Uma estrela cadente se parte em quatro."
	if elapsed > END:
		skip()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause_game"):
		get_viewport().set_input_as_handled()
		skip()
	elif event.is_action_pressed(&"ui_accept") or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.is_pressed()) or (event is InputEventScreenTouch and event.is_pressed()):
		get_viewport().set_input_as_handled()
		if elapsed > CONFIRM_AFTER:
			skip()


func skip() -> void:
	if not _ended:
		_ended = true
		closed.emit()
		queue_free()
