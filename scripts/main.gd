extends Node3D

var arena: Arena
var cam: Camera3D
var fighters := {}
var shot := ""

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot = a.trim_prefix("--shot=")
	arena = Arena.new()
	add_child(arena)
	cam = Camera3D.new()
	add_child(cam)
	_spawn("shinkai", Color(0.35, 0.65, 1.0), Vector3(0.0, 0, 3.2))
	_spawn("mikhail", Color(0.35, 1.0, 0.82), Vector3(-2.1, 0, 3.9))
	_spawn("thomas", Color(0.6, 1.0, 0.25), Vector3(2.1, 0, 3.9))
	_spawn("cronos", Color(1.0, 0.22, 0.42), Vector3(0, 0, -2.6))
	for id in ["shinkai", "mikhail", "thomas"]:
		fighters[id].look_at(fighters.cronos.position, Vector3.UP, true)
	_view(shot if shot else "wide")
	if shot:
		_capture()

func _spawn(id: String, rim: Color, pos: Vector3) -> void:
	var f := Fighter.make(id, rim)
	f.position = pos
	add_child(f)
	fighters[id] = f

func _view(v: String) -> void:
	var at := Vector3(0, 1.2, 0)
	match v:
		"wide":
			cam.position = Vector3(3.6, 2.5, 9.2)
			at = Vector3(-0.6, 1.9, -1.0)
			cam.fov = 52
		"duel":
			fighters.shinkai.position = Vector3(0, 0, -0.9)
			fighters.shinkai.pose("l3", 0.16)
			fighters.cronos.pose("jab3", 0.42)
			fighters.mikhail.position = Vector3(-1.9, 0, 0.3)
			fighters.mikhail.pose("l1", 0.085)
			fighters.thomas.position = Vector3(2.1, 0, -0.4)
			fighters.thomas.pose("heavy", 0.3)
			for id in ["shinkai", "mikhail", "thomas"]:
				fighters[id].look_at(fighters.cronos.position, Vector3.UP, true)
			cam.position = Vector3(3.9, 1.35, 1.6)
			at = Vector3(-0.3, 1.15, -1.5)
			cam.fov = 48
		"hero":
			cam.position = Vector3(0.9, 1.55, 1.2)
			at = Vector3(0.0, 1.35, 3.2)
			cam.fov = 40
		"boss":
			cam.position = Vector3(0.7, 1.45, -0.6)
			at = Vector3(0.0, 1.35, -2.6)
			cam.fov = 45
	cam.look_at(at, Vector3.UP)

func _capture() -> void:
	for i in 40:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("res://build")
	img.save_png("res://build/%s.png" % shot)
	get_tree().quit()
