class_name HudKit
extends Object
# Os três espaços de habilidade, a ferramenta, os bônus ativos, o corte com o nome do golpe e o
# quadro de recompensa. Desenhado dentro do Hud.

const KEYS := [["Q", "RB"], ["F", "LT"], ["G", "RT"], ["H", "▲"]]

static func draw(hud: Hud) -> void:
	var g := hud.game
	var s := hud.get_viewport_rect().size
	if g.over != "":
		_reward(hud, s)
		return
	if g.ult_t >= 0.0:
		return
	for h: Hero in g.heroes:
		if h.kit.forms.changing:
			# the cinema bars while he turns
			hud.draw_rect(Rect2(0, 0, s.x, 90), Color.BLACK)
			hud.draw_rect(Rect2(0, s.y - 90, s.x, 90), Color.BLACK)
			_banner(hud, s)
			return
	var me := g.heroes[g.active]
	var kit := me.kit
	if kit.tools.aiming and me.driven and not kit.tools.shot:
		_sight(hud, kit)
	var pad := not Input.get_connected_joypads().is_empty()
	var x := s.x - 470.0
	var y := s.y - 150.0
	for i in 4:
		var k := kit.skill_at(i) if i < 3 else _tool_shown(kit)
		var d: Dictionary = {} if k == "" else Catalog.item(k)
		var at := Vector2(x + i * 112.0, y)
		var ready: bool = k != "" and kit.cools.get(k, 0.0) <= 0.0 and not kit.spent.has(k) and (i == 3 or me.energy >= kit.price(k))
		var back := Color(0.03, 0.01, 0.08, 0.82)
		var diamond := PackedVector2Array([at + Vector2(0, -42), at + Vector2(46, 0), at + Vector2(0, 42), at + Vector2(-46, 0)])
		hud.draw_colored_polygon(diamond, back)
		if ready:
			var glow := me.color
			glow.a = 0.45 + 0.15 * sin(Time.get_ticks_msec() * 0.006)
			hud.draw_colored_polygon(diamond, glow)
		diamond.append(diamond[0])
		hud.draw_polyline(diamond, me.color if ready else Color(0.5, 0.45, 0.6), 2.5, true)
		var name_ := str(d.get("name", "—" if i < Progress.slots(me.id) or i == 3 else "travado"))
		var short := name_.substr(0, 2).to_upper() if k != "" else "—"
		hud._text(short, at + Vector2(-46, 9), 26, Color.WHITE if ready else Color(0.6, 0.56, 0.7), HORIZONTAL_ALIGNMENT_CENTER, 92)
		var cool: float = kit.cools.get(k, 0.0)
		if k != "" and cool > 0.0:
			hud._text(str(int(ceil(cool))), at + Vector2(-46, -12), 20, Color(1.0, 0.8, 0.4), HORIZONTAL_ALIGNMENT_CENTER, 92)
		hud._text(KEYS[i][1 if pad else 0], at + Vector2(-46, -48), 20, Color(1.0, 0.86, 0.5), HORIZONTAL_ALIGNMENT_CENTER, 92)
		hud._text(_fit(name_), at + Vector2(-56, 58 + (i % 2) * 14), 13, Color(0.9, 0.88, 1.0), HORIZONTAL_ALIGNMENT_CENTER, 112)
	var tags: Array = []
	if kit.forms.on():
		tags.append("%s %d" % [kit.forms.form.name, int(ceil(kit.forms.left))])
	if kit.forms.ready():
		hud._text("%s: DESPERTAR" % ("R3" if pad else "X"), Vector2(s.x - 530, y - 110 - 26 * 3), 26, kit.forms.form.color, HORIZONTAL_ALIGNMENT_RIGHT, 500)
	for b: String in kit.buffs:
		if kit.buffs[b] > 0.0:
			tags.append("%s %d" % [Catalog.SKILLS[b].name, int(ceil(kit.buffs[b]))])
	if kit.sick > 0:
		tags.append("Doença %d" % kit.sick)
	if kit.stored > 0:
		tags.append("Carga %d/3" % kit.stored)
	if g.field.domain > 0.0:
		tags.append("Tsukuyomi %d" % int(ceil(g.field.domain)))
	for i in tags.size():
		hud._text(tags[i], Vector2(s.x - 530, y - 82 - i * 26), 20, me.color.lerp(Color.WHITE, 0.4), HORIZONTAL_ALIGNMENT_RIGHT, 500)
	_banner(hud, s)

