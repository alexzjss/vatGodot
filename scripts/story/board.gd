extends CanvasLayer

const Style := preload("res://scripts/story/style.gd")
const Ink := preload("res://scripts/story/ink.gd")
const WIDE := {&"scene": 58.0, &"fight": 150.0, &"wild": 150.0, &"soon": 96.0}
const SCALE := 1.48
const HEIGHT := 465.0
const LABELS := {&"fight": "Batalha", &"wild": "Terreno aberto", &"soon": "Em produção"}

var flow
var catalog
var act := -1
var nodes: Array[Dictionary]
var links: Array
var _labels: Array
var _board: Control
var _scroll: ScrollContainer
var _art: TextureRect
var _acts: HBoxContainer
var _header: Label
var _progress: Label
var _page: HBoxContainer
var _detail: VBoxContainer
var _detail_image: TextureRect
var _footnote: Label
var _selected: Dictionary
var _question: HBoxContainer


func _ready() -> void:
	var root := ColorRect.new()
	root.color = Color("#170f19")
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_art = TextureRect.new()
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art.modulate = Color(.23, .19, .23, .55)
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_art)
	_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_header = Style.label("", &"title", 53)
	root.add_child(_header)
	Style.place(_header, .05, .14, .87, .24)
	_progress = Style.label("", &"label", 30)
	root.add_child(_progress)
	Style.place(_progress, .05, .035, .25, .1)
	_acts = HBoxContainer.new()
	_acts.add_theme_constant_override(&"separation", 6)
	root.add_child(_acts)
	Style.place(_acts, .28, .035, .62, .107)
	var exits := HBoxContainer.new()
	exits.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(exits)
	Style.place(exits, .68, .035, .95, .107)
	exits.add_child(Style.button("Mapa-múndi", flow.session.show_story_atlas))
	exits.add_child(Style.button("Explorar a Natureza", flow.travel))
	exits.add_child(Style.button("Voltar", flow.session.show_menu))

	_scroll = ScrollContainer.new()
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	root.add_child(_scroll)
	Style.place(_scroll, .045, .245, .955, .704)
	_scroll.gui_input.connect(_scroll_input)
	_board = Control.new()
	_board.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(_board)

	_page = HBoxContainer.new()
	_page.add_theme_constant_override(&"separation", 24)
	root.add_child(_page)
	Style.place(_page, .07, .735, .93, .925)
	_detail_image = TextureRect.new()
	_detail_image.custom_minimum_size = Vector2(165, 135)
	_detail_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_page.add_child(_detail_image)
	_detail = VBoxContainer.new()
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page.add_child(_detail)
	_footnote = Style.label("", &"label", 26)
	root.add_child(_footnote)
	Style.place(_footnote, .07, .943, .93, .99)
	flow.progress_changed.connect(_refresh)
	var pending: Dictionary = catalog.next_pending(flow.won, true)
	show_act(int(pending.get("ato", 0)))


func _scroll_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.is_pressed():
		if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_scroll.scroll_horizontal += -108 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 108
			_scroll.accept_event()


func _refresh() -> void:
	if is_inside_tree():
		show_act(act)


func _counts(id := -1) -> Vector2i:
	var count := Vector2i.ZERO
	for c: Dictionary in catalog.chapters:
		if c.has("foe") and (id < 0 or int(c.ato) == id):
			count.y += 1
			if flow.won.has(StringName(c.id)):
				count.x += 1
	return count


func show_act(id: int, edge := 0) -> void:
	if id < 0 or id >= catalog.acts.size():
		return
	act = id
	_close_question()
	_footnote.text = ""
	var progress := _counts()
	_progress.text = "%s%%   ·   %s de %s batalhas" % [roundi(100.0 * progress.x / maxi(1, progress.y)), progress.x, progress.y]
	_clear(_acts)
	for a: Dictionary in catalog.acts:
		var n := int(a.id)
		var p := _counts(n)
		var tab := Style.button("P" if n == 0 else str(n), show_act.bind(n), 28)
		tab.tooltip_text = "%s · %s/%s" % [a.nome, p.x, p.y]
		tab.custom_minimum_size.x = 56
		if n == id:
			tab.add_theme_color_override(&"font_color", Color("#efab78"))
		_acts.add_child(tab)
		var bar := ProgressBar.new()
		tab.add_child(bar)
		Style.place(bar, .06, .91, .94, .96)
		bar.show_percentage = false
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.max_value = maxi(1, p.y)
		bar.value = p.x
	var a: Dictionary = catalog.acts[id]
	var act_count := _counts(id)
	_header.text = "%s  ·  %s%s" % ["Ato %s" % id if id else "Antes de tudo", a.nome,
		"    %s/%s" % [act_count.x, act_count.y] if act_count.y else ""]
	var chapters: Array = catalog.chapters.filter(func(c: Dictionary) -> bool: return int(c.ato) == id)
	_draw_board(chapters)
	if not nodes.is_empty():
		var choice := 0
		if edge:
			choice = nodes.size() - 1 if edge < 0 else 0
		else:
			var pending: Dictionary = catalog.next_pending(flow.won, true)
			for i in nodes.size():
				if nodes[i].kind == &"fight" and (nodes[choice].kind == &"scene" or nodes[i].chapter == pending):
					choice = i
					if nodes[i].chapter == pending:
						break
		var button: Button = nodes[choice].control
		button.grab_focus()
		_reveal_act_focus(button)


