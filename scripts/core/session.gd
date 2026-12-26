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


func start_duel(party: Array = [&"shinkai"]) -> void:
	encounter = {"mode": &"duel", "party": party.duplicate(), "boss": &"cronos", "arena": &"courtyard"}
	last_result = &""
	_change_route(&"combat")


func start_trio_duel() -> void:
	start_duel([&"shinkai", &"thomas", &"mikhail"])


func finish_encounter(result: StringName) -> void:
	if route != &"combat" or last_result != &"":
		return
	last_result = result
	encounter_finished.emit(result)


func _change_route(next: StringName) -> void:
	if route != next:
		route = next
		route_changed.emit(route)