## the cross hair of the rifle: it turns gold on the head
static func _sight(hud: Hud, kit: Kit) -> void:
	var cam: Camera3D = kit.hero.game.cam
	var p := cam.unproject_position(kit.tools.point())
	var on := kit.tools.on_target()
	var c := Color(1.0, 0.8, 0.25) if on == "head" else Color.WHITE if on == "body" else Color(1.0, 0.35, 0.35)
	hud.draw_arc(p, 26, 0, TAU, 40, c, 2.5, true)
	for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		hud.draw_line(p + d * 12, p + d * 44, c, 2.5, true)
	hud.draw_circle(p, 3, c)
	hud._text("Mire e solte H (ou golpe leve) para atirar", p + Vector2(-250, 86), 20, Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_CENTER, 500)

static func _tool_shown(kit: Kit) -> String:
	var k := kit.next_tool()
	if k != "":
		return k
	for a: String in kit.accs():
		if a != "" and Catalog.ACCS[a].get("tool", false):
			return a
	return ""

static func _fit(t: String) -> String:
	return t if t.length() <= 17 else t.substr(0, 16) + "."

## the slanted stripe with the name of what was just used
static func _banner(hud: Hud, s: Vector2) -> void:
	var b: Dictionary = hud.game.field.banner
	if b.is_empty():
		return
	var t: float = b.t
	var come := 1.0 - pow(1.0 - clampf(t / 0.14, 0.0, 1.0), 3.0)
	var go := clampf((t - 0.85) / 0.25, 0.0, 1.0)
	var y := s.y * 0.66
	var w := 720.0
	var x := lerpf(-w - 100.0, -40.0, come) - go * (w + 100.0)
	var color: Color = b.color
	hud.draw_colored_polygon(PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w - 60, y + 78), Vector2(x, y + 78)]), Color(0.02, 0.0, 0.06, 0.82))
	hud.draw_line(Vector2(x, y), Vector2(x + w, y), color, 5.0, true)
	hud.draw_line(Vector2(x, y + 78), Vector2(x + w - 60, y + 78), color, 2.0, true)
	for i in 5:
		var ly := y + 10.0 + i * 15.0
		hud.draw_line(Vector2(x + w - 30 + i * 14, ly), Vector2(x + w + 120 + i * 40, ly), Color(color, 0.6 * (1.0 - go)), 2.0)
	hud._text(str(b.text), Vector2(x + 80, y + 55), 44, Color.WHITE)
	if b.sub != "":
		hud._text(str(b.sub), Vector2(x + 82, y - 8), 20, color)

static func _reward(hud: Hud, s: Vector2) -> void:
	var g := hud.game
	var r: Dictionary = g.field.reward
	if r.is_empty() or g.over_t < 1.2:
		return
	var y := s.y * 0.63
	hud._text("+%d experiência     +%d almas%s" % [r.xp, r.souls, "     +%d ponto(s) de árvore" % r.pts if r.pts > 0 else ""], Vector2(0, y), 34, Color(1.0, 0.86, 0.55), HORIZONTAL_ALIGNMENT_CENTER, s.x)
	var st := Progress.standing()
	if not r.get("loot", []).is_empty():
		hud._text("ACHOU: " + ", ".join(r.loot), Vector2(0, y + 140), 22, Color(0.8, 0.9, 1.0), HORIZONTAL_ALIGNMENT_CENTER, s.x)
	hud._bar(Vector2(s.x * 0.5 - 260, y + 18), 520, 14, float(st[1]) / float(st[2]), Color(0.75, 0.55, 1.0))
	hud._text("%sNível %d     maior combo: %d" % ["SUBIU DE NÍVEL!   " if r.up else "", st[0], r.combo], Vector2(0, y + 66), 26, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, s.x)
	if not r.new.is_empty():
		hud._text("NOVO: " + ", ".join(r.new), Vector2(0, y + 106), 26, Color(0.55, 1.0, 0.75), HORIZONTAL_ALIGNMENT_CENTER, s.x)
