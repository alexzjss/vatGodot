class_name Backdrop
extends Control
# O fundo desenhado do menu: a faixa de tinta atrás dos botões, o corte vermelho, as linhas de
# velocidade, as brasas e as dicas de botão no rodapé.

var t := 0.0
var cut := 0.0          # runs 0 to 1 each time a page opens
var embers: Array = []
var hints: Array = []   # filled by the menu

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r := RandomNumberGenerator.new()
	r.seed = 7
	for i in 70:
		embers.append([r.randf(), r.randf(), r.randf_range(0.02, 0.09), r.randf_range(1.2, 4.2), r.randf() * TAU])

func _process(dt: float) -> void:
	t += dt
	cut = minf(1.0, cut + dt * 4.0)
	queue_redraw()

func flash() -> void:
	cut = 0.0

func _draw() -> void:
	var s := size
	var come := 1.0 - pow(1.0 - cut, 3.0)
	# the ink the buttons stand on, torn along a slant
	draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(900, 0), Vector2(690, s.y), Vector2(0, s.y)]), Color(UiKit.INK, 0.8))
	draw_colored_polygon(PackedVector2Array([Vector2(912, 0), Vector2(946, 0), Vector2(736, s.y), Vector2(702, s.y)]), Color(UiKit.RED, 0.85))
	draw_line(Vector2(966, 0), Vector2(756, s.y), Color(UiKit.PAPER, 0.5), 3.0, true)
	UiKit.stroke(self, Vector2(-40, 244), Vector2(-40 + 800 * come, 226), 22.0, Color(UiKit.RED, 0.9))
	UiKit.stroke(self, Vector2(40, 248), Vector2(40 + 560 * come, 240), 7.0, Color(UiKit.GOLD, 0.8))
	# speed lines racing in from the right edge
	for i in 22:
		var y := fmod(i * 137.0 + 40.0, s.y)
		var k := fmod(t * (0.35 + 0.05 * (i % 5)) + i * 0.173, 1.0)
		var x := s.x - k * s.x * 0.45
		var long := 120.0 + (i % 4) * 90.0
		var edge := absf(y / s.y - 0.5) * 2.0   # only near the top and bottom, clear of the fighter
		if edge > 0.55:
			draw_line(Vector2(x, y), Vector2(x + long, y - long * 0.12), Color(UiKit.PAPER, 0.22 * (1.0 - k) * edge), 2.0, true)
	for e: Array in embers:
		var y := fposmod(e[1] - t * e[2], 1.0) * s.y
		var x: float = e[0] * s.x + sin(t * 1.3 + e[4]) * 26.0
		var c := UiKit.RED.lerp(UiKit.GOLD, e[0])
		draw_circle(Vector2(x, y), e[3], Color(c, 0.55 * (0.6 + 0.4 * sin(t * 5.0 + e[4]))))
	if not hints.is_empty():
		var w := UiKit.hints_width(hints)
		UiKit.slab(self, Vector2(s.x - w - 70, s.y - 58), w + 70, 42, Color(UiKit.INK, 0.75))
		UiKit.hints(self, Vector2(s.x - w - 36, s.y - 30), hints)
