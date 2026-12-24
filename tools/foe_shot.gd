extends SceneTree
# stills of opponents inside a fight: one standing, one in the middle of each attack asked for.
# xvfb-run godot --path . --fixed-fps 60 --script tools/foe_shot.gd -- beast:slam:1.1 serpent:bite:0.9 heart

func _initialize() -> void:
	_run()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://build")
	for arg in OS.get_cmdline_user_args():
		var p: PackedStringArray = arg.split(":")
		RenderingServer.render_loop_enabled = false
		root.disable_3d = true
		Game.setup = {"queue": [p[0]], "index": 0, "arena": "", "hero": 0, "mode": "campaign", "menu": false}
		var game := Game.new()
		root.add_child(game)
		for f in 100:
			await process_frame
		var B: Boss = game.boss
		for h: Hero in game.heroes:
			h.position = Vector3([0.0, -2.2, 2.2][game.heroes.find(h)], 0, 5.0)
			h.set_state("idle")
		B.position = Vector3(0, 0, -3)
		B.target = game.heroes[0]
		B.signature = []
		B.wait = 60.0
		if p.size() > 2:
			B.start(p[1])
			while B.t < float(p[2]) and B.st == "attack":
				for h: Hero in game.heroes:
					h.hp = 100.0
				await process_frame
		else:
			B.rest(60.0)
			for f in 60:
				B.wait = 60.0
				await process_frame
		root.disable_3d = false
		RenderingServer.render_loop_enabled = true
		for f in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://build/foe_%s_%s.png" % [p[0], p[1] if p.size() > 1 else "idle"])
		game.queue_free()
		await process_frame
	quit()
