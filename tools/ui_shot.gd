extends SceneTree
# fotos da interface, em build/ui_*.png. Aceita nomes depois de "--" para tirar só algumas.
# xvfb-run godot --path . --rendering-driver vulkan --audio-driver Dummy --fixed-fps 60 --script tools/ui_shot.gd -- titulo menu

var only := PackedStringArray()

func _initialize() -> void:
	_run()

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _dark() -> void:
	RenderingServer.render_loop_enabled = false
	root.disable_3d = true

func _save(n: String) -> void:
	if not only.is_empty() and n not in only:
		return
	root.disable_3d = false
	RenderingServer.render_loop_enabled = true
	await _wait(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/ui_%s.png" % n)
	print("build/ui_%s.png" % n)
	_dark()

func _wants(list: Array) -> bool:
	return only.is_empty() or list.any(func(n): return n in only)

func _press(box: Node, begins: String) -> void:
	for c in box.get_children():
		if c is Button and (c as Button).text.begins_with(begins):
			c.pressed.emit()
			return

func _run() -> void:
	only = OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute("res://build")
	Progress.path = "user://progresso_fotos_ui.json"
	Progress.forget()
	_dark()
	if _wants(["titulo", "menu", "duelo", "equipe", "arvore", "carregando"]):
		var menu := Menu.new()
		root.add_child(menu)
		await _wait(100)
		await _save("titulo")
		for c in menu.get_children():
			if c is TitleScreen:
				c.dismiss()
		await _wait(60)
		await _save("menu")
		menu.hero = 1
		menu.duel()
		await _wait(50)
		await _save("duelo")
		Screens.hub(menu, "thomas")
		menu.hero = 2
		await _wait(50)
		await _save("equipe")
		Screens.tree(menu, "thomas")
		await _wait(50)
		await _save("arvore")
		var t := Transition.node()
		t.card = {"title": "Guardian", "sub": "O vigia da prisão", "tip": Transition.tip(2)}
		t.stage = "load"
		t.k = 1.0
		t.shown = -999.0
		t.progress = 0.65
		await _wait(5)
		await _save("carregando")
		t.queue_free()
		menu.queue_free()
		await _wait(3)
	if _wants(["luta", "golpes", "pausa", "vitoria"]):
		Game.setup = {"queue": ["cronos"], "index": 0, "arena": "courtyard", "hero": 0, "mode": "duel", "menu": false}
		var game := Game.new()
		root.add_child(game)
		await _wait(220)
		var me := game.heroes[0]
		game.boss.wait = 999.0
		game.boss.position = Vector3(0, 0, -1.5)
		me.position = Vector3(0, 0, 0.3)
		me.yaw = PI
		me.energy = 100.0
		for a in ["light", "light", "light"]:
			me.press(a)
			await _wait(16)
		game.combo = 14
		game.combo_t = 1.8
		game.boss.posture = 60.0
		game.boss.hp = game.boss.max_hp * 0.62
		game.heroes[1].hp = 55.0
		game.announce("PARRY!", Game.GOLD, 0.7)
		await _wait(8)
		await _save("luta")
		game.set_paused(true)
		await _wait(30)
		await _save("pausa")
		for c in game.get_children():
			if c is PauseMenu:
				c.moves()
		await _wait(10)
		await _save("golpes")
		game.set_paused(false)
		game._end("win")
		await _wait(150)
		await _save("vitoria")
		game.queue_free()
		await _wait(3)
	if _wants(["tutorial"]):
		Engine.time_scale = 1.0
		Game.setup = Tutorial.setup()
		var game := Game.new()
		root.add_child(game)
		await _wait(230)
		Prompts.pad = true
		game.tutorial.step = 2
		await _wait(10)
		await _save("tutorial")
	DirAccess.remove_absolute(Progress.path)
	quit()
