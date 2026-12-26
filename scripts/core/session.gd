extends Node

signal route_changed(route: StringName)
signal encounter_finished(result: StringName)

const ASSETS := "res://assets/generated/"
const Controls := preload("res://scripts/core/controls.gd")

var route: StringName = &"title"
var encounter := {}
var last_result: StringName
var data: Dictionary = {}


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


func start_duel() -> void:
	encounter = {"mode": &"duel", "party": [&"shinkai"], "boss": &"cronos", "arena": &"courtyard"}
	last_result = &""
	_change_route(&"combat")


func retry_encounter() -> void:
	if route == &"combat" and last_result == &"defeat":
		last_result = &""
		route_changed.emit(route)


func finish_encounter(result: StringName) -> void:
	if route != &"combat" or last_result != &"":
		return
	last_result = result
	encounter_finished.emit(result)


func _change_route(next: StringName) -> void:
	if route != next:
		route = next
		route_changed.emit(route)
