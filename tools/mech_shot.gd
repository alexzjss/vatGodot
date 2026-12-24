extends SceneTree
# a still of one special attack.  xvfb-run godot --path . --fixed-fps 60 --script tools/mech_shot.gd -- guardian fissure 0.9

func _initialize() -> void:
	_run()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var i := 0
	while i + 2 < a.size():
		await _one(a[i], a[i + 1], float(a[i + 2]))
		i += 3
	quit()

func _one(id: String, attack: String, at: float) -> void:
	RenderingServer.render_loop_enabled = false
	root.disable_3d = true
	Game.setup = {"queue": [id], "index": 0, "arena": "", "hero": 0, "mode": "campaign", "menu": false}
	var game := Game.new()
	root.add_child(game)
	for f in 150:
		await process_frame
	var B: Boss = game.boss
	B.signature = []
	B.juggle_cd = 99.0
	for h: Hero in game.heroes:
		h.position = Vector3(randf_range(-2, 2), 0, 6.0 + randf_range(-1, 1))
		h.set_state("idle")
	B.position = Vector3(0, 0, -1)
	B.target = game.heroes[0]
	B.phase = 2
	B.start(attack)
	while B.t < at and B.st == "attack":
		for h: Hero in game.heroes:
			h.hp = 100.0
		await process_frame
	root.disable_3d = false
	RenderingServer.render_loop_enabled = true
	for f in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/m_%s_%s.png" % [id, attack])
	game.queue_free()
	await process_frame
