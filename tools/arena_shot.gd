extends SceneTree
# stills of arenas from the fight camera.
# xvfb-run godot --path . --fixed-fps 60 --resolution 1280x720 --script tools/arena_shot.gd -- tag [--fx] [--quality=0] snow blaze ...
# --fx: also lays a warning circle and strikes the floor, to check that both read

var tag := "a"
var effects := false

func _initialize() -> void:
	_run()

func _run() -> void:
	var names: Array = Array(OS.get_cmdline_user_args())
	tag = names.pop_front()
	for n: String in names.duplicate():
		if n == "--fx":
			effects = true
			names.erase(n)
		elif n.begins_with("--quality="):
			Settings.values.quality = int(n.trim_prefix("--quality="))
			names.erase(n)
	for n: String in names:
		await _one(n)
	quit()

func _one(arena_name: String) -> void:
	RenderingServer.render_loop_enabled = false
	root.disable_3d = true
	seed(5)
	Game.setup = {"queue": ["cronos"], "index": 0, "arena": arena_name, "hero": 0, "mode": "duel", "menu": false}
	var game := Game.new()
	root.add_child(game)
	for f in 100:
		for h: Hero in game.heroes:
			h.hp = 100.0
		await process_frame
	var B: Boss = game.boss
	B.signature = []
	B.juggle_cd = 99.0
	root.disable_3d = false
	RenderingServer.render_loop_enabled = true
	if effects:
		game.danger(Vector3(-2.2, 0, 2.0), 1.6, 1.0)
		if game.arena.has_method("strike_ground"):
			game.arena.strike_ground(Vector3(1.6, 0, 1.2), 1.0, Color(0.35, 0.65, 1.0))
	for f in 12:
		for h: Hero in game.heroes:
			h.hp = 100.0
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/%s_%s.png" % [tag, arena_name])
	print("shot ", arena_name)
	game.queue_free()
	await process_frame
