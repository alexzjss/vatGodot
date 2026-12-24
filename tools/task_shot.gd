extends SceneTree
# stills of the battle objectives, with the computer playing and nobody able to die.
# xvfb-run godot --path . --rendering-driver vulkan --fixed-fps 60 --script tools/task_shot.gd -- square 240 alkor 300
# (pairs of boss id and frame)

func _initialize() -> void:
	_run()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var i := 0
	while i + 1 < a.size():
		await _one(a[i], int(a[i + 1]))
		i += 2
	quit()

func _one(id: String, frames: int) -> void:
	seed(1)
	RenderingServer.render_loop_enabled = false
	root.disable_3d = true
	Game.setup = {"queue": [id], "index": 0, "arena": "", "hero": 0, "mode": "campaign", "menu": false}
	var game := Game.new()
	game.bot = true
	root.add_child(game)
	for f in frames:
		for h: Hero in game.heroes:
			if not h.benched:
				h.hp = h.max_hp
		await process_frame
	root.disable_3d = false
	RenderingServer.render_loop_enabled = true
	for f in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://build")
	root.get_texture().get_image().save_png("res://build/obj_%s.png" % id)
	Engine.time_scale = 1.0
	game.queue_free()
	await process_frame
