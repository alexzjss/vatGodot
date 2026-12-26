extends Node

const DuelScene := preload("res://scenes/combat/duel.tscn")
const WildScene := preload("res://scenes/world/wild.tscn")
const Front := preload("res://scripts/ui/front.gd")
const Story := preload("res://scripts/story/controller.gd")

var active: Node
var story: Story


func _ready() -> void:
	story = Story.new()
	add_child(story)
	story.configure(Session, self)
	Session.route_changed.connect(_route)
	_route(Session.route)


func _route(route: StringName) -> void:
	if is_instance_valid(active):
		remove_child(active)
		active.queue_free()
		active = null
	active = story.scene_for(route)
	if active != null:
		add_child(active)
		return
	if route == &"combat":
		active = DuelScene.instantiate()
	elif route == &"world":
		active = WildScene.instantiate()
		active.resume_state = Session.world_state
		active.encounter_result = Session.last_result
		Session.world_state = {}
	else:
		active = Front.new()
	add_child(active)
