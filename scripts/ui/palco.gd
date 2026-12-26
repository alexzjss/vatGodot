class_name PalcoBackdrop
extends Control

const UI := preload("res://scripts/ui/menu_ui.gd")
const Options := preload("res://scripts/progress/options_store.gd")
const HEROES := ["shinkai", "thomas", "mikhail"]
const STAY := 9.0
const RISE := 0.75
const FALL := 1.05

signal hero_changed(hero_id: String)

var centered := true
var stage: Control
var index := 0
var portrait: TextureRect
var glow: ColorRect
var _time := 0.0
var _switched := false
var _flash := 1.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_flash = float(Options.load_options().flash)
	portrait = UI.portrait(self, "")
	UI.rect(portrait, 0.22 if centered else 0.49, 0.15, 0.78 if centered else 1.0, 1.40)
	if stage != null:
		add_child(stage)
		stage.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		portrait.hide()
	glow = ColorRect.new()
	glow.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(glow)
	glow.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	glow.color = Color(1.0, 0.94, 0.77, 0.0)
	_show_hero()


func set_flash(value: float) -> void:
	_flash = value


func _show_hero() -> void:
	if stage == null:
		portrait.texture = UI.asset("fighters/%s/splash.webp" % HEROES[index])
	hero_changed.emit(HEROES[index])


func _process(delta: float) -> void:
	_time += delta
	if _time < STAY:
		return
	var t := _time - STAY
	if t >= RISE and not _switched:
		index = (index + 1) % HEROES.size()
		_switched = true
		_show_hero()
	var intensity := smoothstep(0.0, RISE, t) if t < RISE else 1.0 - smoothstep(RISE, RISE + FALL, t)
	glow.color.a = intensity * (0.94 if _flash > 0.0 else 0.17)
	if t >= RISE + FALL:
		_time = 0.0
		_switched = false


func _draw() -> void:
	for y in range(80):
		var f := y / 80.0
		draw_rect(Rect2(0, f * size.y, size.x, size.y / 80.0 + 1), Color("#376889").lerp(Color("#d8cbb1"), f))
	draw_circle(Vector2(size.x * (0.50 if centered else 0.76), size.y * 0.31), size.y * 0.095, Color("#f6eac7"))
	for i in range(3):
		var ridge := PackedVector2Array()
		for j in range(17):
			ridge.append(Vector2(size.x * j / 16.0, size.y * (0.68 + i * 0.08 + sin(j * 1.37 + i) * 0.07 + sin(j * 0.61) * 0.07)))
		ridge.append(Vector2(size.x, size.y))
		ridge.append(Vector2(0, size.y))
		draw_colored_polygon(ridge, Color("#788994").lerp(Color("#243446"), i / 2.0))
