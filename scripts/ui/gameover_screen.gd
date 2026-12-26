class_name GameOverScreen
extends Control

const UI := preload("res://scripts/ui/menu_ui.gd")

signal retry_requested
signal equipment_requested
signal menu_requested

var hero_id := "shinkai"
var defeat_title := "DERROTA"
var retry_button: Button
var equip_button: Button
var back_button: Button


func _ready() -> void:
	var art := UI.portrait(self, "src/ui/art/ko_%s.webp" % hero_id)
	if art.texture == null:
		art.texture = UI.asset("src/ui/art/ko_shinkai.webp")
	UI.rect(art, -0.06, 0.05, 0.69, 1.03)
	var title := UI.label(self, defeat_title, 105, Color("#cb3d42"))
	title.rotation = deg_to_rad(-8.0)
	UI.rect(title, 0.55, 0.24, 0.94, 0.39)
	var choices := UI.box(self, false, 15)
	UI.rect(choices, 0.61, 0.45, 0.89, 0.83)
	retry_button = _choice(choices, "Tentar de novo", func() -> void: retry_requested.emit())
	equip_button = _choice(choices, "Equipamento", func() -> void: equipment_requested.emit())
	back_button = _choice(choices, "Voltar ao menu", func() -> void: menu_requested.emit())
	retry_button.grab_focus()


func _choice(parent: Control, text: String, action: Callable) -> Button:
	var button := UI.button(parent, text, action)
	button.custom_minimum_size.y = 58
	var highlight := StyleBoxFlat.new()
	highlight.bg_color = UI.PAPER
	highlight.skew = Vector2(-0.25, 0.0)
	button.add_theme_stylebox_override(&"focus", highlight)
	button.add_theme_stylebox_override(&"hover", highlight)
	for state in [&"font_focus_color", &"font_hover_color", &"font_hover_pressed_color"]:
		button.add_theme_color_override(state, UI.INK)
	button.add_theme_stylebox_override(&"normal", StyleBoxEmpty.new())
	var stain := Control.new()
	stain.show_behind_parent = true
	stain.mouse_filter = MOUSE_FILTER_IGNORE
	button.add_child(stain)
	stain.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	stain.draw.connect(_draw_stain.bind(stain))
	stain.resized.connect(stain.queue_redraw)
	return button


func _draw_stain(stain: Control) -> void:
	var points := PackedVector2Array()
	for uv in [Vector2(0.02, 0.36), Vector2(0.12, 0.14), Vector2(0.73, 0.10),
			Vector2(0.93, 0.22), Vector2(1, 0.43), Vector2(0.92, 0.57), Vector2(0.98, 0.71),
			Vector2(0.78, 0.93), Vector2(0.17, 0.91), Vector2(0.05, 0.73), Vector2(0.11, 0.62)]:
		points.append(stain.size * uv)
	stain.draw_colored_polygon(points, Color("#20171e"))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#0d0b0e"))
	for i in range(11):
		var y := size.y * float(i) / 10.0
		var color := Color("#412229") if i % 4 == 0 else Color("#21191f")
		draw_colored_polygon(PackedVector2Array([Vector2(0, y), Vector2(size.x, y - size.y * 0.22),
			Vector2(size.x, y - size.y * 0.15), Vector2(size.x * 0.23, y + size.y * 0.037)]), color)
