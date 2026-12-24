extends SceneTree
# presses real keys and checks that the hero answers.  godot --headless --path . --fixed-fps 60 --script tools/test_input.gd

var failed := 0

func _initialize() -> void:
	_run()

func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)

func _tap(code: Key, frames := 6) -> void:
	_key(code, true)
	await _wait(frames)
	_key(code, false)

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _check(what: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		failed += 1

func _run() -> void:
	var game: Game = load("res://scripts/combat/game.gd").new()
	root.add_child(game)
	await _wait(200)
	game.boss.wait = 999.0
	game.boss.radius = 0.5
	var me := game.heroes[0]
	var before := me.position
	_key(KEY_W, true)
	await _wait(20)
	_check("W anda", me.position.distance_to(before) > 1.0)
	_key(KEY_W, false)
	await _wait(20)
	await _tap(KEY_J)
	_check("J ataca", me.st == "attack" and me.move == "l1")
	await _wait(12)
	await _tap(KEY_J)
	await _wait(10)
	_check("J de novo encadeia o segundo golpe", me.move == "l2")
	await _wait(60)
	await _tap(KEY_SPACE)
	_check("Espaço esquiva", me.st == "dodge")
	await _wait(60)
	await _tap(KEY_L, 3)
	_check("L apara", me.st == "parry")
	await _wait(60)
	await _tap(KEY_K)
	_check("K golpe pesado", me.move == "heavy")
	await _wait(80)
	await _tap(KEY_TAB)
	_check("Tab troca de herói", game.active == 1 and game.heroes[1].driven and not me.driven)
	await _tap(KEY_ESCAPE)
	await _wait(3)
	_check("Esc pausa", game.paused)
	await _tap(KEY_ESCAPE)
	await _wait(3)
	_check("Esc volta (pausa=%s escala=%s)" % [game.paused, Engine.time_scale], not game.paused and Engine.time_scale > 0.0)   # (an ally may have just landed a blow: slow motion is not the pause)
	print("falhas: ", failed)
	quit(failed)
