extends Node3D

const Simulation := preload("res://scripts/combat/duel_state.gd")
const SessionState := preload("res://scripts/core/session.gd")
const Hud := preload("res://scripts/ui/duel_hud.gd")
const CourtyardShader := preload("res://shaders/courtyard.gdshader")
const FOLEY := {
	&"light_hit": "clash_0", &"heavy_hit": "punch_3", &"perfect": "bell_1",
	&"guard": "guard_3", &"hurt": "knock_2", &"break": "rock_3",
}

signal encounter_feedback(source: StringName, kind: StringName, data: Dictionary)

var fight: Simulation
var task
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
var arena_view: Node3D
var _tuning: Dictionary
var _duel_assets: Dictionary
@onready var session: SessionState = get_node("/root/Session")


func _ready() -> void:
	_tuning = session.read_data("data/tuning.json")
	_duel_assets = session.read_data("data/duel.json")
	hud = Hud.new()
	add_child(hud)
	hud.resume_requested.connect(_resume)
	if _tuning.is_empty() or _duel_assets.is_empty():
		hud.show_overlay("Assets ausentes. Execute tools/convert_assets.mjs e importe o projeto.", false)
		set_physics_process(false)
		return
	_lighting(_duel_assets.mood)
	camera = Camera3D.new()
	camera.fov = _tuning.tune.camera.fov
	camera.current = true
	add_child(camera)
	if DisplayServer.get_name() != "headless":
		audio = AudioStreamPlayer.new()
		add_child(audio)
		for kind in FOLEY:
			foley[kind] = load(SessionState.ASSETS + "sounds/" + FOLEY[kind] + ".mp3")
	session.encounter_shifted.connect(_enter_leg)
	_enter_leg(session.encounter)


func _exit_tree() -> void:
	if is_instance_valid(session) and session.encounter_shifted.is_connected(_enter_leg):
		session.encounter_shifted.disconnect(_enter_leg)


func _enter_leg(descriptor: Dictionary) -> void:
	descriptor = SessionState.DEFAULT_DUEL.merged(descriptor, true)
	var catalog := session.boss_catalog if not session.boss_catalog.ids().is_empty() else null
	fight = Simulation.new(_tuning, _duel_assets, {}, descriptor, catalog)
	fight.retain_feedback = true
	fight.feedback.connect(_feedback)
	fight.player_hit.connect(_player_hit)
	fight.finished.connect(_fight_finished)
	fight.boss.feedback.connect(_boss_event)
	fight.boss.encounter_hook = _boss_effect
	var task_context := descriptor.merged({"player": descriptor.get("player", {}).merged(fight.player_snapshot(), true)}, true)
	task = session.create_task(task_context)
	if task != null:
		if &"hero_receiver" in task:
			task.hero_receiver = fight._receive_boss_hit
		if &"boss_receiver" in task:
			task.boss_receiver = fight.boss.damage
		_read_task_player()
		if &"boss" in task:
			fight.boss.position = task.boss.get("position", fight.boss.position)
			fight.boss.yaw = task.boss.get("yaw", fight.boss.yaw)
	stage = &"fight" if descriptor.has("leg") else &"intro"
	intro_time = 0.0
	end_time = 0.0
	locked = true
	orbit = Vector2.ZERO
	if not _load_leg_view(StringName(descriptor.get("arena", &"courtyard"))):
		hud.show_overlay("Assets base do duelo não foram importados.", false)
		set_physics_process(false)
		return
	_update_view(0)
	_update_camera(0)


