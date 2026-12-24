class_name WorldHud
extends Control
# what is written over the open world: the name of the region, what can be done here, the party and what was gathered

var world: Node
var title := ""
var sub := ""
var title_t := 0.0
var toast_text := ""
var toast_t := 0.0
var prompt := ""
var page: Array = []     # [title, text] of what is being read
var flash := 0.0
var black := 1.0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func banner(big: String, small := "", time := 3.5) -> void:
	title = big
	sub = small
	title_t = time

func toast(text: String, time := 3.0) -> void:
	toast_text = text
	toast_t = time

func step(dt: float) -> void:
	title_t -= dt
	toast_t -= dt
	flash = maxf(0.0, flash - dt * 0.6)
	black = maxf(0.0, black - dt * 1.6)
	queue_redraw()

func _text(text: String, at: Vector2, size_: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	var font := ThemeDB.fallback_font
	draw_string_outline(font, at, text, align, width, size_, maxi(4, size_ / 6), Color(0.04, 0.0, 0.07, 0.95 * color.a))
	draw_string(font, at, text, align, width, size_, color)

## a panel leaning like a brush stroke
func _slab(r: Rect2, color: Color, lean := 26.0) -> void:
	var p := PackedVector2Array([r.position + Vector2(lean, 0), r.position + Vector2(r.size.x + lean, 0), r.position + r.size, r.position + Vector2(0, r.size.y)])
	draw_colored_polygon(p, color)
	p.append(p[0])
	draw_polyline(p, Color(1.0, 0.72, 0.35, 0.8), 2.0, true)

func _draw() -> void:
	var s := get_viewport_rect().size
	if world.map != null and world.map.is_full():
		return
	if title_t > 0.0:
		var a := clampf(title_t * 1.5, 0.0, 1.0)
		var y := s.y * 0.23
		_text(title, Vector2(0, y), 64, Color(1.0, 0.86, 0.6, a), HORIZONTAL_ALIGNMENT_CENTER, s.x)
		draw_line(Vector2(s.x * 0.34, y + 18), Vector2(s.x * 0.66, y + 18), Color(1.0, 0.35, 0.4, a * 0.9), 3.0)
		_text(sub, Vector2(0, y + 54), 24, Color(0.9, 0.84, 1.0, a), HORIZONTAL_ALIGNMENT_CENTER, s.x)
	for i in world.party.size():
		var on: bool = i == int(world.state.leader)
		var at := Vector2(46, s.y - 150 + i * 40)
		var tint: Color = Game.ROSTER[i][1]
		if on:
			draw_colored_polygon(PackedVector2Array([at + Vector2(-24, -18), at + Vector2(-8, -7), at + Vector2(-24, 4)]), tint)
		_text(str(Game.ROSTER[i][0]).to_upper(), at, 30 if on else 21, tint if on else tint.darkened(0.2))
	_text("Almas %d" % int(world.state.souls), Vector2(0, s.y - 70), 28, Color(1.0, 0.82, 0.45), HORIZONTAL_ALIGNMENT_RIGHT, s.x - 34)
	var bag := []
	for k: String in world.state.mats:
		bag.append("%s %d" % [WorldTexts.MATS.get(k, k), int(world.state.mats[k])])
	_text("   ".join(bag), Vector2(0, s.y - 42), 19, Color(0.85, 0.8, 0.95), HORIZONTAL_ALIGNMENT_RIGHT, s.x - 34)
	_text("WASD mover   Shift correr   E interagir   Tab troca   M mapa   Esc pausa", Vector2(0, s.y - 16), 16, Color(0.85, 0.82, 0.95, 0.75), HORIZONTAL_ALIGNMENT_RIGHT, s.x - 34)
	if prompt != "":
		var w := 600.0
		_slab(Rect2((s.x - w) * 0.5 - 13, s.y * 0.77, w, 52), Color(0.05, 0.01, 0.09, 0.85))
		_text(prompt, Vector2(0, s.y * 0.77 + 35), 26, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, s.x)
	if toast_t > 0.0:
		_text(toast_text, Vector2(0, s.y * 0.70), 26, Color(1.0, 0.9, 0.65, clampf(toast_t * 2.0, 0.0, 1.0)), HORIZONTAL_ALIGNMENT_CENTER, s.x)
	if not page.is_empty():
		var w := minf(1000.0, s.x * 0.8)
		var box := Rect2((s.x - w) * 0.5 - 13, s.y * 0.52, w, 300)
		_slab(box, Color(0.04, 0.01, 0.08, 0.94))
		_text(page[0], box.position + Vector2(60, 60), 36, Color(1.0, 0.8, 0.45))
		var font := ThemeDB.fallback_font
		draw_multiline_string(font, box.position + Vector2(50, 115), page[1], HORIZONTAL_ALIGNMENT_LEFT, w - 90, 28, -1, Color(0.93, 0.9, 1.0))
		_text("E / (A): fechar", box.position + Vector2(0, box.size.y - 22), 20, Color(0.75, 0.7, 0.9), HORIZONTAL_ALIGNMENT_RIGHT, w - 40)
	if flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, s), Color(0.9, 0.1, 0.3, flash * 0.55))
		for i in 26:
			var a := TAU * i / 26.0 + i * 0.7
			var d := Vector2(cos(a), sin(a))
			var c := s * 0.5
			draw_colored_polygon(PackedVector2Array([c + d * s.y * (0.28 + 0.1 * (i % 3)), c + d.rotated(0.025) * s.x, c + d.rotated(-0.025) * s.x]), Color(0.02, 0.0, 0.05, clampf(flash * 1.6, 0.0, 1.0)))
	if black > 0.0:
		draw_rect(Rect2(Vector2.ZERO, s), Color(0.01, 0.0, 0.03, black))
