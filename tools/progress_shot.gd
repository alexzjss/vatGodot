extends SceneTree
# fotos das telas de progresso e de habilidades em ação, em build/.
# xvfb-run godot --path . --rendering-driver vulkan --fixed-fps 60 --script tools/progress_shot.gd

var game: Game

func _initialize() -> void:
	_run()

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _dark() -> void:
	RenderingServer.render_loop_enabled = false
	root.disable_3d = true

func _save(n: String) -> void:
	root.disable_3d = false
	RenderingServer.render_loop_enabled = true
	await _wait(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/%s.png" % n)
	_dark()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://build")
	Progress.path = "user://progresso_fotos.json"
	Progress.forget()
	Progress.data().xp = 1900
	Progress.data().souls = 640
	Progress.data().pts = 3
	Progress.hero("mikhail").tree = ["might", "aerial"]
	_dark()
	TitleScreen.seen = true
	var menu := Menu.new()
	root.add_child(menu)
	await _wait(20)
	menu.hero = 1
	Screens.hub(menu)
	Screens.equipment(menu, "mikhail")
	await _save("equipar")
	Screens.tree(menu, "mikhail")
	await _wait(5)
	await _save("arvore")
	menu.queue_free()
	await _wait(2)
	for n: String in Catalog.nodes("shinkai"):
		Progress.hero("shinkai").tree.append(n)
	await _cast(0, "circle", 26, "h_circulo")
	await _cast(0, "lance", 27, "h_lanca")
	Progress.data().xp = 100000
	await _cast(2, "derreter", 38, "h_derreter")
	await _cast(1, "canhao", 30, "h_canhao")
	Progress.hero("mikhail").weapon = "maul"
	await _cast(1, "tornado", 34, "h_tornado_marreta")
	game.boss.take(game.boss.max_hp * 2.0, true, "light")
	await _wait(130)
	await _save("recompensa")
	DirAccess.remove_absolute(Progress.path)
	quit()

func _cast(hero: int, skill: String, at: int, shot: String) -> void:
	var id: String = Catalog.HEROES[hero]
	Progress.hero(id).skills = [skill, Catalog.START[id].skills[0], ""]
	if game:
		game.queue_free()
		await _wait(2)
	Game.setup = {"queue": ["cronos"], "index": 0, "arena": "courtyard", "hero": hero, "mode": "duel", "menu": false}
	Engine.time_scale = 1.0
	game = Game.new()
	root.add_child(game)
	await _wait(200)
	var me := game.heroes[game.active]
	game.boss.wait = 999.0
	game.boss.position = Vector3(0, 0, -1.5)
	me.position = Vector3(0, 0, 2.0)
	me.yaw = PI
	me.energy = 100.0
	for h in game.heroes:
		if h != me:
			h.think = 999.0
			h.position = Vector3(4.0 if h.position.x > 0 else -4.0, 0, 5.0)
	game.call_t = 0.0
	me.press("skill")
	# the camera goes to one side, so beams and arcs are not seen end on
	for i in at:
		game.boss.wait = 999.0
		game.cam_yaw = 0.9
		await process_frame
	await _save(shot)
