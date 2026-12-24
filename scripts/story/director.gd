class_name StoryDirector
extends CanvasLayer
# plays the written scenes over a fight: the camera walks the arena, black bars close in and the
# lines come one at a time while everyone stands still; in mid fight they pass as subtitles

const NEXT := [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J, KEY_E]
const SKIP := [KEY_ESCAPE, KEY_BACKSPACE]
const SPEED := 55.0   # letters a second
const LAST_STAND := 0.15   # the fight only turns twice; lines for a fourth phase come this near the end
const HERO := "Herói"   # in the data: whoever is being played
const UNSEEN := ["", "?", "Voz"]   # narration, a voice not yet revealed, the announcer

var game: Game
var foe := ""
var on := false
## a scene holds the fight
var blocking := false
## a scene is about to start: the result screen has to wait
var waiting := false

var view: Control
var name_label: Label
var text_label: Label
var hint_label: Label
var script_lines: Array = []
var keys: Array = []
var at := 0
var line_t := 0.0
var bars := 0.0
var typed := 0.0
var side := 1.0
var shot_pos := Vector3.ZERO
var shot_look := Vector3.ZERO
var subject := Vector3.ZERO
var after := Callable()
var delay := 0.0
var subs: Array = []
var sub_t := 0.0
var stood := false

func _ready() -> void:
	layer = 2
	foe = str(game.boss.get_meta("id"))
	on = Story.enabled(Game.setup)
	view = Control.new()
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.draw.connect(_draw_view)
	add_child(view)
	name_label = _label(34)
	text_label = _label(32)
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	hint_label = _label(18)
	hint_label.text = "Enter / A: avançar      Esc / Start: pular"
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_show_box(false)
	_bind()

func _label(size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(0.97, 0.95, 1.0))
	l.add_theme_color_override("font_outline_color", Color(0.04, 0.0, 0.07))
	l.add_theme_constant_override("outline_size", 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(l)
	return l

func _show_box(v: bool) -> void:
	for l: Label in [name_label, text_label, hint_label]:
		l.visible = v

func _bind() -> void:
	for action: String in ["story_next", "story_skip"]:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.5)
		var events: Array = []
		for k: Key in (NEXT if action == "story_next" else SKIP):
			var e := InputEventKey.new()
			e.physical_keycode = k
			events.append(e)
		for b: JoyButton in ([JOY_BUTTON_A, JOY_BUTTON_X] if action == "story_next" else [JOY_BUTTON_START, JOY_BUTTON_BACK]):
			var e := InputEventJoypadButton.new()
			e.button_index = b
			events.append(e)
		if action == "story_next":
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			events.append(e)
		for e: InputEvent in events:
			e.device = -1
			InputMap.action_add_event(action, e)

# ---- what the fight asks for ----
## the chapter's opening and the words before this fight; false when there is nothing to play
func open_fight() -> bool:
	if not on or Game.setup.get("retry", false):
		return false
	var parts: Array = []
	var chapter: String = Game.setup.get("chapter", "")
	if chapter != "" and Game.setup.index == 0:
		parts.append(["chapter:%s:opening" % chapter, Story.lines(["chapters", chapter, "opening"])])
	parts.append(["fight:%s:before" % foe, Story.lines(["fights", foe, "before"])])
	return _play(parts, game._intro)

## the words after the blow that ends it, and the chapter's ending after its last opponent
func close_fight(result: String) -> void:
	subs.clear()
	if not on:
		return
	var parts: Array = [["fight:%s:%s" % [foe, result], Story.lines(["fights", foe, result])]]
	var chapter: String = Game.setup.get("chapter", "")
	if result == "win" and chapter != "" and Game.setup.index + 1 >= Game.setup.queue.size():
		Story.finish_chapter(chapter)
		parts.append(["chapter:%s:ending" % chapter, Story.lines(["chapters", chapter, "ending"])])
	if parts.all(func(p): return p[1].is_empty()):
		return
	waiting = true
	delay = 1.8
	after = func(): _play(parts, func(): game.over_t = 0.7)

