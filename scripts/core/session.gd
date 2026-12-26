extends Node

signal route_changed(route: StringName)
signal encounter_finished(result: StringName)
signal story_destination_changed(destination: Dictionary)
signal story_destination_arrived(chapter: StringName)

const ASSETS := "res://assets/generated/"
const Controls := preload("res://scripts/core/controls.gd")

var route: StringName = &"title"
var encounter := {}
var last_result: StringName
var data: Dictionary = {}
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


func start_duel() -> void:
	encounter = {"mode": &"duel", "party": [&"shinkai"], "boss": &"cronos", "arena": &"courtyard"}
	last_result = &""
	_change_route(&"combat")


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


func _change_route(next: StringName) -> void:
	if route != next:
		route = next
		route_changed.emit(route)