func _load_leg_view(arena_id: StringName) -> bool:
	if arena_view != null:
		remove_child(arena_view)
		arena_view.queue_free()
	for model: Dictionary in models.values():
		remove_child(model.node)
		model.node.queue_free()
	models.clear()
	arena_view = _load_scene(arena_id)
	var courtyard := arena_id == &"courtyard" or arena_view == null
	if arena_view == null:
		arena_view = _load_scene("courtyard")
	if arena_view == null:
		return false
	add_child(arena_view)
	if courtyard:
		var surface := ShaderMaterial.new()
		surface.shader = CourtyardShader
		surface.set_shader_parameter(&"stone", load(SessionState.ASSETS + "world/tex/p/rock.webp"))
		surface.set_shader_parameter(&"floor_stone", load(SessionState.ASSETS + "world/tex/p/cobble.webp"))
		for mesh in arena_view.find_children("*", "MeshInstance3D", true, false):
			mesh.material_override = surface
	return _load_fighter("shinkai", fight.player_id) and _load_fighter("cronos", fight.boss.id, fight.boss.entry.get("fig"))


func _load_fighter(slot: String, id: StringName, figure: Variant = null) -> bool:
	var asset := id
	var model := _load_scene(asset)
	if model == null and (figure is String or figure is StringName):
		asset = StringName(figure)
		model = _load_scene(asset)
	if model == null:
		asset = StringName(slot)
		model = _load_scene(asset)
	if model == null:
		return false
	add_child(model)
	model.scale *= float(_duel_assets.fighters.get(asset, {}).get("scale", 1.0))
	models[slot] = {"node": model, "anim": _animation_player(model), "action": &"", "asset": asset}
	return true


func _physics_process(dt: float) -> void:
	if Input.is_action_just_pressed(&"pause_game") and stage != &"end":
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
		var stick := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
		var basis_forward := Vector3(sin(camera_yaw), 0, cos(camera_yaw))
		var basis_right := Vector3(-basis_forward.z, 0, basis_forward.x)
		var wish := basis_right * stick.x - basis_forward * stick.y
		var actions: Array[StringName] = []
		for action in [&"light", &"heavy", &"parry", &"dodge"]:
			if Input.is_action_just_pressed(action):
				actions.append(action)
		_step_encounter(dt, wish, stick, actions, Input.is_action_pressed(&"heavy"), Input.is_action_pressed(&"light"))
	else:
		end_time += dt
	_update_view(dt)
	_update_camera(dt)


func _step_encounter(dt: float, wish: Vector3, stick: Vector2, actions: Array[StringName], heavy: bool, light: bool) -> void:
	if not is_equal_approx(dt, Simulation.Boss.STEP):
		return
	var frozen := fight.hitstop > 0.0
	if task != null:
		_write_task_state(stick, light)
	for action in actions:
		if not frozen and task != null:
			if task.has_method(&"climb_input") and task.hud.get("cinematic", false):
				task.climb_input(action)
				continue
			if action == &"heavy" and task.has_method(&"strike_seal") and task.strike_seal():
				continue
			if task.has_method(&"interact") and task.interact(action):
				continue
		fight.queue_action(action)
	if frozen or task == null or not task.hud.get("cinematic", false):
		fight.step(dt, wish, heavy)
	for event in fight.boss.drain_feedback():
		encounter_feedback.emit(&"boss", event.kind, event.data)
	if task == null or stage != &"fight":
		return
	_write_task_state(stick, light)
	if not frozen:
		task.step(dt)
	_read_task_player()
	var next_leg := {}
	for event in task.drain_feedback():
		encounter_feedback.emit(&"task", event.kind, event.data)
		if event.kind == &"shift":
			next_leg = event.data.get("leg", event.data)
		elif event.kind == &"sirius_outside" and event.data.stage == &"return":
			fight.resume_after_task(event.data)
		elif event.kind == &"fight_start":
			if event.data.has("boss_wait"):
				fight.boss.wait = float(event.data.boss_wait)
			if event.data.has("queue"):
				fight.boss.queue = event.data.queue.duplicate()
	if not next_leg.is_empty():
		if session.shift_encounter(next_leg, {"player": _live_player()}):
			return
		encounter_feedback.emit(&"task", &"shift_rejected", next_leg)
	if task.is_finished():
		_finish(&"defeat" if task.result in [&"defeat", &"lost", &"invalid"] else &"victory")
	elif fight.player_hp <= 0.0:
		_finish(&"defeat")