## phase is counted from 1, as in the data
func phase(n: int) -> void:
	if not on:
		return
	var said := Story.lines(["fights", foe, "phases", str(n)])
	if said.is_empty():
		return
	for l: Dictionary in said:
		if str(l.get("who", "")).strip_edges() == HERO:
			l["who"] = str(game.heroes[game.active].id).capitalize()
	if subs.is_empty():
		sub_t = 0.0
	subs.append_array(said)
	Story.mark_seen("fight:%s:phase%d" % [foe, n])

# ---- the scene itself ----
func _play(parts: Array, then: Callable) -> bool:
	script_lines = []
	keys = []
	for p: Array in parts:
		for l: Dictionary in p[1]:
			script_lines.append(l)
			keys.append(p[0])
	if script_lines.is_empty():
		return false
	after = then
	blocking = true
	waiting = false
	subs.clear()
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	game.hold = 0
	game.slow = 0.0
	game.call_t = 0.0
	game.shake = 0.0
	game.dark = 0.0
	game.hud.visible = false
	game.cam.h_offset = 0.0
	game.cam.v_offset = 0.0
	for h: Hero in game.heroes:
		h.visible = true
		h.fig.anim.speed_scale = 1.0
		if h.alive():
			h.loop("idle")
			h.face(h.flat(game.boss.position), 1.0, 60.0)   # before the first step nobody has turned yet
	if game.boss.st != "die":
		game.boss.face(game.boss.flat(game.heroes[game.active].position), 1.0, 60.0)
		game.boss.fig.anim.speed_scale = 1.0
		game.boss.loop("idle")
	at = 0
	_line(true)
	return true

func _who(l: Dictionary) -> Array:
	var who := str(l.get("who", "")).strip_edges()
	if who == HERO:
		who = str(game.heroes[game.active].id).capitalize()
	for r: Array in Game.ROSTER:
		if who.to_lower() == r[0]:
			return [who, r[1], r[0]]
	return [who, Game.PINK if _focus(l, who) == "boss" else Game.GOLD, ""]

func _focus(l: Dictionary, who: String) -> String:
	var f := str(l.get("focus", ""))
	if f in ["boss", "heroes", "wide"]:
		return f
	if who in UNSEEN:   # nobody to point the camera at
		return "wide"
	for r: Array in Game.ROSTER:
		if who.to_lower() == r[0]:
			return "heroes"
	return "boss"

func _line(first := false) -> void:
	var l: Dictionary = script_lines[at]
	var w := _who(l)
	l["who"] = w[0]   # stays with whoever started saying it, even if the played hero falls
	name_label.text = w[0]
	name_label.add_theme_color_override("font_color", w[1].lerp(Color.WHITE, 0.25))
	text_label.text = str(l.text)
	text_label.visible_characters = 0
	text_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if w[0] == "" else HORIZONTAL_ALIGNMENT_LEFT
	text_label.add_theme_color_override("font_color", Color(0.82, 0.85, 1.0) if w[0] == "" else Color(0.97, 0.95, 1.0))
	typed = 0.0
	line_t = 0.0
	side = -side
	_show_box(true)
	if _focus(l, w[0]) == "boss":
		game.lines = 0.45
	Snd.play("ui", 0.3, 0.0)
	_shot(10.0 if first else 0.0)

