class_name HudArt
extends Object
# O desenho da luta: barra do chefe, painel da equipe, contador de golpes, avisos, vitória e derrota
# e as dicas de botão. Desenhado dentro do Hud (hud.gd chama draw).

const RANKS := [[30, "LENDÁRIO!"], [20, "INSANO!"], [12, "BRUTAL!"], [6, "FEROZ!"], [2, ""]]

## state that lasts between frames, one for each Hud
static func _memo(hud: Hud) -> Dictionary:
	if not hud.has_meta("art"):
		hud.set_meta("art", {"heroes": [1.0, 1.0, 1.0], "call": "", "call_at": 0})
	return hud.get_meta("art")

static func _bar(hud: Hud, at: Vector2, w: float, h: float, k: float, color: Color, ghost := 0.0) -> void:
	UiKit.slab(hud, at - Vector2(4, 3), w + 8, h + 6, Color(UiKit.INK, 0.92), 0.6)
	UiKit.slab(hud, at, w, h, Color(0.18, 0.1, 0.24, 0.9), 0.6)
	if ghost > k:
		UiKit.slab(hud, at, w * clampf(ghost, 0.0, 1.0), h, Color(1.0, 0.82, 0.55, 0.9), 0.6)
	var fill := w * clampf(k, 0.0, 1.0)
	UiKit.slab(hud, at, fill, h, color, 0.6)
	# a band of shine along the top, and the cut where the fill ends
	UiKit.slab(hud, at + Vector2(h * 0.4, 0), fill, h * 0.32, Color(1, 1, 1, 0.28), 0.6)
	if fill > 2.0 and k < 0.999:
		hud.draw_line(at + Vector2(fill + h * 0.6, -3), at + Vector2(fill, h + 3), Color.WHITE, 2.5, true)

static func draw(hud: Hud) -> void:
	var g := hud.game
	var s := hud.get_viewport_rect().size
	var memo := _memo(hud)
	if g.dark > 0.0:
		hud.draw_rect(Rect2(Vector2.ZERO, s), Color(0.01, 0.0, 0.03, 0.82 * clampf(g.dark * 2.0, 0.0, 1.0)))
	if g.ult_t >= 0.0:
		_ultimate(hud, s)
		return
	var me := g.heroes[g.active]
	if g.over == "" and me.alive() and me.hp < me.max_hp * 0.3:
		_danger(hud, s)
	var task := g.task
	if not task or not task.solo:
		_boss(hud, s)
	if task:
		_objective(hud, task, s)
	for i in g.heroes.size():
		if not g.heroes[i].benched:
			_hero(hud, s, i, memo)
	if g.over == "":
		_combo(hud, s)
		_call(hud, s, memo)
		_controls(hud, s)
	else:
		_over(hud, s)

static func _ultimate(hud: Hud, s: Vector2) -> void:
	var g := hud.game
	var h: float = s.y * 0.1 * clampf(g.ult_t * 6.0, 0.0, 1.0)
	hud.draw_rect(Rect2(0, 0, s.x, h), UiKit.INK)
	hud.draw_rect(Rect2(0, s.y - h, s.x, h), UiKit.INK)
	var come := 1.0 - pow(1.0 - clampf(g.ult_t * 3.0, 0.0, 1.0), 3.0)
	UiKit.stroke(hud, Vector2(-60, s.y * 0.87), Vector2(s.x * 0.9 * come, s.y * 0.84), 100.0, Color(g.call_color.darkened(0.55), 0.85))
	UiKit.text(hud, g.call_text, Vector2(s.x * (come - 1.0) * 0.4, s.y * 0.89), 96, Color.WHITE, UiKit.title(), HORIZONTAL_ALIGNMENT_CENTER, s.x, 14)
	for i in 26:
		var y := fmod(i * 97.0, s.y)
		var x := fposmod(i * 311.0 - g.ult_t * 2600.0, s.x + 500.0) - 250.0
		if y < s.y * 0.2 or y > s.y * 0.75:
			hud.draw_line(Vector2(x, y), Vector2(x + 240, y), Color(g.call_color, 0.4), 2.0)

## the edges bleed when the hero in play is nearly down
static func _danger(hud: Hud, s: Vector2) -> void:
	var beat := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.007)
	for i in 6:
		var t := 14.0 * (i + 1)
		hud.draw_rect(Rect2(Vector2(t, t) * 0.5, s - Vector2(t, t)), Color(UiKit.RED, 0.09 * beat * (1.0 - i / 6.0)), false, t)

