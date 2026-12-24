class_name TitleScreen
extends CanvasLayer
# A abertura: o nome cai na tela com um corte, e qualquer botão leva ao menu. Aparece uma vez por execução.

static var seen := false
signal closed

var art: Art
var t := 0.0
var leaving := -1.0
var _mark := 0

class Art extends Control:
	var screen: TitleScreen

	func _draw() -> void:
		var s := size
		var t := screen.t
		var out := clampf(screen.leaving / 0.35, 0.0, 1.0)
		var a := 1.0 - out
		draw_rect(Rect2(Vector2.ZERO, s), Color(UiKit.INK, 0.42 * a))
		# the black bars of a film, and rays turning behind the name
		var mid := Vector2(s.x * 0.5, s.y * 0.4)
		for i in 36:
			var an := TAU * i / 36.0 + t * 0.06
			var w := 0.028 + 0.018 * sin(i * 2.7)
			draw_colored_polygon(PackedVector2Array([mid + Vector2.from_angle(an) * 260.0, mid + Vector2.from_angle(an - w) * s.x, mid + Vector2.from_angle(an + w) * s.x]), Color(UiKit.RED, 0.11 * a * clampf(t * 2.0 - 0.6, 0.0, 1.0)))
		draw_rect(Rect2(0, -out * 130.0, s.x, 120), UiKit.INK)
		draw_rect(Rect2(0, s.y - 120 + out * 130.0, s.x, 120), UiKit.INK)
		var cut := clampf(t / 0.22, 0.0, 1.0)
		var shift := out * out * s.x
		UiKit.stroke(self, Vector2(s.x * 0.04 - shift, s.y * 0.5), Vector2(s.x * 0.04 + s.x * 0.92 * cut - shift, s.y * 0.34), 150.0, Color(UiKit.RED, 0.92 * a))
		UiKit.stroke(self, Vector2(s.x * 0.14 + shift, s.y * 0.565), Vector2(s.x * 0.14 + s.x * 0.74 * cut + shift, s.y * 0.455), 22.0, Color(UiKit.GOLD, 0.95 * a))
		_name(s, t, "VÍNCULOS", 0.18, s.y * 0.39, 230, -shift)
		_name(s, t, "ALÉM DO TEMPO", 0.45, s.y * 0.525, 116, shift)
		if t > 1.0 and screen.leaving < 0.0:
			var blink := 0.55 + 0.45 * sin(t * 4.0)
			UiKit.text(self, "APERTE QUALQUER BOTÃO", Vector2(0, s.y * 0.76), 44, Color(UiKit.PAPER, blink), null, HORIZONTAL_ALIGNMENT_CENTER, s.x)
		UiKit.text(self, "três caçadores, um só destino", Vector2(0, s.y - 46 + out * 130.0), 26, Color(UiKit.PAPER, 0.65 * a), null, HORIZONTAL_ALIGNMENT_CENTER, s.x)
		# the flash of the name landing
		var f := 1.0 - clampf(absf(t - 0.55) / 0.18, 0.0, 1.0)
		if f > 0.0:
			draw_rect(Rect2(Vector2.ZERO, s), Color(1, 0.96, 0.9, f * 0.55 * Settings.flash))

	## a word that slams in: big and faint at first, then at its size with a red ghost behind
	func _name(s: Vector2, t: float, word: String, at: float, y: float, px: int, shift: float) -> void:
		var k := clampf((t - at) / 0.16, 0.0, 1.0)
		if k <= 0.0:
			return
		var grow := 1.0 + pow(1.0 - k, 2.0) * 1.6
		var a := k * (1.0 - clampf(screen.leaving / 0.35, 0.0, 1.0))
		var shake := maxf(0.0, 1.0 - (t - at - 0.16) * 6.0) * 9.0 if k >= 1.0 else 0.0
		draw_set_transform(Vector2(s.x * 0.5 + shift + randf_range(-shake, shake), y + randf_range(-shake, shake)), -0.075, Vector2(grow, grow))
		var at_ := Vector2(-s.x * 0.5, 0)
		draw_string(UiKit.title(), at_ + Vector2(10, 12), word, HORIZONTAL_ALIGNMENT_CENTER, s.x, px, Color(UiKit.INK, 0.8 * a))
		UiKit.text(self, word, at_, px, Color(UiKit.PAPER, a), UiKit.title(), HORIZONTAL_ALIGNMENT_CENTER, s.x, px / 9)
		draw_set_transform(Vector2.ZERO)

func _ready() -> void:
	layer = 20
	seen = true
	art = Art.new()
	art.screen = self
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(art)

func _process(dt: float) -> void:
	t += dt
	if t >= 0.2 and _mark == 0:
		_mark = 1
		Snd.play("swing_heavy", 0.8, 0.0)
	if t >= 0.55 and _mark == 1:
		_mark = 2
		Snd.play("hit_heavy", 0.8, 0.0)
	if leaving >= 0.0:
		leaving += dt
		if leaving >= 0.35:
			closed.emit()
			queue_free()
	art.queue_redraw()

func dismiss() -> void:
	if leaving >= 0.0 or t < 0.3:
		return
	leaving = 0.0
	Snd.play("ui_ok", 0.8, 0.0)

# while it is up nothing under it hears a key or a button
func _input(e: InputEvent) -> void:
	if e is InputEventKey or e is InputEventJoypadButton or e is InputEventMouseButton or e is InputEventAction:
		get_viewport().set_input_as_handled()
		if e.is_pressed() and not e.is_echo():
			dismiss()
	elif e is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()
