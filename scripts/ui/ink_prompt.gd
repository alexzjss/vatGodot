class_name InkPrompt
extends Control

enum Kind { NONE, RING, BAR, HIT }

const INK := Color("#0c0910")
const PAPER := Color("#efe7d8")
const MISS := Color("#c8324a")

var kind := Kind.NONE
var caption := ""
var progress := 0.0
var ratio := 0.5
var left_color := PAPER
var right_color := MISS
var hit_ok := false
var _bar_hit := false
var _elapsed := 0.0
var _drops: Array[Vector3] = []
var _text: Label


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_text = Label.new()
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_text.mouse_filter = MOUSE_FILTER_IGNORE
	_text.add_theme_font_size_override(&"font_size", 26)
	_text.add_theme_color_override(&"font_color", PAPER)
	_text.add_theme_color_override(&"font_outline_color", INK)
	_text.add_theme_constant_override(&"outline_size", 8)
	add_child(_text)
	_refresh()


func show_ring(label: String, progress: float, color: Color) -> void:
	kind = Kind.RING
	caption = label
	self.progress = clampf(progress, 0.0, 1.0)
	left_color = color
	right_color = MISS
	_refresh()


func show_bar(label: String, ratio: float, left_color: Color, right_color: Color) -> void:
	kind = Kind.BAR
	caption = label
	self.ratio = clampf(ratio, 0.0, 1.0)
	self.left_color = left_color
	self.right_color = right_color
	_refresh()


func hit(ok: bool) -> void:
	if kind != Kind.HIT:
		_bar_hit = kind == Kind.BAR
	kind = Kind.HIT
	caption = ""
	hit_ok = ok
	_elapsed = 0.0
	_drops.clear()
	for i in range(26 if ok else 12):
		var launch := Vector2.from_angle(randf() * TAU) * randf_range(0.35, 1.35) * (480.0 if ok else 240.0)
		_drops.append(Vector3(launch.x, launch.y, randf_range(1.6, 5.4)))
	_refresh()


func clear() -> void:
	kind = Kind.NONE
	caption = ""
	_drops.clear()
	_refresh()


func _refresh() -> void:
	set_process(kind == Kind.HIT)
	if _text != null:
		_text.text = caption
		var y := 0.20 if kind == Kind.BAR else 0.73
		_text.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_text.anchor_top = y
		_text.anchor_bottom = y
		_text.offset_top = -86.0 if kind == Kind.BAR else -24.0
		_text.offset_bottom = -38.0 if kind == Kind.BAR else 24.0
	queue_redraw()


func _duration() -> float:
	return 0.55 if _bar_hit else 0.42


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _duration():
		clear()
	else:
		queue_redraw()


func _draw() -> void:
	var unit := clampf(size.y / 700.0, 0.6, 1.25)
	var radius := 46.0 * unit
	var center := size * Vector2(0.5, 0.73)
	match kind:
		Kind.RING:
			var target := _ring(center, radius)
			_brush(target, 0.985, 13.0 * unit, INK, 89)
			_brush(target, 0.97, 4.0 * unit, left_color, 97, 6)
			var closing := _ring(center, radius * (1.0 + 1.6 * (1.0 - progress)), -PI / 2.0 + progress * 2.4)
			_brush(closing, 0.93, 13.0 * unit, INK, 101, 10)
			_brush(closing, 0.92, 8.0 * unit, PAPER, 103, 10)
		Kind.BAR:
			_draw_bar(size * Vector2(0.5, 0.20), unit)
		Kind.HIT:
			_draw_hit(size * Vector2(0.5, 0.20) if _bar_hit else center, radius, unit)


func _draw_bar(center: Vector2, unit: float) -> void:
	var half := minf(330.0, size.x * 0.37)
	var line := _line(center, half)
	var width := 28.0 * unit
	_brush(line, 1.0, width * 1.55, INK, 29, 22)
	_brush(_line(center, half, true), 1.0 - ratio, width, right_color, 31)
	_brush(line, ratio, width, left_color, 37)
	if ratio > 0.0 and ratio < 1.0:
		var seam: Vector4 = line.call(ratio)
		var tooth := func(u: float) -> Vector4:
			return Vector4(seam.x + (_smooth(u * 9.0, 41) - 0.5) * 16.0, seam.y + (u - 0.5) * width * 2.2, 1.0, 0.0)
		_brush(tooth, 1.0, 9.0 * unit, PAPER, 41, 8)