static func _boss(hud: Hud, s: Vector2) -> void:
	var b := hud.game.boss
	var k := b.hp / b.max_hp
	hud.ghost = maxf(k, hud.ghost - hud.get_process_delta_time() * 0.25)
	var w := minf(s.x * 0.52, 1100.0)
	var x := (s.x - w) * 0.5
	UiKit.stroke(hud, Vector2(x - 130, 44), Vector2(x + w * 0.55, 40), 56.0, Color(UiKit.INK, 0.7))
	var id := str(b.get_meta("id"))
	var title: String = b.title if Game.setup.mode == "world" else Story.boss_name(id, b.title).to_upper()
	var stage_name := Story.phase_name(id, b.phase, str(b.phase_names[b.phase])) if b.phase < b.phase_names.size() else ""
	UiKit.text(hud, title, Vector2(x + 6, 56), 46, UiKit.PAPER, UiKit.title())
	if stage_name != "" and stage_name.to_upper() != title:
		UiKit.text(hud, stage_name, Vector2(x, 54), 24, Color(0.95, 0.65, 0.78), null, HORIZONTAL_ALIGNMENT_RIGHT, w - 90)
	# one diamond for each phase of the fight still to be beaten
	for i in 3:
		var at := Vector2(x + w - 56 + i * 28, 45)
		var d := PackedVector2Array([at + Vector2(0, -12), at + Vector2(10, 0), at + Vector2(0, 12), at + Vector2(-10, 0)])
		hud.draw_colored_polygon(d, UiKit.RED if i >= b.phase else Color(UiKit.INK, 0.9))
		d.append(d[0])
		hud.draw_polyline(d, UiKit.PAPER, 1.5, true)
	_bar(hud, Vector2(x, 68), w, 22, k, UiKit.RED, hud.ghost)
	var broken := b.st == "broken"
	var guard := 1.0 if broken else b.posture / 100.0
	var gold := Color(1.0, 0.75, 0.2)
	if broken and Time.get_ticks_msec() % 300 < 150:
		gold = Color.WHITE
	_bar(hud, Vector2(x + w * 0.22, 98), w * 0.56, 7, guard, gold)
	if broken:
		UiKit.text(hud, "GUARDA QUEBRADA — %s EXECUTA" % Prompts.key("light"), Vector2(x, 138), 28, UiKit.GOLD, null, HORIZONTAL_ALIGNMENT_CENTER, w)

static func _hero(hud: Hud, s: Vector2, i: int, memo: Dictionary) -> void:
	var g := hud.game
	var h := g.heroes[i]
	var on := i == g.active
	var at := Vector2(40, s.y - 232 + i * 70)
	var tint := h.color if h.alive() else Color(0.35, 0.3, 0.4)
	var k := h.hp / h.max_hp
	var ghost: float = maxf(k, memo.heroes[i] - hud.get_process_delta_time() * 0.35)
	memo.heroes[i] = ghost
	var r := 34.0 if on else 26.0
	var mid := at + Vector2(30, 14)
	var d := PackedVector2Array([mid + Vector2(0, -r), mid + Vector2(r, 0), mid + Vector2(0, r), mid + Vector2(-r, 0)])
	hud.draw_colored_polygon(d, tint.darkened(0.6) if on else Color(UiKit.INK, 0.9))
	d.append(d[0])
	hud.draw_polyline(d, tint, 4.0 if on else 2.0, true)
	UiKit.text(hud, h.id.left(1).to_upper(), mid + Vector2(-r, r * 0.38), int(r * 1.15), Color.WHITE if h.alive() else tint, UiKit.title(), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0)
	var x := at.x + 74.0
	var w := 370.0 if on else 270.0
	UiKit.text(hud, h.id.to_upper(), Vector2(x + 8, at.y + 2), 30 if on else 22, tint.lerp(Color.WHITE, 0.35) if on else tint)
	UiKit.text(hud, "CAÍDO" if not h.alive() else "%d" % ceili(h.hp), Vector2(x, at.y + 2), 22 if on else 17, UiKit.PAPER, null, HORIZONTAL_ALIGNMENT_RIGHT, w + 6)
	_bar(hud, Vector2(x, at.y + 9), w, 15 if on else 10, k, Color(1.0, 0.3, 0.4) if k < 0.3 else Color(0.95, 0.93, 0.98), ghost)
	var full := h.energy >= 100.0
	_bar(hud, Vector2(x - 6, at.y + (31 if on else 26)), w * 0.74, 8, h.energy / 100.0, tint.lerp(Color.WHITE, 0.6 if full and Time.get_ticks_msec() % 400 < 200 else 0.0))
	if on and full:
		var cap := Vector2(48, s.y - 262)
		var width := UiKit.cap(hud, cap, Prompts.key("ult"), 22, h.color)
		UiKit.text(hud, "SUPREMO PRONTO", cap + Vector2(width + 12, 0), 30, h.color.lerp(Color.WHITE, 0.3 + 0.3 * sin(Time.get_ticks_msec() * 0.01)))

