class_name GalaxiaBackdrop
extends Control

const UI := preload("res://scripts/ui/menu_ui.gd")
const PALETTES := {
	"shinkai": Color("#4aa8ff"), "thomas": Color("#3dff8a"),
	"mikhail": Color("#a04cff"), "kaizerluz": Color("#ffc64a"),
}

var hero_id := "shinkai"
var portrait: TextureRect
var _stars: Array[Vector3] = []
var _clock := 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var random := RandomNumberGenerator.new()
	random.seed = 18423
	for i in range(155):
		_stars.append(Vector3(random.randf(), random.randf(), random.randf()))
	portrait = UI.portrait(self, "")
	UI.rect(portrait, 0.09, 0.04, 0.91, 1.06)
	show_hero(hero_id)


func show_hero(id: String, outfit: String = "") -> void:
	hero_id = id
	if portrait != null:
		var art := UI.asset("fighters/%s/gear/%s.webp" % [id, outfit]) if not outfit.is_empty() else null
		portrait.texture = art if art != null else UI.asset("fighters/%s/splash.webp" % id)
	queue_redraw()


func _process(delta: float) -> void:
	_clock += delta
	queue_redraw()


func _draw() -> void:
	var tint: Color = PALETTES.get(hero_id, PALETTES.shinkai)
	draw_rect(Rect2(Vector2.ZERO, size), Color("#0d101f"))
	for i in range(23):
		var f := i / 23.0
		var fog := tint
		fog.a = 0.024 + f * 0.016
		var center := size * Vector2(0.42 + f * 0.13, 0.43 + sin(f * 12.0) * 0.12)
		draw_circle(center, size.y * (0.62 - 0.51 * f), fog)
	for star in _stars:
		var light := tint.lerp(Color.WHITE, 0.68)
		light.a = 0.36 + 0.32 * sin(_clock * 0.7 + star.z * 27.0)
		draw_circle(size * Vector2(star.x, star.y), 0.7 + star.z * 1.45, light)
	if portrait != null and portrait.texture == null:
		draw_circle(size * Vector2(0.5, 0.26), size.y * 0.065, Color("#121624"))
		var torso := PackedVector2Array([size * Vector2(0.43, 0.34), size * Vector2(0.57, 0.34),
			size * Vector2(0.65, 0.82), size * Vector2(0.35, 0.82)])
		draw_colored_polygon(torso, Color("#121624"))