## where the camera wants to be for the present line
func _shot(dt: float) -> void:
	var l: Dictionary = script_lines[at]
	var w := _who(l)
	var kind := _focus(l, w[0])
	var b := game.boss
	var punch := 1.0 + 0.22 * exp(-line_t * 7.0) - minf(line_t * 0.012, 0.1)
	var pos: Vector3
	var look: Vector3
	var fov := 42.0
	if kind == "boss":
		var tall := 2.4 + b.tall
		var f := b.forward()
		var far := (tall * 1.3 + 1.4 + b.radius) * punch
		subject = b.position + Vector3(0, tall * 0.55, 0)
		pos = b.position + (f + f.cross(Vector3.UP) * side * 0.45).normalized() * far + Vector3(0, tall * 0.42, 0)
		look = b.position + Vector3(0, tall * 0.48, 0)
	elif kind == "heroes":
		var one: Hero = null
		for h: Hero in game.heroes:
			if h.id == w[2]:
				one = h
		if one:
			var f := one.forward()
			subject = one.position + Vector3(0, 1.3, 0)
			pos = one.position + (f + f.cross(Vector3.UP) * side * 0.5).normalized() * 3.0 * punch + Vector3(0, 1.55, 0)
			look = one.position + Vector3(0, 1.15, 0)
		else:
			var c := Vector3.ZERO
			for h: Hero in game.heroes:
				c += h.position / game.heroes.size()
			var f := game.heroes[0].forward()
			subject = c + Vector3(0, 1.2, 0)
			pos = c + (f + f.cross(Vector3.UP) * side * 0.3).normalized() * 5.6 * punch + Vector3(0, 1.7, 0)
			look = c + Vector3(0, 0.95, 0)
	else:
		var a := 1.25 * side + line_t * 0.05 * side
		var far := minf(game.arena.radius - 1.0, 10.0) + b.tall * 1.8
		subject = Vector3(0, 1.2, 0)
		pos = Vector3(sin(a), 0, cos(a)) * far + Vector3(0, 3.4 + b.tall * 0.7, 0)
		look = Vector3(0, 0.9 + b.tall * 0.45, 0.4)
		fov = 52.0
	var k := 1.0 if dt >= 10.0 else 1.0 - exp(-9.0 * dt)
	shot_pos = shot_pos.lerp(pos, k)
	shot_look = shot_look.lerp(look, k)
	game.cam.position = shot_pos
	game.cam.fov = lerpf(game.cam.fov, fov, k)
	if shot_pos.distance_to(shot_look) > 0.1:
		game.cam.look_at(shot_look, Vector3.UP)
	RenderingServer.global_shader_parameter_set("focus_point", subject)

func _advance() -> void:
	if not blocking:
		return
	if text_label.visible_characters >= 0 and typed < text_label.text.length():
		typed = text_label.text.length()
		text_label.visible_characters = -1
		return
	Story.mark_seen(keys[at])
	at += 1
	if at >= script_lines.size():
		_finish()
	else:
		_line()

func _finish() -> void:
	for k: String in keys:
		Story.mark_seen(k)
	blocking = false
	_show_box(false)
	game.cam.fov = 55.0
	game.hud.visible = true
	if after.is_valid():
		after.call()

func _input(e: InputEvent) -> void:
	if not blocking or e.is_echo():
		return
	if e is InputEventMouseMotion:
		return
	get_viewport().set_input_as_handled()
	if bars < 0.9:   # a button still being mashed from the fight must not eat the first line
		return
	if e.is_action_pressed("story_skip"):
		_finish()
	elif e.is_action_pressed("story_next"):
		_advance()

func _process(dt: float) -> void:
	var real := dt / maxf(Engine.time_scale, 0.01) if Engine.time_scale > 0.0 else 0.0
	if waiting:
		delay -= real
		if delay <= 0.0:
			waiting = false
			after.call()
	bars = move_toward(bars, 1.0 if blocking else 0.0, dt / maxf(Engine.time_scale, 0.01) * 3.2)
	var b := game.boss
	if not stood and on and game.over == "" and b.hp < b.max_hp * LAST_STAND:
		stood = true
		phase(4)
	if blocking:
		line_t += dt
		typed += dt * SPEED
		if text_label.visible_characters >= 0:
			text_label.visible_characters = int(typed) if typed < text_label.text.length() else -1
		_shot(dt)
		_layout()
	elif not subs.is_empty() and not game.paused:
		sub_t += real
		if sub_t > _sub_time(subs[0]):
			subs.pop_front()
			sub_t = 0.0
	view.queue_redraw()

func _sub_time(l: Dictionary) -> float:
	return 1.6 + str(l.text).length() * 0.05

