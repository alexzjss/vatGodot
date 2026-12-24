extends SceneTree
# fotos do despertar, das formas, do suplex, da mira, dos trajes e da forja, em build/.
# xvfb-run godot --path . --rendering-driver vulkan --fixed-fps 60 --script tools/formas_shot.gd -- [desp|luta|trajes|telas]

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

func _new(hero: int) -> Hero:
	if game:
		game.queue_free()
		await _wait(2)
	Engine.time_scale = 1.0
	Game.setup = {"queue": ["cronos"], "index": 0, "arena": "courtyard", "hero": hero, "mode": "duel", "menu": false}
	game = Game.new()
	root.add_child(game)
	await _wait(200)
	var me := game.heroes[game.active]
	game.boss.wait = 999.0
	game.boss.position = Vector3(0, 0, -1.5)
	me.position = Vector3(0, 0, 1.6)
	me.yaw = PI
	me.energy = 100.0
	for h in game.heroes:
		if h != me:
			h.think = 999.0
			h.position = Vector3(4.0 if h.position.x > 0 else -4.0, 0, 6.0)
	game.call_t = 0.0
	return me

## runs until the condition holds (or n frames), with the camera a little to one side
func _until(n: int, done: Callable = func(): return false) -> void:
	for i in n:
		game.boss.wait = 999.0
		game.cam_yaw = 0.8
		for h in game.heroes:
			if h != game.heroes[game.active]:
				h.think = 999.0
				h.wish = Vector3.ZERO
		await process_frame
		if done.call():
			return

func _run() -> void:
	var what := OS.get_cmdline_user_args()
	var part: String = what[0] if what else "desp"
	DirAccess.make_dir_recursive_absolute("res://build")
	Progress.path = "user://progresso_formas.json"
	Progress.forget()
	Progress.data().xp = 100000
	Progress.data().souls = 2400
	_dark()
	match part:
		"desp":
			for hi in 2:
				var n: String = ["dourada", "prateada"][hi]
				var me := await _new(hi)
				me.press("awaken")
				await _until(400, func(): return me.t > 0.5)
				await _save("despertar_%s_1" % n)
				await _until(400, func(): return me.t > 1.3)
				await _save("despertar_%s_2" % n)
				await _until(400, func(): return me.t > 2.2)
				await _save("despertar_%s_3" % n)
				await _until(400, func(): return not me.kit.forms.changing)
				await _until(40)
				await _save("forma_%s" % n)
				me.energy = 100.0
				me.press("skill2" if hi == 0 else "skill")
				await _until(400, func(): return me.st == "skill" and me.t > (0.9 if hi == 0 else 0.75))
				await _save("habilidade_%s" % ("azrael" if hi == 0 else "alice"))
		"luta":
			Progress.hero("thomas").skills = ["suplex", "", ""]
			var me := await _new(2)
			me.press("skill")
			await _until(400, func(): return me.kit.holding and me.t > 0.36)
			await _save("suplex_no_ar")
			await _until(400, func(): return not me.kit.holding)
			await _until(6)
			await _save("suplex_queda")
			Progress.hero("mikhail").acc = ["rifle", "", ""]
			me = await _new(1)
			game.boss.position = Vector3(0, 0, -5.0)
			Input.action_press("tool")
			me.press("tool")
			await _until(40)
			me.kit.tools.aim = Vector2(0, game.boss.fig.bone_position("head").y - (game.boss.position.y + 1.15 + game.boss.tall * 0.4))
			await _until(20)
			await _save("rifle_mira")
			Input.action_release("tool")
			await _until(8)
			await _save("rifle_tiro")
		"trajes":
			for k: String in ["natal", "armadura", "vestes", "corpo"]:
				for id: String in Catalog.HEROES:
					Progress.hero(id).outfit = k
				var me := await _new(0)
				for i in 3:
					var h := game.heroes[i]
					h.position = Vector3((i - 1) * 1.3, 0, 2.0)
					h.yaw = 0.0
					h.fig.rotation.y = 0.0
					h.think = 999.0
					h.set_state("idle")
				game.boss.position = Vector3(0, 0, -9.0)
				await _until(20)
				game.field.banner = {}
				game.call_t = 0.0
				game.cam.position = Vector3(0, 1.4, 6.2)
				game.cam.look_at(Vector3(0, 0.95, 2.0))
				game.cam.fov = 40
				game.set_process(false)
				for h in game.heroes:
					h.yaw = 0.0
					h.fig.rotation.y = 0.0
				game.hud.visible = false
				await _save("traje_%s" % k)
		"telas":
			Progress.add_mats({"aco": 14, "gelo": 5, "osso": 3, "chifre": 1})
			Progress.add_relic(Catalog.RELICS[0])
			var menu := Menu.new()
			root.add_child(menu)
			await _wait(20)
			Screens.forge(menu, "shinkai")
			await _wait(5)
			await _save("forja")
			Screens.choose(menu, "mikhail", 5)
			await _wait(5)
			await _save("trajes_menu")
	DirAccess.remove_absolute(Progress.path)
	quit()
