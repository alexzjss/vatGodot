class_name Screens
extends Object
# As telas do menu: herói, equipamento, árvore de habilidades e atributos. Usa a página e os botões
# do Menu.

static func hub(m: Menu, id := "") -> void:
	if id == "":
		id = m.heroes[m.hero]
	m._page("EQUIPE")
	var st := Progress.standing()
	var D := Progress.data()
	var head := "Nível %d   (%d/%d)\nAlmas %d   Pontos %d" % [st[0], st[1], st[2], D.souls, D.pts]
	var l: Label = m._label(m.box, 26, Color(1.0, 0.86, 0.55))
	l.text = head
	m._button("Herói: %s" % id.capitalize(), func(): hub(m, Catalog.HEROES[(Catalog.HEROES.find(id) + 1) % 3]), "Aperte para trocar de herói.")
	m._button("Equipamento", equipment.bind(m, id), "Habilidades, supremo, arma e acessórios.")
	m._button("Árvore de habilidades", tree.bind(m, id), "Gaste os pontos ganhos nas lutas.")
	m._button("Atributos", attributes.bind(m, id), "Gaste almas em força, vigor, agilidade e espírito.")
	m._button("Forja e relíquias", forge.bind(m, id), "Melhore as armas com o que os chefes deixam.")
	m._button("Voltar", m.main_menu)

const ROWS := [["skills", 0, "Habilidade 1", "Q / RB"], ["skills", 1, "Habilidade 2", "F / LT"], ["skills", 2, "Habilidade 3", "G / RT"],
	["ult", 0, "Supremo", "V / ▼"], ["weapon", 0, "Arma", ""], ["outfit", 0, "Traje", ""], ["acc", 0, "Acessório 1", "H / ▲"], ["acc", 1, "Acessório 2", "H / ▲"], ["acc", 2, "Acessório 3", "H / ▲"]]

static func equipment(m: Menu, id: String, focus := 0) -> void:
	m._page("EQUIPAR %s" % id.to_upper())
	var buttons: Array = []
	for i in ROWS.size():
		var r: Array = ROWS[i]
		var k := Progress.equipped(id, r[0], r[1])
		var shut: bool = r[0] == "skills" and r[1] >= Progress.slots(id)
		var name_: String = "abre na árvore" if shut else "vazio" if k == "" else str(Catalog.item(k).name)
		if r[0] == "weapon" and Progress.plus(k) > 0:
			name_ += " +%d" % Progress.plus(k)
		var hint := "Terceira Arte, na árvore de habilidades." if shut else str(Catalog.item(k).get("text", "Nada neste espaço."))
		if r[3] != "":
			hint += "\nBotão: " + r[3]
		buttons.append(m._button("%s:  %s" % [r[2], name_], choose.bind(m, id, i), hint, not shut))
	m._button("Voltar", hub.bind(m, id))
	if focus < buttons.size() and not buttons[focus].disabled:
		buttons[focus].grab_focus()

static func choose(m: Menu, id: String, row: int) -> void:
	var r: Array = ROWS[row]
	var kind: String = r[0]
	m._page(str(r[2]).to_upper())
	var now := Progress.equipped(id, kind, r[1])
	var list: Array = Catalog.choices(id, kind)
	list.sort_custom(func(a, b): return int(Catalog.item(a).lv) < int(Catalog.item(b).lv))
	if kind in ["skills", "acc"]:
		list.append("")
	for k: String in list:
		var d: Dictionary = Catalog.item(k)
		var open := k == "" or Progress.unlocked(k)
		var text: String = "Nada" if k == "" else str(d.name)
		if not open:
			text += "   (faça na forja)" if d.has("forge") else "   (nível %d)" % d.lv
		elif k != "" and k == now:
			text = "◆ " + text
		var b: Button = m._button(text, func():
			Progress.equip(id, kind, r[1], k)
			equipment(m, id, row), _about(kind, d), open)
		if k == now:
			b.grab_focus()
	m._button("Voltar", equipment.bind(m, id, row))

static func _about(kind: String, d: Dictionary) -> String:
	if d.is_empty():
		return "Deixa o espaço vazio."
	var t := str(d.text)
	match kind:
		"skills":
			t += "\nAura %d   Recarga %d s" % [d.cost, d.cool]
		"ult":
			t += "\nAura cheia   Dano %d" % d.dmg
		"weapon":
			t += "\nDano %s   Pesado %d   Velocidade %.2f   Alcance %.1f   Guarda %.2f" % ["/".join(d.light.map(func(v): return str(v))), d.heavy, d.rate, d.range, d.post]
		"acc":
			if d.get("tool", false):
				t += "\nFerramenta (H / ▲)   Recarga %.0f s" % d.cool
	return t

## the nodes laid out in their branches, with the lines that tie them
class Web extends Control:
	var id := ""
	var spots := {}
	func _draw() -> void:
		for k: String in spots:
			for q: String in Catalog.TREE[k].get("need", []):
				var lit := Progress.knows(id, q)
				var a: Vector2 = spots[q] + Vector2(150, 74)
				var b: Vector2 = spots[k] + Vector2(150, 0)
				draw_polyline(PackedVector2Array([a, Vector2(a.x, (a.y + b.y) * 0.5), Vector2(b.x, (a.y + b.y) * 0.5), b]), Color(1.0, 0.8, 0.4) if lit else Color(0.4, 0.34, 0.55), 4.0)

