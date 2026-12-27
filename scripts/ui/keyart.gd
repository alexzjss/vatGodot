class_name KeyArtBackdrop
extends Control

const UI := preload("res://scripts/ui/menu_ui.gd")


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var art := UI.portrait(self, "fighters/menu.webp")
	UI.rect(art, -0.13, 0.02, 0.74, 1.13)
	var fade := TextureRect.new()
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.05, 0.04, 0.055, 0.0))
	gradient.set_color(1, Color("#111016"))
	var wash := GradientTexture2D.new()
	wash.gradient = gradient
	fade.texture = wash
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(fade)
	UI.rect(fade, 0.39, 0.0, 0.94, 1.0)
	var edge := ColorRect.new()
	edge.color = Color("#111016")
	edge.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(edge)
	UI.rect(edge, 0.94, 0.0, 1.0, 1.0)


func _draw() -> void:
	for x in range(110):
		var f := x / 110.0
		draw_rect(Rect2(f * size.x, 0, size.x / 110.0 + 1, size.y), Color("#a87f45").lerp(Color("#241b20"), pow(f, 1.8)))
	var unit := size.y / 12.0
	for row in range(13):
		for col in range(15):
			var origin := Vector2((col + (row % 2) * 0.5) * unit, row * unit)
			for side in [-1, 1]:
				var line := PackedVector2Array()
				for i in range(27):
					var t := i / 26.0
					line.append(origin + Vector2(cos(t * TAU * 1.3) * side, sin(t * TAU * 1.3)) * unit * t * 0.49)
				draw_polyline(line, Color(0.24, 0.14, 0.09, 0.28), 1.8, true)
	var brush := Color("#e8dbac")
	for i in range(16):
		var px := size.x * (0.045 + float((i * 17) % 29) / 86.0)
		var py := size.y * (0.20 + float((i * 19) % 31) / 54.0)
		draw_colored_polygon(PackedVector2Array([Vector2(px, py), Vector2(px + unit * 1.6, py - unit * 0.28),
			Vector2(px + unit, py - unit * 0.08), Vector2(px + unit * 0.22, py + unit * 0.11)]), brush)