static func _combo(hud: Hud, s: Vector2) -> void:
	var g := hud.game
	if g.combo <= 1:
		return
	var pop := 1.0 + maxf(0.0, g.combo_t - 1.85) * 2.2
	var rank := ""
	for r: Array in RANKS:
		if g.combo >= r[0]:
			rank = r[1]
			break
	var mid := Vector2(s.x - 220, s.y * 0.4)
	for i in 12:
		var an := TAU * i / 12.0 + g.combo * 0.4
		hud.draw_line(mid + Vector2.from_angle(an) * 110.0 * pop, mid + Vector2.from_angle(an) * (140.0 + (i % 3) * 30.0) * pop, Color(UiKit.GOLD, clampf(g.combo_t - 1.0, 0.0, 1.0)), 3.0, true)
	hud.draw_set_transform(mid, -0.1)
	UiKit.stroke(hud, Vector2(-190, 40), Vector2(160, 34), 34.0, Color(UiKit.RED, 0.9))
	UiKit.text(hud, str(g.combo), Vector2(-200, 24), int(130 * pop), UiKit.GOLD, UiKit.title(), HORIZONTAL_ALIGNMENT_CENTER, 400, 14)
	UiKit.text(hud, "GOLPES", Vector2(-200, 62), 36, Color.WHITE, null, HORIZONTAL_ALIGNMENT_CENTER, 400)
	if rank != "":
		UiKit.text(hud, rank, Vector2(-200, 108), 44, Color.WHITE, UiKit.title(), HORIZONTAL_ALIGNMENT_CENTER, 400)
	# how long the string still holds
	UiKit.slab(hud, Vector2(-100, 122), 200.0 * clampf(g.combo_t / 2.0, 0.0, 1.0), 6, UiKit.GOLD)
	hud.draw_set_transform(Vector2.ZERO)

static func _call(hud: Hud, s: Vector2, memo: Dictionary) -> void:
	var g := hud.game
	if g.call_t <= 0.0:
		memo.call = ""
		return
	if memo.call != g.call_text:
		memo.call = g.call_text
		memo.call_at = Time.get_ticks_msec()
	var t: float = (Time.get_ticks_msec() - int(memo.call_at)) / 1000.0
	var k := clampf(t / 0.12, 0.0, 1.0)
	var a := clampf(g.call_t * 4.0, 0.0, 1.0)
	var y := s.y * (0.38 if str(Game.setup.mode) == "tutorial" else 0.27)
	var c := g.call_color
	var w: float = UiKit.title().get_string_size(g.call_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 82).x + 260.0
	UiKit.stroke(hud, Vector2(s.x * 0.5 - w * 0.5 * k, y - 16), Vector2(s.x * 0.5 + w * 0.5 * k, y - 34), 64.0, Color(UiKit.INK, 0.72 * a))
	UiKit.stroke(hud, Vector2(s.x * 0.5 - w * 0.42 * k, y + 18), Vector2(s.x * 0.5 + w * 0.42 * k, y + 2), 8.0, Color(c, a))
	UiKit.text(hud, g.call_text, Vector2(0, y), int(82 * (1.0 + (1.0 - k) * 0.7)), Color(c, a), UiKit.title(), HORIZONTAL_ALIGNMENT_CENTER, s.x)

## the buttons along the bottom: full at the start of a fight, faint afterwards
static func _controls(hud: Hud, s: Vector2) -> void:
	var list: Array = []
	for r: Array in [["light", "leve"], ["heavy", "pesado"], ["dodge", "esquiva"], ["parry", "parry"], ["swap", "troca"], ["pause", "pausa"]]:
		list.append([Prompts.key(r[0]), r[1]])
	if hud.game.frame > 1500 and not hud.game.paused:
		return   # learnt by now; the pause menu has the full list
	var w := UiKit.hints_width(list, 17)
	hud.draw_set_transform(Vector2((s.x - w) * 0.5, s.y - 22))
	UiKit.hints(hud, Vector2.ZERO, list, 17)
	hud.draw_set_transform(Vector2.ZERO)

