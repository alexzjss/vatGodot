extends Node

const Style := preload("res://scripts/story/style.gd")
const Flow := preload("res://scripts/story/flow.gd")
const Board := preload("res://scenes/story/board.tscn")
const Dialogue := preload("res://scenes/story/dialogue.tscn")
const Prologue := preload("res://scripts/story/prologue.gd")

var flow: Flow
var arena_factory: Callable
var actor_factory: Callable
var party_factory: Callable
var encounter_factory: Callable
var world_factory: Callable
var atlas_factory: Callable
var _modal: CanvasLayer
var _result_view: CanvasLayer
var _shell: Node
var _picked: Array[StringName] = []


func configure(session: Node, shell: Node) -> void:
	_shell = shell
	flow = Flow.new()
	add_child(flow)
	flow.configure(session)
	flow.party_requested.connect(_party)
	flow.scene_requested.connect(_dialogue)
	session.story_destination_arrived.connect(flow.arrive)
	session.route_changed.connect(_route_changed)
	session.encounter_finished.connect(_result)


func scene_for(route: StringName) -> Node:
	match route:
		&"story":
			var board := Board.instantiate()
			board.flow = flow
			board.catalog = flow.catalog
			return board
		&"world":
			var d: Dictionary = flow.session.world_destination
			if world_factory.is_valid():
				return world_factory.call(d)
			var names := PackedStringArray()
			for code: StringName in d.places:
				names.append(String(flow.catalog.meta.get("locations", {}).get(code, code)))
			var c := flow.catalog.chapter(d.chapter)
			var destination: String = c.get("nome", "Nação da Natureza")
			if not names.is_empty() and not c.has("abre"):
				destination += "\n" + " · ".join(names)
			return _status("Mundo aberto", destination + "\nO mapa jogável depende do módulo de exploração.")
		&"atlas":
			if atlas_factory.is_valid():
				return atlas_factory.call()
			return _status("Mapa-múndi", "O mapa tático depende do módulo de exploração.")
		&"combat":
			var request: Dictionary = flow.session.encounter
			if request.get("mode") == &"campaign":
				if encounter_factory.is_valid():
					return encounter_factory.call(request)
				var c := flow.catalog.chapter(request.chapter)
				return _status(c.nome, "Encontro %s · %s\nO combate deste capítulo depende do módulo de missões." %
					[request.boss, request.arena])
	return null


func _route_changed(_route: StringName) -> void:
	if _result_view != null:
		_result_view.queue_free()
		_result_view = null
	if _modal != null:
		_modal.queue_free()
		_modal = null
		flow.cancel_party()
		flow.cancel_scene()


func _dialogue(chapter: Dictionary, lines: Array[Dictionary]) -> void:
	var view := Dialogue.instantiate()
	view.catalog = flow.catalog
	view.chapter = chapter
	view.lines = lines
	view.actor_factory = actor_factory
	view.arena_factory = arena_factory
	view.closed.connect(_close_dialogue)
	_suspend(true)
	_modal = view
	add_child(view)


func play_prologue_opening(resume: Callable) -> bool:
	if _modal != null:
		return false
	var view := Prologue.new()
	_suspend(true)
	_modal = view
	add_child(view)
	view.closed.connect(func() -> void:
		_modal = null
		_suspend(false)
		resume.call())
	return true


func _close_dialogue() -> void:
	_modal = null
	_suspend(false)
	flow.scene_closed()
	if flow.session.route == &"combat" and flow.session.last_result != &"":
		_result_actions()


