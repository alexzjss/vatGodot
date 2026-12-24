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
	if k * w > 1.0:
		draw_colored_polygon(shape.call(w * clampf(k, 0.0, 1.0)), color)
	var line: PackedVector2Array = shape.call(w)
	line.append(line[0])
	draw_polyline(line, Color(1, 0.93, 0.85, 0.55), 1.5, true)

func _text(text: String, at: Vector2, size_: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	var font := ThemeDB.fallback_font
	draw_string_outline(font, at, text, align, width, size_, maxi(4, size_ / 6), Color(0.04, 0.0, 0.07, 0.95))
	draw_string(font, at, text, align, width, size_, color)

func _draw() -> void:
	_fight()
	HudKit.draw(self)

func _fight() -> void:
	var s := get_viewport_rect().size
	if game.dark > 0.0:
		draw_rect(Rect2(Vector2.ZERO, s), Color(0.01, 0.0, 0.03, 0.82 * clampf(game.dark * 2.0, 0.0, 1.0)))
	var b := game.boss
	if game.ult_t >= 0.0:
		var c := game.call_color
		_text(game.call_text, Vector2(0, s.y * 0.95), 84, c, HORIZONTAL_ALIGNMENT_CENTER, s.x)
		return
	var task := game.task
	if task:
		_objective(task, s)
	var k := b.hp / b.max_hp
	if not task or not task.solo:
		ghost = maxf(k, ghost - get_process_delta_time() * 0.25)
		var w := s.x * 0.52
		var x := (s.x - w) * 0.5
		_text(b.title, Vector2(x, 54), 34, Color(1.0, 0.86, 0.8))
		if b.phase < b.phase_names.size() and str(b.phase_names[b.phase]).to_upper() != b.title:
			_text(str(b.phase_names[b.phase]), Vector2(x, 54), 20, Color(0.85, 0.65, 0.8), HORIZONTAL_ALIGNMENT_RIGHT, w)
		_bar(Vector2(x, 66), w, 20, ghost, Color(1.0, 0.8, 0.5, 0.85))
		_bar(Vector2(x, 66), w, 20, k, Color(0.93, 0.1, 0.35), Color(0, 0, 0, 0))
		_bar(Vector2(x + w * 0.2, 92), w * 0.6, 8, b.posture / 100.0, Color(1.0, 0.75, 0.2))
	for i in game.heroes.size():
		var h := game.heroes[i]
		if h.benched:
			continue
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
	_text("J leve   K pesado   Espaço esquiva   L parry   Q F G habilidades   H ferramenta   V supremo   Tab troca", Vector2(0, s.y - 18), 17, Color(0.85, 0.82, 0.95, 0.8), HORIZONTAL_ALIGNMENT_RIGHT, s.x - 30)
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
		_text("M / Select: voltar ao menu", Vector2(0, s.y * 0.58), 28, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, s.x)
	if game.over != "" and game.over_t > 0.8:
		draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, minf(0.6, game.over_t - 0.8)))
		var next: bool = game.over == "win" and Game.setup.index + 1 < Game.setup.queue.size()
		_text("VITÓRIA" if game.over == "win" else "DERROTA", Vector2(0, s.y * 0.46), 90, Color(1.0, 0.86, 0.5) if game.over == "win" else Game.PINK, HORIZONTAL_ALIGNMENT_CENTER, s.x)
		if game.over == "lose" and task and task.defeat_text != "":
			_text(task.defeat_text, Vector2(0, s.y * 0.51), 30, Color(1.0, 0.75, 0.75), HORIZONTAL_ALIGNMENT_CENTER, s.x)
		_text("Enter / Start: %s     M / Select: menu" % ("próximo oponente" if next else "lutar de novo" if game.over == "lose" else "voltar ao menu"), Vector2(0, s.y * 0.56), 30, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, s.x)

## the objective of the battle: what to do and how it goes, and the bars of what can be struck
func _objective(task: Task, s: Vector2) -> void:
	var w := s.x * (0.52 if task.solo else 0.3)
	var x := (s.x - w) * 0.5
	var y := 54.0 if task.solo else 132.0
	_text(task.label, Vector2(x, y), 34 if task.solo else 22, task.meter_color)
	if task.note != "":
		_text(task.note, Vector2(x, y), 20 if task.solo else 17, Color(0.95, 0.92, 1.0), HORIZONTAL_ALIGNMENT_RIGHT, w)
	if task.k >= 0.0:
		_bar(Vector2(x, y + 10), w, 18 if task.solo else 9, task.k, task.meter_color)
	_text(task.goal, Vector2(0, y + (54 if task.solo else 40)), 19, Color(0.92, 0.88, 0.98), HORIZONTAL_ALIGNMENT_CENTER, s.x)
	for o: TaskTarget in task.targets:
		if o.label != "" and (o.active or o.label == "SAÍDA" or o.label == "Torre"):
			_over(o.position + Vector3(0, 2.6, 0), o.hp / o.max_hp if o.bar and o.active else -1.0, o.color, o.label)
	for m: TaskMinion in task.minions:
		if m.alive():
			_over(m.position + Vector3(0, 2.15, 0), m.hp / m.max_hp, Color(0.95, 0.2, 0.4), "")

func _over(at: Vector3, k: float, color: Color, text: String) -> void:
	if game.cam.is_position_behind(at):
		return
	var p := game.cam.unproject_position(at)
	if k >= 0.0:
		_bar(p + Vector2(-34, 0), 68, 6, k, color)
	if text != "":
		_text(text, p + Vector2(-80, -8), 16, color, HORIZONTAL_ALIGNMENT_CENTER, 160)