static func tree(m: Menu, id: String, focus := "") -> void:
	m._page("ÁRVORE: %s" % id.to_upper())
	var l: Label = m._label(m.box, 26, Color(1.0, 0.86, 0.55))
	l.text = "Pontos: %d" % Progress.data().pts
	var web := Web.new()
	web.id = id
	m.box.add_child(web)
	# two branches side by side: the column number says which
	var cols := {}
	var deepest := 0.0
	for k: String in Catalog.nodes(id):
		var n: Dictionary = Catalog.TREE[k]
		var at := Vector2((int(n.col) % 2) * 322.0, (int(n.col) / 2) * 372.0 + int(n.row) * 116.0)
		deepest = maxf(deepest, at.y)
		web.spots[k] = at
		var why := Progress.closed(id, k)
		var known := Progress.knows(id, k)
		var b := Button.new()
		b.position = at
		b.size = Vector2(300, 74)
		b.text = "%s%s\n%s" % ["◆ " if known else "", n.name, "aprendido" if known else "%d ponto(s)" % n.cost]
		b.add_theme_font_size_override("font_size", 22)
		b.modulate = Color(1.0, 0.85, 0.45) if known else Color.WHITE if why == "" else Color(0.62, 0.58, 0.72)
		var hint := str(n.text) + ("" if why in ["", "Aprendido"] else "\n" + why + ".")
		b.focus_entered.connect(func():
			m.info.text = hint
			Snd.play("ui", 0.4, 0.0))
		b.mouse_entered.connect(b.grab_focus)
		b.pressed.connect(func():
			if Progress.learn(id, k):
				Snd.play("ultimate", 0.6, 0.0)
				tree(m, id, k)
			else:
				Snd.play("guard", 0.5, 0.0))
		web.add_child(b)
		if k == focus or (focus == "" and web.get_child_count() == 1):
			b.grab_focus.call_deferred()
	web.custom_minimum_size = Vector2(640, deepest + 90)
	m._button("Voltar", hub.bind(m, id))

static func attributes(m: Menu, id: String, focus := 0) -> void:
	m._page("ATRIBUTOS: %s" % id.to_upper())
	var l: Label = m._label(m.box, 26, Color(1.0, 0.86, 0.55))
	l.text = "Almas: %d     Próximo ponto: %d" % [Progress.data().souls, Progress.price(id)]
	var i := 0
	for k: String in Catalog.ATTR:
		var a: Dictionary = Catalog.ATTR[k]
		var n := Progress.attr(id, k)
		var at := i
		var b: Button = m._button("%s   %d" % [a.name, n], func():
			if not Progress.raise(id, k):
				Snd.play("guard", 0.5, 0.0)
			attributes(m, id, at), a.text)
		if i == focus:
			b.grab_focus()
		i += 1
	m._button("Voltar", hub.bind(m, id))

static func _cost(c: Dictionary) -> String:
	var out: Array = []
	for k: String in c:
		out.append("%d %s (%d)" % [c[k], "almas" if k == "almas" else Catalog.MATS[k], Progress.data().souls if k == "almas" else Progress.data().mats[k]])
	return ", ".join(out)

static func forge(m: Menu, id: String, focus := "") -> void:
	m._page("FORJA: %s" % id.to_upper())
	var D := Progress.data()
	var l: Label = m._label(m.box, 22, Color(1.0, 0.86, 0.55))
	l.text = "Almas %d\n%s\nRelíquias: %d (+%d%% de vida)" % [D.souls, "   ".join(Catalog.MATS.keys().map(func(k): return "%s %d" % [Catalog.MATS[k], D.mats[k]])), D.relics.size(), D.relics.size() * 6]
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size.x = 640
	var add := func(key: String, text: String, hint: String, enabled: bool, act: Callable) -> void:
		var b: Button = m._button(text, func():
			if act.call():
				Snd.play("ultimate", 0.6, 0.0)
			else:
				Snd.play("guard", 0.5, 0.0)
			forge(m, id, key), hint, enabled)
		if key == focus and enabled:
			b.grab_focus()
	for k: String in Catalog.choices(id, "weapon"):
		var w: Dictionary = Catalog.WEAPONS[k]
		if w.has("forge") and k not in D.made:
			add.call(k, "Fazer: %s" % w.name, "%s\nCusta %s" % [w.text, _cost(w.forge)], true, Progress.make.bind(k))
		elif Progress.unlocked(k):
			var n := Progress.plus(k)
			var full := n >= Catalog.TEMPER.size()
			add.call(k, "%s +%d%s" % [w.name, n, "  (máximo)" if full else ""], "Já no limite." if full else "Têmpera +%d: mais 8%% de dano.\nCusta %s" % [n + 1, _cost(Catalog.TEMPER[n])], not full, Progress.temper.bind(k))
	for k: String in Catalog.MATS:
		add.call(k, "Comprar: %s" % Catalog.MATS[k], "%d almas" % Catalog.MAT_PRICE[k], true, Progress.buy_mat.bind(k))
	for n: String in Catalog.WARES:
		var has: bool = n in D.relics
		add.call(n, "Relíquia: %s%s" % [n, "  (sua)" if has else ""], "%d almas. Mais 6%% de vida aos três." % Catalog.WARES[n], not has, Progress.buy_relic.bind(n))
	if not D.relics.is_empty():
		var r: Label = m._label(m.box, 20, Color(0.75, 1.0, 0.85))
		r.text = "Guardadas: " + ", ".join(D.relics)
		r.autowrap_mode = TextServer.AUTOWRAP_WORD
		r.custom_minimum_size.x = 640
	m._button("Voltar", hub.bind(m, id))