func _reveal_act_focus(button: Button) -> void:
	await get_tree().process_frame
	if is_instance_valid(button) and button.is_inside_tree() and button.has_focus():
		_scroll.ensure_control_visible(button)


func _clear(control: Node) -> void:
	for child in control.get_children():
		control.remove_child(child)
		child.queue_free()


func _layout(c: Dictionary, at: float, lane: float, previous: Array) -> Dictionary:
	var run: Array[Dictionary] = catalog.pieces(c, flow.won)
	for p: Dictionary in run:
		var width: float = WIDE[p.kind] * SCALE
		p["at"] = Vector2(at + width / 2, HEIGHT * lane)
		p["width"] = width
		p["i"] = nodes.size()
		at += width + 26 * SCALE
		nodes.append(p)
		for tail: Dictionary in previous:
			links.append([tail, p])
		previous = [p]
	var middle: Dictionary = run[0]
	for p: Dictionary in run:
		if p.kind != &"scene":
			middle = p
			break
	_labels.append({"chapter": c, "at": middle.at + Vector2(0, (38 if middle.kind == &"soon" else 56) * SCALE)})
	return {"last": run.back(), "end": at + (62 - 26) * SCALE}


func _draw_board(chapters: Array) -> void:
	_clear(_board)
	nodes = []
	links = []
	_labels = []
	var x := 40 * SCALE
	var tail: Array = []
	var turn := 0
	var i := 0
	while i < chapters.size():
		var c: Dictionary = chapters[i]
		if c.get("from", {}).has("hunt"):
			var hunts: Array[Dictionary] = []
			while i < chapters.size() and chapters[i].get("from", {}).has("hunt"):
				hunts.append(chapters[i])
				i += 1
			var half := ceili(hunts.size() / 2.0)
			var ends: Array[Dictionary] = []
			for lane in 2:
				var position_x := x + 30 * SCALE
				var previous := tail
				for hunt: Dictionary in hunts.slice(lane * half, (lane + 1) * half):
					var placed := _layout(hunt, position_x, .2 if lane == 0 else .66, previous)
					position_x = placed.end
					previous = [placed.last]
				ends.append({"last": previous, "x": position_x})
			tail = ends[0].last + ends[1].last
			x = maxf(ends[0].x, ends[1].x) + 30 * SCALE
		else:
			var placed := _layout(c, x, .36 if turn % 2 == 0 else .60, tail)
			tail = [placed.last]
			x = placed.end
			turn += 1
			i += 1
	var span := x - (62 - 40) * SCALE
	var shift := maxf(0, (_scroll.size.x - span) / 2)
	_board.custom_minimum_size = Vector2(maxf(span, _scroll.size.x), HEIGHT)
	var ink := Ink.new()
	ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.add_child(ink)
	for l: Array in links:
		var left: Dictionary = l[0]
		var right: Dictionary = l[1]
		ink.links.append([left.at + Vector2(shift, 0), right.at + Vector2(shift, 0),
			flow.won.has(StringName(left.chapter.id)) and flow.won.has(StringName(right.chapter.id))])
	for p: Dictionary in nodes:
		var c: Dictionary = p.chapter
		var won: bool = flow.won.has(StringName(c.id))
		var rank := int(flow.ranks.get(StringName(c.id), -1))
		var face := "◆" if p.kind == &"scene" else "···" if p.kind == &"soon" else ("Rumo" if p.kind == &"wild" else "⚔")
		if p.get("locked", false):
			face = "×"
		elif won and p.kind == &"fight":
			face = "✓" if rank == -1 else catalog.RANKS[rank][0]
		var button := Style.button(face, _press.bind(p), 29)
		button.tooltip_text = c.nome + " · " + _kind(p)
		var height := (60 if p.kind == &"scene" else 106) * SCALE
		button.position = p.at + Vector2(shift - p.width / 2, -height / 2)
		button.size = Vector2(p.width, height)
		p["control"] = button
		_board.add_child(button)
		var icon := Style.texture(catalog.icon(c)) if p.kind in [&"fight", &"wild"] else null
		if icon != null:
			var picture := TextureRect.new()
			picture.texture = icon
			picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
			button.add_child(picture)
			Style.place(picture, .045, .045, .955, .78)
			button.add_theme_constant_override(&"outline_size", 5)
			button.text = "\n\n\n" + face
		button.focus_entered.connect(_info.bind(p))
		button.mouse_entered.connect(_info.bind(p))
		button.gui_input.connect(_piece_input.bind(p))
	for l: Dictionary in _labels:
		var title := Style.label("%s   %s" % [l.chapter.cod, l.chapter.nome], &"label", 24)
		title.size = Vector2(410, 40)
		title.position = l.at + Vector2(shift - 205, 0)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_board.add_child(title)


