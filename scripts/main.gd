extends Node3D

var arena: Arena
var cam: Camera3D
var fighters := {}
var shot := ""
var overlay: ShaderMaterial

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
	_overlay()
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
			fighters.mikhail.position = Vector3(-1.8, 0, -1.3)
			fighters.mikhail.pose("l1", 0.085)
			fighters.thomas.position = Vector3(0.7, 0, -4.1)
			fighters.thomas.pose("heavy", 0.3)
			for id in ["shinkai", "mikhail", "thomas"]:
				fighters[id].look_at(fighters.cronos.position, Vector3.UP, true)
			cam.position = Vector3(4.3, 0.95, -0.7)
			at = Vector3(-0.3, 1.25, -2.0)
			cam.fov = 50
			cam.look_at_from_position(cam.position, at, Vector3.UP)
			cam.rotate_object_local(Vector3.BACK, -0.10)
			_clash()
		"hero":
			cam.position = Vector3(0.9, 1.55, 1.2)
			at = Vector3(0.0, 1.35, 3.2)
			cam.fov = 40
		"boss":
			cam.position = Vector3(0.7, 1.45, -0.6)
			at = Vector3(0.0, 1.35, -2.6)
			cam.fov = 45
	if v != "duel":
		cam.look_at(at, Vector3.UP)

func _capture() -> void:
	for i in 40:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("res://build")
	img.save_png("res://build/%s.png" % shot)
	get_tree().quit()

func _overlay() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/anime.gdshader")
	r.material = m
	layer.add_child(r)
	overlay = m

## the three heroes landing on the boss at once
func _clash() -> void:
	var fx := Fx.new()
	add_child(fx)
	var view := cam.position
	var s: Fighter = fighters.shinkai
	var m: Fighter = fighters.mikhail
	var t: Fighter = fighters.thomas
	fx.arc(s.blade_path("l3", 0.185, 0.085), Color(0.25, 0.55, 1.0), 3.2)
	fx.arc(m.blade_path("l1", 0.17, 0.085), Color(0.15, 1.0, 0.75), 2.4)
	fx.arc(t.blade_path("heavy", t.anim.get_animation("heavy").length * 0.5, 0.13, Vector2(0.1, 0.6)), Color(0.45, 1.0, 0.1), 2.4)
	var chest: Vector3 = fighters.cronos.bone_position("chest")
	var hit := chest.lerp(s.bone_position("haR"), 0.35)
	fx.impact(hit, Color(0.35, 0.65, 1.0), view, 0.6)
	var hand := s.bone_position("haR")
	fx.bolt(hit + Vector3(0.3, 6.0, -1.0), hit, Color(0.3, 0.55, 1.0), view, 0.016, 0.26, 4)
	for i in 3:
		fx.bolt(hand, s.position + Vector3(sin(i * 2.1) * 1.1, 0.02, cos(i * 2.1) * 1.1), Color(0.3, 0.55, 1.0), view, 0.004, 0.10, 1)
	fx.ring(fighters.cronos.position, 1.25, Color(1.0, 0.18, 0.4))
	fx.ring(t.position, 0.55, Color(0.45, 1.0, 0.15))
	overlay.set_shader_parameter("lines", 0.55)
	overlay.set_shader_parameter("center", cam.unproject_position(hit) / Vector2(get_viewport().get_visible_rect().size))
