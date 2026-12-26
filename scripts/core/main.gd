extends Node

const DuelScene := preload("res://scenes/combat/duel.tscn")
const Front := preload("res://scripts/ui/front.gd")

var active: Node


func _ready() -> void:
	Session.route_changed.connect(_route)
	_route(Session.route)


func _route(route: StringName) -> void:
	if is_instance_valid(active):
		remove_child(active)
		active.queue_free()
		active = null
	if route == &"combat":
		active = DuelScene.instantiate()
	else:
		active = Front.new()
	add_child(active)