func _box() -> Rect2:
	var s := view.size
	var w := minf(s.x - 160.0, 1400.0)
	return Rect2((s.x - w) * 0.5, s.y * 0.89 - 220.0 + (1.0 - bars) * 60.0, w, 200.0)

func _layout() -> void:
	var r := _box()
	name_label.position = r.position + Vector2(58, -30)
	text_label.position = r.position + Vector2(60, 36)
	text_label.size = Vector2(r.size.x - 120, r.size.y - 50)
	hint_label.position = Vector2(r.position.x, view.size.y * 0.945)
	hint_label.size = Vector2(r.size.x, 24)

func _draw_view() -> void:
	var s := view.size
	var k := ease(bars, -1.8)
	if k > 0.001:
		var h := s.y * 0.11 * k
		view.draw_rect(Rect2(0, 0, s.x, h), Color.BLACK)
		view.draw_rect(Rect2(0, s.y - h, s.x, h), Color.BLACK)
		view.draw_rect(Rect2(0, h, s.x, 3), Color(Game.PINK, 0.7 * k))
		view.draw_rect(Rect2(0, s.y - h - 3, s.x, 3), Color(Game.PINK, 0.7 * k))
	if blocking:
		var r := _box()
		var lean := 34.0
		var shape := PackedVector2Array([r.position + Vector2(lean, 0), Vector2(r.end.x + lean * 0.5, r.position.y), r.end - Vector2(lean * 0.5, 0), Vector2(r.position.x, r.end.y)])
		view.draw_colored_polygon(shape, Color(0.03, 0.01, 0.07, 0.86 * bars))
		shape.append(shape[0])
		view.draw_polyline(shape, Color(1.0, 0.93, 0.85, 0.7 * bars), 2.5, true)
		if name_label.text != "":
			var col := name_label.get_theme_color("font_color")
			var w := name_label.get_minimum_size().x + 70.0
			var p := r.position + Vector2(26, -34)
			var tag := PackedVector2Array([p + Vector2(22, 0), p + Vector2(w + 22, 0), p + Vector2(w, 52), p + Vector2(0, 52)])
			view.draw_colored_polygon(tag, Color(0.09, 0.02, 0.13, bars))
			view.draw_line(tag[3], tag[2], col, 4.0, true)
		if typed >= text_label.text.length():
			var q := r.end - Vector2(56, 34 - sin(line_t * 6.0) * 4.0)
			view.draw_colored_polygon(PackedVector2Array([q + Vector2(-11, -6), q + Vector2(11, -6), q + Vector2(0, 9)]), Game.GOLD)
	elif not subs.is_empty() and not game.paused:
		_draw_subtitle(subs[0])

func _draw_subtitle(l: Dictionary) -> void:
	var s := view.size
	var font := ThemeDB.fallback_font
	var w := minf(s.x - 900.0, 980.0)
	var x := (s.x - w) * 0.5
	var y := s.y * 0.80
	var alpha := clampf(minf(sub_t * 6.0, (_sub_time(l) - sub_t) * 4.0), 0.0, 1.0)
	var who := str(l.get("who", ""))
	var dark_ := Color(0.04, 0.0, 0.07, 0.95 * alpha)
	if who != "":
		var col: Color = _who(l)[1].lerp(Color.WHITE, 0.25)
		col.a = alpha
		view.draw_string_outline(font, Vector2(x, y - 36), who, HORIZONTAL_ALIGNMENT_CENTER, w, 24, 8, dark_)
		view.draw_string(font, Vector2(x, y - 36), who, HORIZONTAL_ALIGNMENT_CENTER, w, 24, col)
	view.draw_multiline_string_outline(font, Vector2(x, y), str(l.text), HORIZONTAL_ALIGNMENT_CENTER, w, 30, -1, 9, dark_)
	view.draw_multiline_string(font, Vector2(x, y), str(l.text), HORIZONTAL_ALIGNMENT_CENTER, w, 30, -1, Color(1, 0.98, 0.95, alpha))