func _draw_hit(center: Vector2, radius: float, unit: float) -> void:
	var t := _elapsed / _duration()
	var alpha := 1.0 - t * t
	var pigment := left_color if hit_ok else right_color
	if hit_ok and _bar_hit:
		_brush(_line(center, minf(420.0, size.x * 0.46) * minf(1.0, 0.35 + 2.4 * t)),
			minf(1.0, t * 3.2), 42.0 * unit, pigment, 47, 24, alpha)
	elif hit_ok:
		_brush(_ring(center, radius * (1.0 + t * 1.5), t * 3.0), 0.9, 18.0 * unit * (1.0 - t * 0.6), pigment, 107, 14, alpha)
		_brush(_line(center, radius * 2.4), minf(1.0, t * 4.0), 12.0 * unit, PAPER, 109, 10, alpha * (1.0 - t))
	else:
		for i in range(4):
			var angle := i * TAU / 4.0 + 0.7
			var fragment := center + Vector2.from_angle(angle) * t * 40.0 + Vector2.DOWN * t * t * 60.0
			_brush(_ring(fragment, radius, angle + t * 1.4), 0.17, 12.0 * unit, pigment if i % 2 else INK, 113 + i, 9, alpha)
	for i in range(_drops.size()):
		var drop := _drops[i]
		var direction := Vector2(drop.x, drop.y)
		var point := center + direction * (1.0 - exp(-5.0 * _elapsed)) * 0.2 * unit + Vector2.DOWN * 175.0 * _elapsed * _elapsed * unit
		var color := INK if i % 3 == 0 else pigment
		color.a *= 1.0 - t * t * t
		var tip := direction.normalized() * drop.z * (1.0 - t)
		draw_line(point - tip, point + tip, color, drop.z * unit * (1.0 - t * 0.6), true)


static func _ring(center: Vector2, radius: float, start: float = -PI / 2.0) -> Callable:
	return func(u: float) -> Vector4:
		var angle := start + u * TAU
		var normal := Vector2.from_angle(angle)
		var point := center + normal * radius * (1.0 + 0.035 * sin(angle * 2.0 + 1.7) + 0.02 * sin(angle * 5.0))
		return Vector4(point.x, point.y, normal.x, normal.y)


static func _line(center: Vector2, half: float, reverse: bool = false) -> Callable:
	return func(u: float) -> Vector4:
		var f := 1.0 - u if reverse else u
		return Vector4(center.x + (f * 2.0 - 1.0) * half, center.y + sin(f * 5.0) * 2.0 - f * 6.0, 0.0, 1.0)


func _brush(at: Callable, length: float, width: float, color: Color, seed: int, hairs: int = 16, alpha: float = 1.0) -> void:
	if length < 0.004 or size.x <= 0.0:
		return
	var steps := maxi(8, ceili(length * 72.0))
	for h in range(hairs):
		var offset := h / float(hairs - 1) - 0.5 + (_noise(h, seed) - 0.5) * 0.12
		var edge := absf(offset) * 2.0
		var start := _noise(h, seed + 1) * 0.03 * edge
		var end := length - _noise(h, seed + 2) * 0.09 * edge
		if end <= start:
			continue
		var pigment := color
		pigment.a *= alpha * (0.55 + _noise(h, seed + 3) * 0.25 if edge > 0.7 else 0.92)
		var thickness := width / hairs * (1.1 if edge > 0.7 else 2.1)
		var points := PackedVector2Array()
		for i in range(steps + 1):
			var v := i / float(steps)
			var u := lerpf(start, end, v)
			if edge > 0.55 and _smooth(u * 34.0, seed + h * 7) < (edge - 0.55) * 1.1:
				if points.size() > 1:
					draw_polyline(points, pigment, thickness, true)
				points.clear()
				continue
			var sample: Vector4 = at.call(u)
			var taper := (0.55 + 0.45 * minf(1.0, v * 7.0)) * (1.0 - 0.35 * maxf(0.0, v - 0.8) * 5.0)
			var spread := width * (offset * taper + (_smooth(u * 18.0, seed + h) - 0.5) * 0.12)
			points.append(Vector2(sample.x, sample.y) + Vector2(sample.z, sample.w) * spread)
		if points.size() > 1:
			draw_polyline(points, pigment, thickness, true)


static func _noise(index: int, seed: int) -> float:
	var value := sin(index * 127.1 + seed * 311.7) * 43758.5453
	return value - floorf(value)


static func _smooth(value: float, seed: int) -> float:
	var i := floori(value)
	var f := value - i
	return lerpf(_noise(i, seed), _noise(i + 1, seed), f * f * (3.0 - 2.0 * f))
