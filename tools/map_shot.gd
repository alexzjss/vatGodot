extends SceneTree
# Testa scripts/world/map.gd e tira fotos da bússola/minimapa e do mapa inteiro.
# xvfb-run godot --path . --script tools/map_shot.gd [-- pasta_de_saída]

var out := "res://build"

func _initialize() -> void:
	_run()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	var world: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world/world.json"))
	var back := ColorRect.new()
	back.color = Color(0.22, 0.24, 0.34)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(back)
	var map: Control = load("res://scripts/world/map.gd").new()
	root.add_child(map)
	# robustez: sem dados e com dados vazios não pode quebrar
	map.update_state(Vector3.ZERO, 0.0, {})
	map.setup({})
	map.update_state(Vector3.ZERO, 0.0, {"bosses": [{}, {"id": "x"}]})
	map.toggle_full()
	await _frames(3)
	map.toggle_full()

	var t := Time.get_ticks_msec()
	map.setup(world)
	print("setup em %d ms" % (Time.get_ticks_msec() - t))
	var bosses := [{"id": "w_keeper", "pos": Vector3(-92, 0, -196), "done": false}, {"id": "w_knight", "pos": Vector3(246, 0, -28), "done": true},
		{"id": "w_antler", "pos": Vector3(-130, 0, 172), "done": false}, {"id": "sata", "pos": Vector3(-260, 0, 194), "done": false}]
	var state := {"found": ["start", "camp_start"], "cleared": [], "bosses": bosses}

	map.update_state(Vector3(0, 78, 420), 0.0, state)
	await _shot("hud_inicio")
	map.toggle_full()
	await _shot("mapa_inicio")
	map.toggle_full()

	# uma caminhada: descendo até a fazenda
	state["found"] = ["start", "camp_start", "forge", "farm", "camp_farm", "spot_fire", "spot_barn", "tree", "camp_tree", "snow", "city", "camp_city", "spot_gate"]
	state["cleared"] = ["keeper"]
	for road: Array in [[[0, 420], [0, 401], [24, 368], [-25, 328], [20, 284], [0, 200], [-178, 190], [-250, 194]],
			[[0, 200], [0, -20], [-104, -130], [-70, -252], [80, -246], [140, -130], [262, -122]], [[0, 200], [130, 150], [300, 110]]]:
		for i in range(1, road.size()):
			var a := Vector2(road[i - 1][0], road[i - 1][1])
			var b := Vector2(road[i][0], road[i][1])
			for k in 12:
				var p := a.lerp(b, k / 12.0)
				map.update_state(Vector3(p.x, 16, p.y), 0.0, state)
	map.update_state(Vector3(-190, 16, 190), deg_to_rad(80), state)
	await _shot("hud_fazenda")
	map.toggle_full()
	await _shot("mapa_parcial")

	# tudo descoberto
	var all: Array = []
	for k: String in world["places"]:
		all.append("place:" + k)
	for k: String in world["camps"]:
		all.append("camp:" + k)
	for k: String in world["spots"]:
		all.append("spot:" + k)
	state["found"] = all
	var seen: Array = []
	for i in range(-16, 16):
		for j in range(-16, 40):
			seen.append("%d,%d" % [i, j])
	state["seen"] = seen
	map.update_state(Vector3(-20, 14, 960), deg_to_rad(20), state)
	await _shot("mapa_completo")
	map.toggle_full()
	await _shot("hud_sul")
	quit()

func _frames(n: int) -> void:
	for f in n:
		await process_frame

func _shot(name: String) -> void:
	await _frames(4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("foto ", name)
