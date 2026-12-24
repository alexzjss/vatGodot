extends SceneTree
# stills of the open world.  xvfb-run godot --path . --fixed-fps 60 --script tools/world_shot.gd -- out_dir [name:x:z:yaw[:pitch]] ...

func _initialize() -> void:
	_run()

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _shot(w: World, path: String) -> void:
	RenderingServer.render_loop_enabled = true
	await _wait(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	RenderingServer.render_loop_enabled = false
	print(path)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	DirAccess.make_dir_recursive_absolute(out)
	WorldSave.path = "user://world_shot.json"
	DirAccess.remove_absolute(WorldSave.path)
	RenderingServer.render_loop_enabled = false
	var w := World.new()
	root.add_child(w)
	await _wait(20)
	for i in range(1, args.size()):
		var p := args[i].split(":")
		if p[0] == "map":
			w.map.toggle_full()
			await _shot(w, out + "/map.png")
			w.map.toggle_full()
		elif p[0] == "camp":
			w.rest("farm")
			await _shot(w, out + "/camp.png")
			w.close_menu()
		elif p[0] == "note":
			w.read(WorldTexts.NOTES.start[0], WorldTexts.NOTES.start[1])
			await _shot(w, out + "/note.png")
			w.hud.page = []
		elif p[0] == "fight":
			var g: Dictionary = w.foes.groups[2]
			w.ambush(w.foes.spec(g))
			await _wait(8)
			await _shot(w, out + "/ambush.png")
			await _wait(60)
			await _wait(200)
			var trip: WorldTrip
			for c in root.get_children():
				if c is WorldTrip:
					trip = c
			await _shot(w, out + "/fight.png")
			trip.game.over = "win"
			await _wait(120)
			await _shot(w, out + "/fight_won.png")
			trip.finish("win")
			await _wait(10)
			await _shot(w, out + "/back.png")
		else:
			w.teleport(Vector3(float(p[1]), 0, float(p[2])), float(p[3]))
			w.cam_pitch = float(p[4]) if p.size() > 4 else 0.28
			w.grace = 100.0
			w.hud.black = 0.0
			await _wait(50)
			w.hud.black = 0.0
			await _shot(w, out + "/%s.png" % p[0])
	DirAccess.remove_absolute(WorldSave.path)
	quit()