func _party(chapter: Dictionary, allowed: Array[StringName]) -> void:
	if party_factory.is_valid():
		party_factory.call(chapter, allowed, flow.confirm_party, flow.cancel_party)
		return
	_picked = []
	var view := CanvasLayer.new()
	view.layer = 45
	view.process_mode = Node.PROCESS_MODE_ALWAYS
	var page := _page(view, "Capítulo %s · %s" % [chapter.cod, chapter.nome],
		"Escolha a equipe. O primeiro escolhido luta primeiro.")
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 16)
	page.add_child(row)
	var go := Style.button("Continuar", _accept_party)
	go.disabled = true
	for id: StringName in allowed:
		var name: String = flow.catalog.actor(id).get("name", String(id))
		var choice := Style.button(name, func() -> void: pass)
		choice.toggle_mode = true
		var picture := Style.texture("fighters/%s/face.webp" % id)
		choice.icon = picture
		choice.expand_icon = true
		choice.custom_minimum_size = Vector2(240, 90)
		choice.toggled.connect(_choose_party.bind(id, go, row))
		row.add_child(choice)
	page.add_child(go)
	page.add_child(Style.button("Voltar", _cancel_party))
	_suspend(true)
	_modal = view
	add_child(view)
	row.get_child(0).grab_focus()


func _choose_party(chosen: bool, id: StringName, go: Button, row: HBoxContainer) -> void:
	if chosen:
		_picked.append(id)
	else:
		_picked.erase(id)
	go.disabled = _picked.is_empty()
	for i in row.get_child_count():
		var button: Button = row.get_child(i)
		button.disabled = not button.button_pressed and _picked.size() >= 3


func _accept_party() -> void:
	if _picked.is_empty():
		return
	_close_party()
	flow.confirm_party(_picked)


func _cancel_party() -> void:
	flow.cancel_party()
	_close_party()


func _close_party() -> void:
	_modal.queue_free()
	_modal = null
	_suspend(false)


func _suspend(on: bool) -> void:
	var active: Node = _shell.active
	if is_instance_valid(active):
		if on:
			active.set_meta(&"story_process", active.process_mode)
			active.process_mode = Node.PROCESS_MODE_DISABLED
		elif active.has_meta(&"story_process"):
			active.process_mode = active.get_meta(&"story_process")
			active.remove_meta(&"story_process")


func _result(_result_id: StringName) -> void:
	if flow.session.encounter.get("mode") == &"campaign" and not flow.waiting_for_scene:
		_result_actions()


func _result_actions() -> void:
	var session := flow.session
	if _result_view != null or session.encounter.get("mode") != &"campaign" or session.last_result == &"":
		return
	var c := flow.catalog.chapter(session.encounter.chapter)
	var won: bool = session.last_result == &"victory"
	var view := CanvasLayer.new()
	view.layer = 44
	var row := HBoxContainer.new()
	add_child(view)
	view.add_child(row)
	Style.place(row, .05, .89, .95, .955)
	row.add_theme_constant_override(&"separation", 16)
	var next := flow.catalog.next_playable(StringName(c.id))
	var back: bool = session.encounter.get("return_to_world", false)
	if back or (won and not next.is_empty()):
		var label := "Próximo capítulo"
		if back or flow.catalog.on_foot(next, flow.won):
			label = "Seguir a pé pelo mundo" if won else "Voltar ao mundo"
		row.add_child(Style.button(label, flow.onwards))
	row.add_child(Style.button("Lutar de novo" if won else "Tentar de novo", flow.retry))
	row.add_child(Style.button("Capítulos", session.show_story))
	_result_view = view


func _status(title: String, text: String) -> CanvasLayer:
	var view := CanvasLayer.new()
	var page := _page(view, title, text)
	page.add_child(Style.button("Capítulos", flow.session.show_story))
	page.get_child(-1).ready.connect(page.get_child(-1).grab_focus)
	return view


func _page(view: CanvasLayer, title: String, text: String) -> VBoxContainer:
	var dark := ColorRect.new()
	dark.color = Color("#160f18")
	view.add_child(dark)
	dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var page := VBoxContainer.new()
	page.add_theme_constant_override(&"separation", 18)
	dark.add_child(page)
	Style.place(page, .16, .25, .84, .83)
	page.add_child(Style.label(title, &"title", 58))
	var copy := Style.label(text, &"words", 37)
	copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(copy)
	return page
