extends SceneTree
# folha de conferência da empunhadura: cada herói com cada arma, em guarda e no instante do golpe.
# xvfb-run godot --path . --rendering-driver vulkan --script tools/weapon_sheet.gd -- [clipe] [tempo]
# grava build/armas_<herói>_<clipe>.png

func _initialize() -> void:
	_run()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var clip: String = a[0] if a.size() > 0 else "idle"
	var at := float(a[1]) if a.size() > 1 else 0.0
	Progress.path = "user://progresso_armas.json"
	Progress.forget()
	Progress.data().xp = 100000
	Progress.data()["made"] = ["geada", "chifre"]
	DirAccess.make_dir_recursive_absolute("res://build")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/fighters.json"))
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.20, 0.19, 0.26)
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.7, 0.5, 0)
	root.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	root.add_child(cam)
	for id: String in Catalog.HEROES:
		var list := Catalog.choices(id, "weapon")
		var made: Array = []
		var cols := int(ceil(list.size() / 2.0))
		for i in list.size():
			Progress.hero(id).weapon = list[i]
			var h := Hero.new()
			root.add_child(h)
			h.build(id, Color(0.6, 0.7, 1.0), null, data[id])
			h.position = Vector3((i % cols) * 2.6, -(i / cols) * 2.7, 0)
			h.fig.rotation.y = 0.75
			h.fig.pose(clip, at)
			var tag := Label3D.new()
			tag.text = str(Catalog.WEAPONS[list[i]].name)
			tag.pixel_size = 0.0036
			tag.position = h.position + Vector3(0, -0.2, 0.8)
			root.add_child(tag)
			made.append(h)
			made.append(tag)
		cam.size = 6.0
		cam.position = Vector3((cols - 1) * 1.3, -0.35, 10)
		root.size = Vector2i(int(cols * 2.6 / 6.0 * 1000), 1000)
		for f in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://build/armas_%s_%s.png" % [id, clip])
		for n: Node in made:
			n.queue_free()
		await process_frame
	DirAccess.remove_absolute(Progress.path)
	quit()
