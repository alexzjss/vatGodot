extends Node

const DuelScene := preload("res://scenes/combat/duel.tscn")
const WildScene := preload("res://scenes/world/wild.tscn")
const Front := preload("res://scripts/ui/front.gd")
const Story := preload("res://scripts/story/controller.gd")
const TacMap := preload("res://scenes/world/tacmap.tscn")
const Audio := preload("res://scripts/audio/audio_engine.gd")
const Options := preload("res://scripts/progress/options_store.gd")

var active: Node
var story: Story
var route_audio: Audio


func _ready() -> void:
	story = Story.new()
	add_child(story)
	story.configure(Session, self)
	story.atlas_factory = _atlas_view
	Session.route_changed.connect(_route)
	_route(Session.route)


func _route(route: StringName) -> void:
	if is_instance_valid(route_audio):
		remove_child(route_audio)
		route_audio.queue_free()
		route_audio = null
	if is_instance_valid(active):
		remove_child(active)
		active.queue_free()
		active = null
	active = story.scene_for(route)
	if active != null:
		add_child(active)
		_start_route_audio(route)
		return
	if route == &"combat":
		active = DuelScene.instantiate()
	elif route == &"world":
		active = WildScene.instantiate()
		active.story_flow = story.flow
		active.resume_state = Session.world_state
		active.encounter_result = Session.last_result
		Session.world_state = {}
	else:
		active = Front.new()
	add_child(active)
	_start_route_audio(route)


func _atlas_view() -> Node:
	var map := TacMap.instantiate()
	map.ready.connect(func() -> void: map.set_mission("História"))
	map.close_requested.connect(Session.show_story)
	return map


func _start_route_audio(route: StringName) -> void:
	if route == &"combat":
		return
	route_audio = Audio.new()
	add_child(route_audio)
	route_audio.start()
	_apply_audio_options()
	if route == &"world" and active.has_signal(&"exploration_audio_changed"):
		active.exploration_audio_changed.connect(route_audio.exploration)
		route_audio.exploration(0, active.task.zone)
	else:
		route_audio.music(0)
	if active.has_signal(&"options_changed"):
		active.options_changed.connect(_apply_audio_options)


func _apply_audio_options() -> void:
	var settings := Options.load_options()
	route_audio.set_volume("sfx", float(settings.sfx))
	route_audio.set_volume("music", float(settings.mus))
