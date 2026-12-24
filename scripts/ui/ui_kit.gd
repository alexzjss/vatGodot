class_name UiKit
extends Object
# O estilo da interface num lugar só: fontes, cores, botões inclinados e as pinceladas desenhadas à mão.

const INK := Color(0.035, 0.008, 0.06)
const PAPER := Color(0.96, 0.93, 0.88)
const RED := Color(0.93, 0.08, 0.3)
const GOLD := Color(1.0, 0.8, 0.36)
const VIOLET := Color(0.6, 0.4, 1.0)

static var _title: Font
static var _body: Font
static var _theme: Theme

static func _font(n: String) -> Font:
	var f := load("res://assets/ui/fonts/%s.woff2" % n) as FontFile
	if f == null:
		return ThemeDB.fallback_font
	f.fallbacks = [ThemeDB.fallback_font]   # ▲ ▼ ◆ and the like
	return f

## the gothic face of the web game, for names and headings
static func title() -> Font:
	if _title == null:
		_title = _font("grenze")
	return _title

static func body() -> Font:
	if _body == null:
		_body = _font("barlow")
	return _body

static func _box(fill: Color, edge: Color, left := 0, right := 0, skew := 0.28) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.border_width_left = left
	s.border_width_right = right
	s.border_width_bottom = 2 if left > 0 else 0
	s.skew = Vector2(skew, 0)
	s.content_margin_left = 30
	s.content_margin_right = 24
	s.content_margin_top = 7
	s.content_margin_bottom = 7
	s.anti_aliasing = true
	return s

static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = body()
	t.default_font_size = 26
	t.set_stylebox("normal", "Button", _box(Color(INK, 0.8), Color(VIOLET, 0.55), 4))
	t.set_stylebox("hover", "Button", _box(Color(INK, 0.9), GOLD, 4))
	t.set_stylebox("pressed", "Button", _box(Color(1.0, 0.92, 0.85), GOLD, 14))
	t.set_stylebox("disabled", "Button", _box(Color(INK, 0.45), Color(0.3, 0.26, 0.36, 0.6), 4))
	var focus := _box(Color(RED, 0.94), GOLD, 14, 4)
	focus.shadow_color = Color(RED, 0.45)
	focus.shadow_size = 12
	t.set_stylebox("focus", "Button", focus)
	t.set_color("font_color", "Button", PAPER)
	t.set_color("font_focus_color", "Button", Color.WHITE)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_hover_pressed_color", "Button", INK)
	t.set_color("font_pressed_color", "Button", INK)
	t.set_color("font_disabled_color", "Button", Color(0.55, 0.5, 0.62))
	t.set_color("font_outline_color", "Button", Color(INK, 0.9))
	t.set_constant("outline_size", "Button", 4)
	t.set_color("font_color", "Label", PAPER)
	# the focus style is drawn over the normal one, so it must not be see-through
	_theme = t
	return t

## a gamepad confirms with A and goes back with B: Godot leaves both out of these actions
static func bind() -> void:
	for pair: Array in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var e := InputEventJoypadButton.new()
		e.button_index = pair[1]
		e.device = -1
		if not InputMap.action_has_event(pair[0], e):
			InputMap.action_add_event(pair[0], e)

static func text(on: CanvasItem, t: String, at: Vector2, size: int, color: Color, font: Font = null, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, edge := -1) -> void:
	var f := font if font else body()
	var e := edge if edge >= 0 else maxi(4, size / 6)
	on.draw_string_outline(f, at, t, align, width, size, e, Color(INK, 0.95 * color.a))
	on.draw_string(f, at, t, align, width, size, color)

## a slanted stripe; lean is how far the top runs ahead of the bottom
static func slab(on: CanvasItem, at: Vector2, w: float, h: float, color: Color, lean := 0.4) -> void:
	if w <= 0.5 or h <= 0.5 or color.a <= 0.003:
		return
	var d := h * lean
	on.draw_colored_polygon(PackedVector2Array([at + Vector2(d, 0), at + Vector2(d + w, 0), at + Vector2(w, h), at + Vector2(0, h)]), color)

## a brush stroke: thick in the middle, torn at the ends
static func stroke(on: CanvasItem, from: Vector2, to: Vector2, thick: float, color: Color) -> void:
	if from.distance_to(to) < 2.0 or color.a <= 0.003 or thick < 0.5:
		return
	var n := (to - from).orthogonal().normalized() * thick * 0.5
	on.draw_colored_polygon(PackedVector2Array([from, from.lerp(to, 0.18) + n, from.lerp(to, 0.7) + n * 0.7, to, from.lerp(to, 0.62) - n * 0.8, from.lerp(to, 0.25) - n * 0.55]), color)

## a key cap or pad button with its name; returns its width
static func cap(on: CanvasItem, at: Vector2, t: String, size := 20, color := PAPER) -> float:
	var f := body()
	var w := maxf(size * 1.5, f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + size * 0.9)
	var r := Rect2(at - Vector2(0, size * 1.05), Vector2(w, size * 1.4))
	var s := _box(Color(INK, 0.9), color, 0, 0, 0.0)
	s.set_border_width_all(2)
	s.set_corner_radius_all(int(size * 0.55))
	on.draw_style_box(s, r)
	on.draw_string(f, at + Vector2(0, size * 0.02), t, HORIZONTAL_ALIGNMENT_CENTER, w, size, color)
	return w

## [["Enter", "selecionar"], ...] drawn in a row starting at `at`; returns the width used
static func hints(on: CanvasItem, at: Vector2, list: Array, size := 19) -> float:
	var x := at.x
	var f := body()
	for h: Array in list:
		x += cap(on, Vector2(x, at.y), h[0], size, GOLD) + 8.0
		text(on, h[1], Vector2(x, at.y), size, PAPER)
		x += f.get_string_size(h[1], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 24.0
	return x - at.x

static func hints_width(list: Array, size := 19) -> float:
	var f := body()
	var x := 0.0
	for h: Array in list:
		x += maxf(size * 1.5, f.get_string_size(h[0], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + size * 0.9) + 8.0
		x += f.get_string_size(h[1], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 24.0
	return x