func _kind(p: Dictionary) -> String:
	if p.kind == &"scene":
		return "Cena de abertura" if p.when == &"antes" else "Cena final"
	return LABELS[p.kind]


func _info(p: Dictionary) -> void:
	if _question != null:
		return
	_selected = p
	_footnote.text = ""
	var c: Dictionary = p.chapter
	_art.texture = Style.texture(catalog.art(c))
	_detail_image.texture = Style.texture(catalog.icon(c))
	_clear(_detail)
	var what := _kind(p)
	if p.get("locked", false):
		what = "Vença a batalha para rever"
	elif p.kind == &"fight" and catalog.on_foot(c, flow.won):
		what = "A pé, pelo mundo aberto"
	_detail.add_child(Style.label("Capítulo %s   ·   %s" % [c.cod, what], &"label", 27))
	_detail.add_child(Style.label(c.nome, &"title", 44))
	var summary := Style.label(c.texto, &"words", 32)
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_child(summary)
	if p.kind == &"fight" and flow.won.has(StringName(c.id)):
		var rank := int(flow.ranks.get(StringName(c.id), -1))
		_footnote.text = "✓ Vencido" if rank < 0 else "Melhor nota: %s — %s" % catalog.RANKS[rank]


func _press(p: Dictionary) -> void:
	if _question != null:
		return
	_info(p)
	var c: Dictionary = p.chapter
	var id := StringName(c.id)
	match p.kind:
		&"soon":
			_footnote.text = c.nome + ": em produção"
		&"scene":
			if not flow.replay(id, p.when):
				_footnote.text = "Vença a batalha deste capítulo para ver o que vem depois"
		&"fight", &"wild":
			if p.kind == &"fight" and catalog.on_foot(c, flow.won):
				flow.travel(c)
			elif not catalog.raw(c, &"antes").is_empty():
				_question = HBoxContainer.new()
				_detail.add_child(_question)
				var full := Style.button("Capítulo inteiro", _choose.bind(id, false))
				_question.add_child(full)
				_question.add_child(Style.button("Só explorar" if p.kind == &"wild" else "Só a batalha", _choose.bind(id, true)))
				full.grab_focus()
			else:
				flow.start_chapter(id)


func _choose(id: StringName, only: bool) -> void:
	_close_question()
	flow.start_chapter(id, only)


func _close_question() -> bool:
	if _question == null:
		return false
	_question.get_parent().remove_child(_question)
	_question.queue_free()
	_question = null
	return true


func _piece_input(event: InputEvent, p: Dictionary) -> void:
	var target: Dictionary = {}
	if event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_left"):
		var direction := 1 if event.is_action_pressed(&"ui_right") else -1
		var i: int = p.i + direction
		if i >= 0 and i < nodes.size():
			target = nodes[i]
		else:
			show_act(act + direction, direction)
	elif event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_down"):
		var direction := 1 if event.is_action_pressed(&"ui_down") else -1
		var best := .8 * HEIGHT
		for other: Dictionary in nodes:
			var diff: Vector2 = other.at - p.at
			if diff.y * direction > .3 * HEIGHT and absf(diff.x) < best:
				best = absf(diff.x)
				target = other
		if target.is_empty() and direction < 0:
			_acts.get_child(act).grab_focus()
	else:
		return
	if not target.is_empty():
		target.control.grab_focus()
	get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		if _close_question():
			_selected.control.grab_focus()
		else:
			flow.session.show_menu()
		get_viewport().set_input_as_handled()
	elif event.is_pressed() and not event.is_echo() and (
		(event is InputEventKey and event.keycode == KEY_Q)
		or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_RIGHT_SHOULDER)):
		show_act((act + 1) % catalog.acts.size())
		get_viewport().set_input_as_handled()
