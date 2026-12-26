extends Node

signal route_changed(route: StringName)
signal encounter_finished(result: StringName)
signal encounter_shifted(descriptor: Dictionary)
signal story_destination_changed(destination: Dictionary)
signal story_destination_arrived(chapter: StringName)

const ASSETS := "res://assets/generated/"
const Controls := preload("res://scripts/core/controls.gd")
const Catalog := preload("res://scripts/combat/bosses/boss_catalog.gd")
const Registry := preload("res://scripts/tasks/task_registry.gd")
const Task := preload("res://scripts/tasks/task_base.gd")
const Shift := preload("res://scripts/tasks/encounter_shift.gd")
const DEFAULT_DUEL := {"mode": &"duel", "party": [&"shinkai"], "boss": &"cronos", "arena": &"courtyard"}

var route: StringName = &"title"
var return_route: StringName = &"menu"
var encounter := {}
var world_state := {}
var last_result: StringName
var data: Dictionary = {}
var boss_catalog := Catalog.new()
var task_registry: Registry
var world_destination := {}


func _ready() -> void:
	Controls.install()


func read_data(path: String) -> Dictionary:
	if not data.has(path):
		var value: Variant = JSON.parse_string(FileAccess.get_file_as_string(ASSETS + path))
		if value is Dictionary:
			data[path] = value
		else:
			push_error("Dados ausentes ou inválidos: " + path)
			return {}
	return data[path]


func show_menu() -> void:
	encounter = {}
	_change_route(&"menu")


func show_title() -> void:
	_change_route(&"title")


func start_world() -> void:
	encounter = {}
	world_state = {}
	last_result = &""
	return_route = &"world"
	_change_route(&"world")


func start_duel(input: Variant = {}) -> bool:
	return start_encounter({"party": input} if input is Array else input, &"menu")


func start_encounter(descriptor: Dictionary, back: StringName = &"") -> bool:
	var next := DEFAULT_DUEL.merged(descriptor, true)
	if descriptor.has("boss") and not descriptor.has("arena") and _load_catalog():
		var entry := boss_catalog.boss(StringName(next.boss))
		var arena: Variant = entry.get("arena")
		if arena is String or arena is StringName:
			next.arena = arena
	if not _validate_encounter(next):
		return false
	return_route = back if back != &"" else (&"world" if route == &"world" else &"menu")
	encounter = next
	last_result = &""
	if route == &"combat":
		route_changed.emit(route)
	else:
		_change_route(&"combat")
	return true


func create_task(descriptor: Dictionary) -> Task:
	if task_registry == null:
		task_registry = Registry.new()
	return task_registry.create_for_boss(StringName(descriptor.boss), descriptor)


func shift_encounter(leg: Dictionary, live: Dictionary) -> bool:
	if route != &"combat" or last_result != &"" or leg.is_empty() or float(live.get("player", {}).get("hp", 0.0)) <= 0.0:
		return false
	var current := encounter.merged(live, true)
	var next := Shift.new().shift(current, leg)
	if next.is_empty():
		return false
	var player: Dictionary = next.player
	var phase: int = next.phase
	next.erase("task")
	next.merge(next.leg, true)
	next.at = phase
	next.player = player
	if not _validate_encounter(next):
		return false
	encounter = next
	encounter_shifted.emit(encounter.duplicate(true))
	return true


func _load_catalog() -> bool:
	return not boss_catalog.ids().is_empty() or boss_catalog.load_data()


func _validate_encounter(descriptor: Dictionary) -> bool:
	descriptor.boss = StringName(descriptor.boss)
	descriptor.arena = StringName(descriptor.arena)
	descriptor.mode = StringName(descriptor.mode)
	var at := int(descriptor.get("at", 0))
	if descriptor.arena == &"" or not _load_catalog() or boss_catalog.phase(descriptor.boss, at).is_empty():
		return false
	if descriptor.has("task"):
		if task_registry == null:
			task_registry = Registry.new()
		descriptor.task = task_registry.task_id(descriptor.task)
		return descriptor.task != &"" and create_task(descriptor) != null
	return true


func start_trio_duel() -> void:
	start_duel([&"shinkai", &"thomas", &"mikhail"])


func retry_encounter() -> void:
	if route == &"combat" and last_result == &"defeat":
		last_result = &""
		route_changed.emit(route)


func show_story() -> void:
	encounter = {}
	_change_route(&"story")


func show_story_atlas() -> void:
	_change_route(&"atlas")


func open_story_world(destination: Dictionary) -> void:
	encounter = {}
	world_destination = destination.duplicate(true)
	_change_route(&"world")
	story_destination_changed.emit(world_destination)


func arrive_story_destination(chapter: StringName) -> void:
	if route == &"world":
		story_destination_arrived.emit(chapter)


func start_campaign_encounter(request: Dictionary) -> void:
	encounter = request.duplicate(true)
	last_result = &""
	if route == &"combat":
		route_changed.emit(route)
	else:
		_change_route(&"combat")


func finish_encounter(result: StringName) -> void:
	if route != &"combat" or last_result != &"":
		return
	last_result = result
	encounter_finished.emit(result)


func return_after_encounter() -> void:
	if route != &"combat":
		return
	encounter = {}
	_change_route(return_route)


func _change_route(next: StringName) -> void:
	if route != next:
		route = next
		route_changed.emit(route)
