extends SceneTree
# menu -> campaign chapter -> win -> next opponent -> back to the menu

var failed := 0

func _initialize() -> void:
	_run()

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _find(type: Variant) -> Node:
	for c in current_scene.get_children():
		if is_instance_of(c, type) and not c.is_queued_for_deletion():
			return c
	return null

func _press(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	Input.parse_input_event(e)

func _check(what: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		failed += 1

func _run() -> void:
	change_scene_to_file("res://main.tscn")
	await _wait(20)
	var menu: Menu = _find(Menu)
	_check("abre no menu", menu != null)
	var queue := menu._queue("guardian")
	_check("capítulo tem fila de oponentes %s" % [queue], queue.size() == 3)
	menu._fight(queue, "", "campaign")
	await _wait(30)
	var game: Game = _find(Game)
	_check("começa a luta", game != null and game.boss.title == "GUARDIAN")
	game.over = "win"
	await _wait(90)
	_press("restart")
	await _wait(30)
	game = _find(Game)
	_check("vitória leva ao próximo (index=%s titulo=%s over=%s)" % [Game.setup.index, game.boss.title if game else "-", game.over if game else "-"], game != null and Game.setup.index == 1 and game.boss.title == str(game.bosses[queue[1]].name).to_upper())
	game.over = "win"
	_press("menu")
	await _wait(30)
	_check("volta ao menu", _find(Menu) != null and _find(Game) == null)
	print("falhas: ", failed)
	quit(failed)
