class_name WorldTrip
extends Node
# one fight of the open world: the world steps out of the tree, the ordinary Game is played, and the world comes back.
# It listens before the game does, so that the end of the fight leads back here and not to the menu.

var world: Node
var game: Game
var spec := {}
var home: Node

func begin(the_world: Node, the_spec: Dictionary) -> void:
	world = the_world
	spec = the_spec
	name = "WorldTrip"
	process_mode = Node.PROCESS_MODE_ALWAYS
	home = world.get_parent()
	home.remove_child(world)
	home.add_child(self)
	Game.setup = {"queue": [spec.foe], "index": 0, "arena": spec.arena, "hero": int(world.state.leader), "mode": "world", "menu": false}
	game = Game.new()
	add_child(game)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_dress()

## the opponent of the data, under the name and the strength it has out here
func _dress() -> void:
	var boss := game.boss
	boss.title = str(spec.name).to_upper()
	boss.phase_names = spec.get("phases", [])
	boss.max_hp = float(spec.hp)
	boss.hp = boss.max_hp
	if spec.kind == "group":
		for h in game.heroes:
			h.max_hp *= 1.5
			h.hp = h.max_hp
	game.announce(boss.title, Color(1.0, 0.85, 0.7), 2.4)

func _input(e: InputEvent) -> void:
	if game == null:
		return
	if game.over != "":
		if e.is_action_pressed("menu"):
			get_viewport().set_input_as_handled()
			finish(game.over)
		elif e.is_action_pressed("restart"):
			get_viewport().set_input_as_handled()
			if game.over_t > 1.0:
				finish(game.over)
	elif game.paused and e.is_action_pressed("menu"):
		get_viewport().set_input_as_handled()
		finish("fled")

## result: "win", "lose" or "fled"
func finish(result: String) -> void:
	if game == null:
		return
	remove_child(game)
	game.queue_free()
	game = null
	Engine.time_scale = 1.0
	Game.setup.menu = true
	home.remove_child(self)
	home.add_child(world)
	world.came_back(spec, result)
	queue_free()

## the whole scene is being torn down in the middle of a fight
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and game != null and is_instance_valid(world) and not world.is_inside_tree():
		world.free()
