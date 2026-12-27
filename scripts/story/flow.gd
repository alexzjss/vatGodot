extends Node

signal progress_changed
signal scene_requested(chapter: Dictionary, lines: Array[Dictionary])
signal party_requested(chapter: Dictionary, allowed: Array[StringName])

const Catalog := preload("res://scripts/story/catalog.gd")
const SAVE_PATH := "user://campanha.cfg"

var session: Node
var catalog: Catalog
var won: Array[StringName] = []
var ranks: Dictionary = {}
var save_path := SAVE_PATH
var waiting_for_scene := false
var _scene_done: Callable
var _selecting: Dictionary
var _skip_opening := false
var _from_world := false
var _save_trail: Callable
var _rank := -1


func configure(host: Node) -> void:
	session = host
	catalog = Catalog.new(host.read_data("data/chapters.json"), host.read_data("data/scenes.json"),
		host.read_data("data/story.json"))
	host.encounter_finished.connect(_finish_encounter)
	restore()


func restore() -> void:
	var save := ConfigFile.new()
	if save_path.is_empty() or save.load(save_path) != OK or save.get_value("campanha", "schema", 0) != 1:
		return
	won.assign(save.get_value("campanha", "vencidos", []))
	ranks = save.get_value("campanha", "notas", {})


func _save() -> void:
	if save_path.is_empty():
		return
	var save := ConfigFile.new()
	save.set_value("campanha", "schema", 1)
	save.set_value("campanha", "vencidos", won)
	save.set_value("campanha", "notas", ranks)
	if save.save(save_path) != OK:
		push_warning("Não foi possível gravar o progresso da campanha.")


func replay(id: StringName, when: StringName) -> bool:
	var c := catalog.chapter(id)
	if waiting_for_scene or not catalog.playable(c) or catalog.raw(c, when).is_empty():
		return false
	if when == &"depois" and not won.has(id):
		return false
	_tell(c, when)
	return true


func travel(c: Dictionary = {}) -> bool:
	if waiting_for_scene:
		return false
	session.open_story_world(catalog.destination(c))
	return true


func start_chapter(id: StringName, only := false, from_world := false) -> bool:
	var c := catalog.chapter(id)
	if waiting_for_scene or not _selecting.is_empty() or not catalog.playable(c):
		return false
	if c.has("abre"):
		if only:
			return travel(c)
		_tell(c, &"antes", travel.bind(c))
		return true
	_selecting = c
	_skip_opening = only
	_from_world = from_world
	var allowed: Array[StringName] = []
	allowed.assign(c.get("heroes", Catalog.HEROES))
	party_requested.emit(c, allowed)
	return true


func arrive(id: StringName) -> bool:
	if session.route != &"world" or session.world_destination.get("chapter", &"") != id or not catalog.chapter(id).has("foe"):
		return false
	return start_chapter(id, false, true)


func start_on_foot(id: StringName, save_trail: Callable) -> bool:
	if session.route != &"world" or not catalog.chapter(id).has("foe") or not start_chapter(id, false, true):
		return false
	_save_trail = save_trail
	return true


func walking_destination() -> Dictionary:
	var chosen := catalog.chapter(StringName(session.world_destination.get("chapter", "")))
	if chosen.has("foe") and StringName(chosen.id) not in won:
		return catalog.destination(chosen)
	return catalog.destination(catalog.next_pending(won))


func cancel_party() -> void:
	_selecting = {}
	_save_trail = Callable()


func confirm_party(party: Array) -> bool:
	if _selecting.is_empty() or party.is_empty() or party.size() > 3:
		return false
	var c := _selecting
	var allowed: Array = c.get("heroes", Catalog.HEROES)
	var picked: Array[StringName] = []
	for id: Variant in party:
		if not allowed.has(id) or picked.has(StringName(id)):
			return false
		picked.append(StringName(id))
	_selecting = {}
	var request := catalog.encounter(c, picked)
	request["return_to_world"] = _from_world
	var begin := _begin.bind(request, _save_trail)
	_save_trail = Callable()
	if _skip_opening:
		begin.call()
	else:
		_tell(c, &"antes", begin)
	return true


func _begin(request: Dictionary, save_trail := Callable()) -> void:
	_rank = -1
	if save_trail.is_valid():
		save_trail.call()
	session.start_encounter(request, &"world" if request.get("return_to_world", false) else &"story")


func retry() -> bool:
	if waiting_for_scene or session.encounter.get("mode") != &"campaign" or session.last_result == &"":
		return false
	_begin(session.encounter.duplicate(true))
	return true


func onwards() -> bool:
	if waiting_for_scene or session.encounter.get("mode") != &"campaign" or session.last_result == &"":
		return false
	if session.encounter.get("return_to_world", false):
		return travel(catalog.next_pending(won))
	if session.last_result != &"victory":
		return false
	var next := catalog.next_playable(session.encounter.chapter)
	if next.is_empty():
		return false
	return travel(next) if catalog.on_foot(next, won) else start_chapter(StringName(next.id))


func set_encounter_rank(rank: int) -> void:
	if session.route == &"combat" and session.encounter.get("mode") == &"campaign" and session.last_result == &"":
		_rank = clampi(rank, -1, Catalog.RANKS.size() - 1)


func _finish_encounter(result: StringName) -> void:
	if result != &"victory" or session.encounter.get("mode") != &"campaign":
		return
	var id: StringName = session.encounter.chapter
	if not won.has(id):
		won.append(id)
	if _rank > int(ranks.get(id, -1)):
		ranks[id] = _rank
	_save()
	progress_changed.emit()
	_tell(catalog.chapter(id), &"depois")


func _tell(c: Dictionary, when: StringName, done := Callable()) -> void:
	var lines := catalog.directed(c, when)
	if lines.is_empty():
		if done.is_valid():
			done.call()
		return
	waiting_for_scene = true
	_scene_done = done
	scene_requested.emit(c, lines)


func scene_closed() -> void:
	if not waiting_for_scene:
		return
	waiting_for_scene = false
	var done := _scene_done
	_scene_done = Callable()
	if done.is_valid():
		done.call()


func cancel_scene() -> void:
	waiting_for_scene = false
	_scene_done = Callable()


func play_encounter_scene(when: StringName, resume: Callable) -> bool:
	if waiting_for_scene or session.route != &"combat" or session.encounter.get("mode") != &"campaign" or session.last_result != &"":
		return false
	var c := catalog.chapter(session.encounter.chapter)
	if when == &"antes" or when == &"depois" or catalog.raw(c, when).is_empty():
		return false
	_tell(c, when, resume)
	return true
