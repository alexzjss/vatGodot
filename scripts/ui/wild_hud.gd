extends Control

const Flask := preload("res://scripts/ui/flask_widget.gd")
const Icons := preload("res://scripts/ui/item_icons.gd")
const Gear := preload("res://scripts/progress/gear.gd")
const TEAM := ["shinkai", "thomas", "mikhail"]
const PAPER := Color("#e8ece4")
const INK := Color("#111720")
const GOLD := Color("#dea852")

var hero := ""
var health := 1.0
var souls := 0
var weapon := ""
var tools := []
var selected := 0
var tool_name := ""
var portraits := {}
var flask := Flask.new()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(flask)
	flask.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	flask.position += Vector2(-154, -111)
	flask.glyph.hide()
	for id: String in TEAM:
		var path := "res://assets/generated/fighters/%s/face.webp" % id
		if ResourceLoader.exists(path, "Texture2D"):
			portraits[id] = load(path)


func refresh(id: String, hp: float, state: Dictionary, options: Array, selection: int, title: String) -> void:
	if hero != id:
		hero = id
		weapon = Gear.loadout(id).weapon
	health = hp
	souls = state.souls
	tools = options
	selected = selection % maxi(1, tools.size())
	tool_name = title
	if flask.current != state.flask or flask.maximum != state.flasks:
		flask.set_flask(state.flask, state.flasks)
	queue_redraw()


func _draw() -> void:
	if hero.is_empty():
		return
	var left := Vector2(116, size.y - 77)
	var right := Vector2(size.x - 177, size.y - 76)
	_medal(left, 39.0, weapon, false)
	_text(left + Vector2(49, -37), hero.capitalize(), 25)
	draw_rect(Rect2(left + Vector2(45, -27), Vector2(265, 18)), INK)
	draw_rect(Rect2(left + Vector2(45, -27), Vector2(265, 18)), PAPER, false, 1.0)
	draw_rect(Rect2(left + Vector2(48, -24), Vector2(259 * health, 12)), Color("#5fd35f"))
	var other := 0
	for i: int in TEAM.size():
		var id: String = TEAM[i]
		if id == hero:
			continue
		var center := right + Vector2(-91, -43 if other == 0 else 39)
		draw_set_transform(center, PI * 0.25)
		draw_rect(Rect2(Vector2(-21, -21), Vector2(42, 42)), INK)
		draw_rect(Rect2(Vector2(-21, -21), Vector2(42, 42)), PAPER, false, 2.0)
		draw_set_transform(Vector2.ZERO)
		if portraits.has(id):
			draw_texture_rect(portraits[id], Rect2(center - Vector2.ONE * 20, Vector2.ONE * 40), false)
		_text(center + Vector2(-26, 27), str(i + 1), 15)
		other += 1
	var tool: String = tools[selected] if not tools.is_empty() else weapon
	_medal(right, 41.0, tool, true)
	for i in tools.size():
		var angle := PI * 1.22 + float(i - selected) * 0.36
		draw_circle(right + Vector2(cos(angle), sin(angle)) * 47.0, 3.0, GOLD if i == selected else PAPER, true, -1, true)
	_text(right + Vector2(-35, 61), tool_name, 18)
	_text(right + Vector2(-33, -51), "Q", 17)
	_text(Vector2(size.x - 124, size.y - 164), "%d almas" % souls, 21)


func _medal(point: Vector2, radius: float, item: String, chosen: bool) -> void:
	draw_circle(point, radius, PAPER, true, -1, true)
	draw_circle(point, radius - 3.0, INK, false, 2.0, true)
	draw_circle(point, radius, GOLD if chosen else PAPER, false, 2.0, true)
	var icon := Icons.texture_for(item, 64)
	if icon != null:
		draw_texture_rect(icon, Rect2(point - Vector2.ONE * 31, Vector2.ONE * 62), false)


func _text(point: Vector2, message: String, font_size: int) -> void:
	var font := ThemeDB.fallback_font
	draw_string_outline(font, point, message, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, INK)
	draw_string(font, point, message, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, PAPER)
