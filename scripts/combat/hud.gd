class_name Hud
extends Control
# bars drawn by hand, leaning like brush strokes

var game: Game
var ghost := 1.0

func _ready() -> void:
	Prompts.watch()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _bar(at: Vector2, w: float, h: float, k: float, color: Color, back := Color(0.02, 0.01, 0.05, 0.75)) -> void:
	var lean := h * 0.7
	var shape := func(len_: float) -> PackedVector2Array:
		return PackedVector2Array([at + Vector2(lean, 0), at + Vector2(lean + len_, 0), at + Vector2(len_, h), at + Vector2(0, h)])
	draw_colored_polygon(shape.call(w), back)
	if k * w > 1.0:
		draw_colored_polygon(shape.call(w * clampf(k, 0.0, 1.0)), color)
	var line: PackedVector2Array = shape.call(w)
	line.append(line[0])
	draw_polyline(line, Color(1, 0.93, 0.85, 0.55), 1.5, true)

func _text(text: String, at: Vector2, size_: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	var font := UiKit.body()
	draw_string_outline(font, at, text, align, width, size_, maxi(4, size_ / 6), Color(0.04, 0.0, 0.07, 0.95))
	draw_string(font, at, text, align, width, size_, color)

func _draw() -> void:
	HudArt.draw(self)   # scripts/ui
	HudKit.draw(self)
