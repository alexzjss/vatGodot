class_name Hud
extends Control
# bars drawn by hand, leaning like brush strokes

var game: Game
var ghost := 1.0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _bar(at: Vector2, w: float, h: float, k: float, color: Color, back := Color(0.02, 0.01, 0.05, 0.75)) -> void:
	var lean := h * 0.7
	var shape := func(len_: float) -> PackedVector2Array:
		return PackedVector2Array([at + Vector2(lean, 0), at + Vector2(lean + len_, 0), at + Vector2(len_, h), at + Vector2(0, h)])
	draw_colored_polygon(shape.call(w), back)
	if k > 0.004:
		draw_colored_polygon(shape.call(w * clampf(k, 0.0, 1.0)), color)
	var line: PackedVector2Array = shape.call(w)
	line.append(line[0])
	draw_polyline(line, Color(1, 0.93, 0.85, 0.55), 1.5, true)

func _text(text: String, at: Vector2, size_: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	var font := ThemeDB.fallback_font
	draw_string_outline(font, at, text, align, width, size_, maxi(4, size_ / 6), Color(0.04, 0.0, 0.07, 0.95))
	draw_string(font, at, text, align, width, size_, color)

func _draw() -> void:
	var s := get_viewport_rect().size
	if game.dark > 0.0:
		draw_rect(Rect2(Vector2.ZERO, s), Color(0.01, 0.0, 0.03, 0.82 * clampf(game.dark * 2.0, 0.0, 1.0)))
	var b := game.boss
	if game.ult_t >= 0.0:
		var c := game.call_color
		_text(game.call_text, Vector2(0, s.y * 0.95), 84, c, HORIZONTAL_ALIGNMENT_CENTER, s.x)
		return
	var k := b.hp / b.max_hp
	ghost = maxf(k, ghost - get_process_delta_time() * 0.25)
	var w := s.x * 0.52
	var x := (s.x - w) * 0.5
	var id := str(b.get_meta("id"))
	var title := Story.boss_name(id, b.title).to_upper()
	var stage_name := Story.phase_name(id, b.phase, str(b.phase_names[b.phase])) if b.phase < b.phase_names.size() else ""
	_text(title, Vector2(x, 54), 34, Color(1.0, 0.86, 0.8))
	if stage_name != "" and stage_name.to_upper() != title:
		_text(stage_name, Vector2(x, 54), 20, Color(0.85, 0.65, 0.8), HORIZONTAL_ALIGNMENT_RIGHT, w)
	_bar(Vector2(x, 66), w, 20, ghost, Color(1.0, 0.8, 0.5, 0.85))
	_bar(Vector2(x, 66), w, 20, k, Color(0.93, 0.1, 0.35), Color(0, 0, 0, 0))
	_bar(Vector2(x + w * 0.2, 92), w * 0.6, 8, b.posture / 100.0, Color(1.0, 0.75, 0.2))
	for i in game.heroes.size():
		var h := game.heroes[i]
		var on := i == game.active
		var at := Vector2(48, s.y - 190 + i * 58)
		var tint := h.color if h.alive() else Color(0.35, 0.3, 0.4)
		if on:
			draw_colored_polygon(PackedVector2Array([at + Vector2(-24, -14), at + Vector2(-8, -2), at + Vector2(-24, 10)]), tint)
		_text(h.id.to_upper(), at, 26 if on else 20, tint)
		_bar(at + Vector2(0, 8), 360 if on else 270, 14 if on else 10, h.hp / h.max_hp, Color(0.95, 0.93, 0.98))
		_bar(at + Vector2(0, 26 if on else 22), 270 if on else 200, 7, h.energy / 100.0, tint.lerp(Color.WHITE, 0.4 if h.energy >= 100.0 and Time.get_ticks_msec() % 400 < 200 else 0.0))
	var me := game.heroes[game.active]
	if me.energy >= 100.0:
		_text("SUPREMO PRONTO  [V] / ▼", Vector2(48, s.y - 215), 22, me.color)
	_text("J leve   K pesado   Espaço esquiva   L parry   Q habilidade   V supremo   Tab troca", Vector2(0, s.y - 18), 17, Color(0.85, 0.82, 0.95, 0.8), HORIZONTAL_ALIGNMENT_RIGHT, s.x - 30)
	if game.combo > 1:
		var pop := 1.0 + maxf(0.0, game.combo_t - 1.85) * 2.0
		_text(str(game.combo), Vector2(s.x - 360, s.y * 0.42), int(104 * pop), Color(1.0, 0.82, 0.35), HORIZONTAL_ALIGNMENT_RIGHT, 300)
		_text("GOLPES", Vector2(s.x - 360, s.y * 0.42 + 38), 30, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 300)
	if game.call_t > 0.0 and game.over == "":
		var c := game.call_color
		c.a = clampf(game.call_t * 4.0, 0.0, 1.0)
		_text(game.call_text, Vector2(0, s.y * 0.25), 68, c, HORIZONTAL_ALIGNMENT_CENTER, s.x)
	if game.paused:
		draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.55))
		_text("PAUSA", Vector2(0, s.y * 0.5), 80, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, s.x)
		_text("M / Select: fugir" if Game.setup.mode == "world" else "M / Select: voltar ao menu", Vector2(0, s.y * 0.58), 28, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, s.x)
	if game.over != "" and game.over_t > 0.8:
		draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, minf(0.6, game.over_t - 0.8)))
		var next: bool = game.over == "win" and Game.setup.index + 1 < Game.setup.queue.size()
		_text("VITÓRIA" if game.over == "win" else "DERROTA", Vector2(0, s.y * 0.46), 90, Color(1.0, 0.86, 0.5) if game.over == "win" else Game.PINK, HORIZONTAL_ALIGNMENT_CENTER, s.x)
		_text("Enter / Start: voltar ao mundo" if Game.setup.mode == "world" else "Enter / Start: %s     M / Select: menu" % ("próximo oponente" if next else "lutar de novo" if game.over == "lose" else "voltar ao menu"), Vector2(0, s.y * 0.56), 30, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, s.x)
