extends SceneTree
# scenes before and after a fight, phase subtitles, skipping, translated names and saved progress.
# godot --headless --path . --fixed-fps 60 --script tools/test_story.gd

var failed := 0

func _initialize() -> void:
	_run()

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _game() -> Game:
	for c in current_scene.get_children():
		if c is Game and not c.is_queued_for_deletion():
			return c
	return null

func _event(e: InputEvent) -> void:
	e.set("pressed", true)
	Input.parse_input_event(e)
	await _wait(2)
	e = e.duplicate()
	e.set("pressed", false)
	Input.parse_input_event(e)
	await _wait(2)

func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	await _event(e)

func _pad(b: JoyButton) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	await _event(e)

func _check(what: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		failed += 1

func _run() -> void:
	Story.save_path = "user://story_test.json"
	DirAccess.remove_absolute(Story.save_path)
	# the test brings its own lines, whatever the data files say
	var said := [{"who": "", "text": "Um."}, {"who": "Herói", "text": "Dois."}, {"text": ""}, {"who": "?", "text": "Três."}]
	Story._loaded = true
	Story._data = {"fights": {"omega": {"before": said, "phases": {"2": said, "4": said}, "win": said}}, "chapters": {"door": {"opening": said, "ending": said}}}
	Story._titles = {"bosses": {"omega": {"name": "Ômega", "phases": ["Primeira"]}}}
	_check("linhas vazias são ignoradas", Story.lines(["fights", "omega", "before"]).size() == 3)
	_check("nome traduzido e reserva", Story.boss_name("omega", "Omega") == "Ômega" and Story.phase_name("omega", 1, "x") == "x" and Story.arena_name("courtyard", "y") == "y")
	_check("sem tela não há cenas", not Story.enabled({"story": true}))
	Story.force = true
	change_scene_to_file("res://main.tscn")
	await _wait(20)
	var menu: Menu = current_scene.get_child(0)
	menu._fight(["omega"], "", "campaign", "door")
	await _wait(40)
	var game := _game()
	var B: Boss = game.boss
	var at := B.position
	_check("cena antes da luta: abertura e falas", game.story.blocking and game.story.script_lines.size() == 6 and not game.hud.visible)
	await _wait(120)
	_check("combate parado durante a cena", B.position == at and B.t == 0.0)
	await _key(KEY_ENTER)
	await _key(KEY_ENTER)
	_check("Enter avança", game.story.at >= 1)
	_check("Herói vira o herói ativo", game.story.name_label.text == "Shinkai" and Story.lines(["fights", "omega", "before"])[1].who == "Herói")
	var n := game.story.at
	await _pad(JOY_BUTTON_A)
	await _pad(JOY_BUTTON_A)
	_check("controle avança", game.story.at > n)
	await _pad(JOY_BUTTON_START)
	_check("Start pula tudo, sem pausar", not game.story.blocking and game.hud.visible and not game.paused and game.cam.fov == 55.0)
	await _wait(30)
	_check("a luta anda depois da cena", B.t > 0.0)
	game.story.phase(2)
	await _wait(3)
	_check("falas de fase não bloqueiam", not game.story.blocking and game.story.subs.size() == 3)
	await _wait(400)
	_check("legendas passam sozinhas", game.story.subs.is_empty())
	B.hp = B.max_hp * 0.1
	await _wait(3)
	_check("falas da fase 4 perto do fim", game.story.subs.size() == 3)
	game._end("win")
	await _wait(30)
	_check("vitória espera a cena", game.story.waiting and game.over_t == 0.0)
	await _wait(200)
	_check("falas de vitória e final do capítulo", game.story.blocking and game.story.script_lines.size() == 6)
	await _key(KEY_ESCAPE)
	_check("Esc pula", not game.story.blocking and not game.paused)
	await _wait(60)
	_check("resultado aparece depois", game.over == "win" and game.over_t > 1.0)
	var p := Story.progress()
	_check("progresso salvo %s" % [p.seen.keys()], Story.chapter_done("door") and p.seen.has("fight:omega:before") and p.seen.has("chapter:door:ending"))
	_check("cenas contadas", Story.seen_count("door", ["omega"]) == 6)
	DirAccess.remove_absolute(Story.save_path)
	print("falhas: ", failed)
	quit(failed)
