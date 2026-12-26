extends Node3D

const Simulation := preload("res://scripts/combat/duel_state.gd")
const Hud := preload("res://scripts/ui/duel_hud.gd")
const Options := preload("res://scripts/progress/options_store.gd")
const CourtyardShader := preload("res://shaders/courtyard.gdshader")
const FOLEY := {
	&"light_hit": "clash_0", &"heavy_hit": "punch_3", &"perfect": "bell_1",
	&"guard": "guard_3", &"hurt": "knock_2", &"break": "rock_3",
}

var fight: Simulation
var stage: StringName = &"intro"
var intro_time := 0.0
var end_time := 0.0
var paused := false
var locked := true
var camera: Camera3D
var hud: Hud
var camera_yaw := PI
var camera_look := Vector3.ZERO
var orbit := Vector2.ZERO
var models: Dictionary
var foley: Dictionary
var audio: AudioStreamPlayer


func _ready() -> void:
	var data := Session.read_data("data/tuning.json")
	var duel := Session.read_data("data/duel.json")
	var cronos := Session.read_data("data/cronos.json")
	hud = Hud.new()
	add_child(hud)
	hud.resume_requested.connect(_resume)
	hud.options_closed.connect(_apply_sfx_volume)
	if data.is_empty() or duel.is_empty() or cronos.is_empty():
		hud.show_overlay("Assets ausentes. Execute tools/convert_assets.mjs e importe o projeto.", false)
		set_physics_process(false)
		return
	fight = Simulation.new(data, duel, cronos)
	fight.feedback.connect(_feedback)
	fight.finished.connect(_finish)
	var arena := _load_scene("courtyard")
	if arena == null:
		hud.show_overlay("O Pátio em ruínas não foi importado.", false)
		set_physics_process(false)
		return
	add_child(arena)
	var surface := ShaderMaterial.new()
	surface.shader = CourtyardShader
	surface.set_shader_parameter(&"stone", load(Session.ASSETS + "world/tex/p/rock.webp"))
	surface.set_shader_parameter(&"floor_stone", load(Session.ASSETS + "world/tex/p/cobble.webp"))
	for mesh in arena.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = surface
	for id in ["shinkai", "cronos"]:
		var model := _load_scene(id)
		if model == null:
			hud.show_overlay("Modelo não importado: " + id, false)
			set_physics_process(false)
			return
		add_child(model)
		model.scale *= float(duel.fighters[id].scale)
		models[id] = {"node": model, "anim": _animation_player(model), "action": &""}
	_lighting(duel.mood)
	camera = Camera3D.new()
	camera.fov = fight.tune.camera.fov
	camera.current = true
	add_child(camera)
	audio = AudioStreamPlayer.new()
	add_child(audio)
	_apply_sfx_volume()
	if DisplayServer.get_name() != "headless":
		for kind in FOLEY:
			foley[kind] = load(Session.ASSETS + "sounds/" + FOLEY[kind] + ".mp3")
	_update_view(0)
	_update_camera(0)


func _physics_process(dt: float) -> void:
	var capture_blocks_pause := hud.blocks_pause_toggle()
	if not capture_blocks_pause and Input.is_action_just_pressed(&"pause_game") and stage != &"end":
		if paused:
			_resume()
		else:
			paused = true
			hud.show_overlay("Pausa", true)
	if paused:
		return
	if stage == &"intro":
		intro_time += dt
		if intro_time >= 2.4:
			stage = &"fight"
	elif stage == &"fight":
		if Input.is_action_just_pressed(&"lock_target"):
			locked = not locked
		for action in [&"light", &"heavy", &"parry", &"dodge"]:
			if Input.is_action_just_pressed(action):
				fight.queue_action(action)
		var stick := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
		var basis_forward := Vector3(sin(camera_yaw), 0, cos(camera_yaw))
		var basis_right := Vector3(-basis_forward.z, 0, basis_forward.x)
		var wish := basis_right * stick.x - basis_forward * stick.y
		fight.step(dt, wish, Input.is_action_pressed(&"heavy"))
	else:
		end_time += dt
	_update_view(dt)
	_update_camera(dt)


func _resume() -> void:
	paused = false
	hud.hide_overlay()
	_apply_sfx_volume()


func _apply_sfx_volume() -> void:
	if audio == null:
		return
	var sfx := float(Options.load_options().get("sfx", 0.8))
	audio.volume_db = -80.0 if sfx <= 0.0 else linear_to_db(sfx)


