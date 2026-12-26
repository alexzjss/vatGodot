extends Node

signal route_changed(route: StringName)
signal encounter_finished(result: StringName)

const ASSETS := "res://assets/generated/"
const Controls := preload("res://scripts/core/controls.gd")

var route: StringName = &"title"
var return_route: StringName = &"menu"
var encounter := {}
var world_state := {}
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


func start_world() -> void:
	encounter = {}
	world_state = {}
	last_result = &""
	return_route = &"world"
	_change_route(&"world")


func start_duel() -> void:
	return_route = &"menu"
	_start_combat({"mode": &"duel", "party": [&"shinkai"], "boss": &"cronos", "arena": &"courtyard"})


func start_encounter(descriptor: Dictionary) -> void:
	return_route = &"world" if route == &"world" else &"menu"
	_start_combat(descriptor)


func _start_combat(descriptor: Dictionary) -> void:
	encounter = descriptor.duplicate(true)
	last_result = &""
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