func _live_player() -> Dictionary:
	var player: Dictionary = session.encounter.get("player", {})
	if task != null and &"player" in task:
		player = player.merged(task.player, true)
	return player.merged(fight.player_snapshot(), true)


func _write_task_state(stick := Vector2.ZERO, light := false) -> void:
	if &"player" in task:
		task.player = _live_player().merged({"flight_input": Vector2(stick.x, -stick.y), "flight_light": light}, true)
	if &"boss" in task:
		task.boss.merge({"position": fight.boss.position, "hp": fight.boss.hp, "max_hp": fight.boss.max_hp,
			"state": fight.boss.state, "attack": fight.boss.attack_id, "phase": fight.phase}, true)
	if &"boss_position" in task:
		task.boss_position = fight.boss.position


func _read_task_player() -> void:
	if &"player" in task:
		fight.apply_player(task.player)


func _boss_event(kind: StringName, data: Dictionary) -> void:
	if task == null:
		return
	if kind == &"damage" or kind == &"phase_changed":
		_write_task_state()
		if kind == &"damage":
			task.on_damage(fight.boss.id, data.damage, data)
		else:
			task.on_phase(data.index)
		_read_task_player()


func _player_hit(damage: float, details: Dictionary) -> void:
	if task != null:
		_write_task_state()
		task.on_damage(fight.player_id, damage, details)
		_read_task_player()


func _boss_effect(kind: StringName, data: Dictionary) -> void:
	if task != null and task.has_method(&"on_boss_effect"):
		_write_task_state()
		task.on_boss_effect(kind, data)
		_read_task_player()
		if kind == &"sirius_throw" and task.hud.get("cinematic", false):
			fight.boss.clear_hazards()
			fight.boss.cut_attack()
			fight.boss.velocity = Vector3.ZERO
			fight.boss.set_state(&"scene", &"hammer")


func _fight_finished(result: StringName) -> void:
	if task == null:
		_finish(result)
		return
	_write_task_state()
	if result == &"victory":
		task.on_kill(fight.boss.id, {"result": result})
	else:
		task.finish(result)
	_read_task_player()


func _resume() -> void:
	paused = false
	hud.hide_overlay()


func _load_scene(id: String) -> Node3D:
	var resource := SessionState.ASSETS + "duel/" + id + ".glb"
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
	_pose("shinkai", fight.player_position + Vector3.UP * fight.player_altitude, fight.player_yaw, fight.player_action, fight.player_age, fight.player_rate, end_time if fight.result == &"defeat" else 0.0)
	_pose("cronos", fight.boss_position + Vector3.UP * (fight.boss.altitude + fight.boss.leap_height), fight.boss_yaw, fight.boss_action, fight.boss_age, fight.boss_rate, end_time if fight.result == &"victory" else 0.0)
	hud.update_values(fight, dt)


func _pose(id: String, pos: Vector3, yaw: float, pose: StringName, age: float, rate: float, extra: float) -> void:
	var model: Dictionary = models[id]
	var node: Node3D = model.node
	node.position = pos
	node.rotation.y = yaw
	var anim: AnimationPlayer = model.anim
	var action := &"intro" if stage == &"intro" else pose
	if anim == null:
		return
	if not anim.has_animation(action):
		action = &"idle"
		if not anim.has_animation(action):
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
	pos.y = c.height + distance * 0.035 + orbit.y * 3.4 + fight.player_altitude
	var target := fight.player_position.lerp(fight.boss_position, minf(c.lookBias, 6 / maxf(distance, 1))) if locked else fight.player_position + facing * 2.5
	target.y = c.lookHeight + fight.player_altitude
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
	session.finish_encounter(result)
	if fight.boss.id == &"cronos":
		hud.show_overlay("Fim da hora" if result == &"victory" else "O tempo acabou", false)
	else:
		hud.show_overlay("Vitória" if result == &"victory" else "Derrota", false)
