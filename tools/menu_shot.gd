extends SceneTree
# saves the title and campaign screens to build/

func _initialize() -> void:
	_run()

func _run() -> void:
	TitleScreen.seen = true
	var menu: Node = load("res://scripts/menu.gd").new()
	root.add_child(menu)
	for page in ["menu", "campaign"]:
		if page == "campaign":
			menu.campaign()
		for i in 30:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://build/%s.png" % page)
	quit()