func _load_scene(id: String) -> Node3D:
	var resource := Session.ASSETS + "duel/" + id + ".glb"
	if not ResourceLoader.exists(resource, "PackedScene"):
		return null
	return (load(resource) as PackedScene).instantiate()


func _animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found := _animation_player(child)
		if found:
			return found
	return null


func _lighting(mood: Dictionary) -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#3c414a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#a9b2c8")
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = mood.expo
	env.adjustment_enabled = true
	env.adjustment_saturation = mood.sat
	env.fog_enabled = true
	env.fog_light_color = Color("#4b4e56")
	env.fog_density = 0.014
	world_env.environment = env
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#f7d2b7")
	sun.light_energy = 1.25
	sun.rotation_degrees = Vector3(-46, -38, 0)
	sun.shadow_enabled = true
	add_child(sun)


func _update_view(dt: float) -> void:
	_pose("shinkai", fight.player_position, fight.player_yaw, fight.player_action, fight.player_age, fight.player_rate, end_time if fight.result == &"defeat" else 0.0)
	_pose("cronos", fight.boss_position, fight.boss_yaw, fight.boss_action, fight.boss_age, fight.boss_rate, end_time if fight.result == &"victory" else 0.0)
	hud.update_values(fight, dt)


func _pose(id: String, pos: Vector3, yaw: float, pose: StringName, age: float, rate: float, extra: float) -> void:
	var model: Dictionary = models[id]
	var node: Node3D = model.node
	node.position = pos
	node.rotation.y = yaw
	var anim: AnimationPlayer = model.anim
	var action := &"intro" if stage == &"intro" else pose
	if anim == null or not anim.has_animation(action):
		return
	if model.action != action:
		anim.play(action)
		anim.advance(0.0)
		anim.pause()
		model.action = action
	var clip := anim.get_animation(action)
	var cursor := intro_time if stage == &"intro" else (age + extra) * rate
	var sample_time := fposmod(cursor, clip.length) if action in [&"idle", &"run"] else minf(cursor, clip.length)
	anim.seek(sample_time, true)


func _update_camera(dt: float) -> void:
	var c: Dictionary = fight.tune.camera
	var gap := fight.boss_position - fight.player_position
	var distance := gap.length()
	var look_axis := Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
	if locked:
		var yaw_alpha: float = 1 - exp(-c.yawStiff * clampf((distance - 0.4) / 2.2, 0.08, 1) * dt)
		camera_yaw = lerp_angle(camera_yaw, atan2(gap.x, gap.z), yaw_alpha) if dt > 0 else atan2(gap.x, gap.z)
		orbit = orbit.lerp(Vector2.ZERO, 1 - exp(-c.orbitReturn * dt)) if look_axis.is_zero_approx() else orbit + Vector2(-look_axis.x * 2.6, look_axis.y * 1.8) * dt
		orbit = orbit.clamp(Vector2(-c.orbitX, -0.3), Vector2(c.orbitX, c.orbitY))
	else:
		camera_yaw -= look_axis.x * 3 * dt
		orbit = Vector2(0, clampf(orbit.y + look_axis.y * 1.8 * dt, -0.3, 0.7))
	var y: float = camera_yaw + orbit.x + (c.angle * clampf(1.25 - distance / 12, 0.35, 1) if locked else 0.0)
	var facing := Vector3(sin(y), 0, cos(y))
	var side := Vector3(-facing.z, 0, facing.x)
	var offset: float = (c.dist + minf(distance, 13) * c.distPerMetre) * cos(orbit.y * 0.8)
	var pos: Vector3 = (fight.player_position - facing * offset + side * float(c.shoulder)).limit_length(c.maxRadius)
	pos.y = c.height + distance * 0.035 + orbit.y * 3.4
	var target := fight.player_position.lerp(fight.boss_position, minf(c.lookBias, 6 / maxf(distance, 1))) if locked else fight.player_position + facing * 2.5
	target.y = c.lookHeight
	camera.position = camera.position.lerp(pos, 1 - exp(-c.posStiff * dt)) if dt > 0 else pos
	camera_look = camera_look.lerp(target, 1 - exp(-c.posStiff * 1.1 * dt)) if dt > 0 else target
	camera.look_at(camera_look)


func _feedback(kind: StringName) -> void:
	hud.react(kind)
	if audio != null and foley.get(kind) != null:
		audio.stream = foley[kind]
		audio.play()


func _finish(result: StringName) -> void:
	stage = &"end"
	Session.finish_encounter(result)
	if result == &"victory":
		hud.show_overlay("Fim da hora", false)
	else:
		hud.show_defeat(Session.encounter.party[0])
