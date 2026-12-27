class_name FlaskWidget
extends Control

const Binds := preload("res://scripts/progress/binds.gd")
const PROFILE := [Vector2(0.46, 0.0), Vector2(0.60, 0.06), Vector2(0.80, 0.28),
	Vector2(0.86, 0.56), Vector2(0.82, 0.84), Vector2(0.66, 1.10), Vector2(0.40, 1.30),
	Vector2(0.27, 1.42), Vector2(0.25, 1.80), Vector2(0.33, 1.86), Vector2(0.33, 1.94), Vector2(0.24, 1.96)]
const PIVOT := Vector2(38, 89)
const SCALE := 36.0

var current := 1
var maximum := 1
var drinking := false
var device := "kb"
var charges: Label
var glyph: Label


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(152, 103)
	var details := VBoxContainer.new()
	details.position = Vector2(81, 28)
	details.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(details)
	charges = Label.new()
	charges.add_theme_font_size_override(&"font_size", 25)
	details.add_child(charges)
	glyph = Label.new()
	details.add_child(glyph)
	set_device(device)
	_refresh()


func set_device(value: String) -> void:
	device = value
	if glyph != null:
		var labels: Dictionary = Binds.LABELS.get(device, Binds.LABELS.kb)
		glyph.text = labels.get("flask", "")


func set_flask(current: int, maximum: int, drinking: bool = false) -> void:
	self.maximum = maxi(1, maximum)
	self.current = clampi(current, 0, self.maximum)
	self.drinking = drinking
	_refresh()


func _refresh() -> void:
	if charges != null:
		charges.text = "%d / %d" % [current, maximum]
		charges.modulate = Color("#ffd9ae") if drinking else Color.WHITE
	queue_redraw()


func _draw() -> void:
	draw_set_transform(PIVOT + (Vector2(7, -4) if drinking else Vector2.ZERO), -0.30 if drinking else 0.0)
	var glass := _shape(PROFILE, 1.0)
	draw_colored_polygon(glass, Color("#394047"))
	if current > 0:
		var top := 0.07 + 1.29 * current / float(maximum)
		var liquid := []
		for i in range(PROFILE.size()):
			var point: Vector2 = PROFILE[i]
			if point.y >= top:
				var previous: Vector2 = PROFILE[i - 1]
				liquid.append(previous.lerp(point, (top - previous.y) / (point.y - previous.y)))
				break
			liquid.append(point)
		draw_colored_polygon(_shape(liquid, 0.91), Color("#ae172b"))
		var surface: Vector2 = liquid.back()
		draw_line(_point(-surface.x * 0.82, top), _point(surface.x * 0.82, top), Color("#ed6b62"), 3.0, true)
	glass.append(glass[0])
	draw_polyline(glass, Color("#aeb4ba"), 2.4, true)
	draw_polyline(PackedVector2Array([_point(-0.60, 0.38), _point(-0.68, 0.67), _point(-0.56, 0.93)]), Color("#e0d7d2"), 3.0, true)
	var bronze := Color("#b98a45")
	draw_line(_point(-0.52, 0.015), _point(0.52, 0.015), bronze, 5.0, true)
	draw_line(_point(-0.30, 1.43), _point(0.30, 1.43), bronze, 4.0, true)
	draw_rect(Rect2(_point(-0.21, 2.17), Vector2(0.42, 0.28) * SCALE), Color("#8a5f3a"))
	draw_line(_point(-0.34, 1.88), _point(0.34, 1.88), bronze, 5.0, true)


static func _point(x: float, height: float) -> Vector2:
	return Vector2(x, -height) * SCALE


static func _shape(profile: Array, width: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for point in profile:
		points.append(_point(-point.x * width, point.y))
	for i in range(profile.size() - 1, -1, -1):
		points.append(_point(profile[i].x * width, profile[i].y))
	return points