static func _over(hud: Hud, s: Vector2) -> void:
	var g := hud.game
	if g.over_t <= 0.8:
		return
	var t := g.over_t - 0.8
	var won := g.over == "win"
	var next: bool = won and Game.setup.index + 1 < Game.setup.queue.size()
	hud.draw_rect(Rect2(Vector2.ZERO, s), Color(UiKit.INK, minf(0.68, t)))
	var k := clampf(t / 0.2, 0.0, 1.0)
	var accent := UiKit.GOLD if won else UiKit.RED
	UiKit.stroke(hud, Vector2(s.x * 0.08, s.y * 0.45), Vector2(s.x * 0.08 + s.x * 0.84 * k, s.y * 0.37), 150.0, Color(accent.darkened(0.35), 0.95))
	UiKit.stroke(hud, Vector2(s.x * 0.2, s.y * 0.52), Vector2(s.x * 0.2 + s.x * 0.62 * k, s.y * 0.47), 16.0, accent)
	UiKit.text(hud, "VITÓRIA" if won else "DERROTA", Vector2(0, s.y * 0.46), int(190 * (1.0 + pow(1.0 - k, 2.0))), Color(UiKit.PAPER, k), UiKit.title(), HORIZONTAL_ALIGNMENT_CENTER, s.x, 22)
	var world: bool = Game.setup.mode == "world"
	var list: Array = [[Prompts.key("restart"), "voltar ao mundo" if world else "próximo oponente" if next else "voltar ao menu" if won else "lutar de novo"]]
	if not world and (next or not won):
		list.append([Prompts.key("menu"), "menu"])
	if not won and g.task and g.task.defeat_text != "":
		UiKit.text(hud, g.task.defeat_text, Vector2(0, s.y * 0.53), 30, Color(1.0, 0.78, 0.78), null, HORIZONTAL_ALIGNMENT_CENTER, s.x)
	var w := UiKit.hints_width(list, 28)
	UiKit.hints(hud, Vector2((s.x - w) * 0.5, s.y * 0.56), list, 28)

## the objective of the battle: what to do and how it goes, and the bars of what can be struck
static func _objective(hud: Hud, task: Task, s: Vector2) -> void:
	var w := s.x * (0.52 if task.solo else 0.3)
	var x := (s.x - w) * 0.5
	var y := 58.0 if task.solo else 160.0
	UiKit.text(hud, task.label, Vector2(x, y), 40 if task.solo else 26, task.meter_color, UiKit.title())
	if task.note != "":
		UiKit.text(hud, task.note, Vector2(x, y), 22 if task.solo else 18, UiKit.PAPER, null, HORIZONTAL_ALIGNMENT_RIGHT, w)
	if task.k >= 0.0:
		_bar(hud, Vector2(x, y + 12), w, 18 if task.solo else 9, task.k, task.meter_color)
	UiKit.text(hud, task.goal, Vector2(0, y + (56 if task.solo else 42)), 20, Color(0.92, 0.88, 0.98), null, HORIZONTAL_ALIGNMENT_CENTER, s.x)
	for o: TaskTarget in task.targets:
		if o.label != "" and (o.active or o.label == "SAÍDA" or o.label == "Torre"):
			_mark(hud, o.position + Vector3(0, 2.6, 0), o.hp / o.max_hp if o.bar and o.active else -1.0, o.color, o.label)
	for m: TaskMinion in task.minions:
		if m.alive():
			_mark(hud, m.position + Vector3(0, 2.15, 0), m.hp / m.max_hp, UiKit.RED, "")

## a small bar or name floating over something in the arena
static func _mark(hud: Hud, at: Vector3, k: float, color: Color, text: String) -> void:
	var cam := hud.game.cam
	if cam.is_position_behind(at):
		return
	var p := cam.unproject_position(at)
	if k >= 0.0:
		_bar(hud, p + Vector2(-34, 0), 68, 6, k, color)
	if text != "":
		UiKit.text(hud, text, p + Vector2(-80, -8), 17, color, null, HORIZONTAL_ALIGNMENT_CENTER, 160)
