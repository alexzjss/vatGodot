extends Node3D

const Simulation := preload("res://scripts/combat/duel_state.gd")
const Hud := preload("res://scripts/ui/duel_hud.gd")
const Rig := preload("res://scripts/characters/rig.gd")
const Sway := preload("res://scripts/characters/sway.gd")
const Animator := preload("res://scripts/anim/pose_animator.gd")
const Pose := preload("res://scripts/anim/pose.gd")
const Hero := preload("res://scripts/anim/hero_poses.gd")
const HAIR_SHAPES := [&"HairSwayX", &"HairSwayY", &"HairSwayZ"]
const HAIR_MORPH_METRES := 0.1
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
	if data.is_empty() or duel.is_empty() or cronos.is_empty():
		hud.show_overlay("Assets ausentes. Execute tools/convert_assets.mjs e importe o projeto.", false)
		set_physics_process(false)
		return
	var party: Array = Session.encounter.get("party", [&"shinkai"])
	if party.is_empty() or not party.all(func(id: StringName) -> bool: return id in Simulation.Trio.TEAM):
		hud.show_overlay("Elenco indisponível neste duelo.", false)
		set_physics_process(false)
		return
	var use_new_combat := party != [&"shinkai"]
	var roster := Session.read_data("data/roster.json") if use_new_combat else {}
	if use_new_combat and roster.is_empty():
		hud.show_overlay("Dados do trio ausentes. Execute tools/convert_assets.mjs.", false)
		set_physics_process(false)
		return
	fight = Simulation.new(data, duel, cronos, roster, party)
	if use_new_combat and fight.trio == null:
		hud.show_overlay("Dados do elenco inválidos.", false)
		set_physics_process(false)
		return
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
	var poses := Hero.new(Session.read_data("data/actors.json"))
	for member in fight.party_ids + [&"cronos"]:
		var id := String(member)
		var model := _load_scene(id)
		var anim := _animation_player(model) if model != null else null
		if anim == null or not duel.fighters.has(id):
			hud.show_overlay("Modelo não importado: " + id, false)
			if model != null:
				model.free()
			set_physics_process(false)
			return
		add_child(model)
		model.scale *= float(duel.fighters[id].scale)
		models[id] = {"node": model, "anim": anim, "action": &"", "loops": duel.fighters[id].loops}
		if id != "cronos" and not _setup_hero(models[id], member, poses, duel.fighters[id]):
			hud.show_overlay("Rig do herói não importado: " + id, false)
			set_physics_process(false)
			return
	_lighting(duel.mood)
	camera = Camera3D.new()
	camera.fov = fight.tune.camera.fov
	camera.current = true
	add_child(camera)
	if DisplayServer.get_name() != "headless":
		audio = AudioStreamPlayer.new()
		add_child(audio)
		for kind in FOLEY:
			foley[kind] = load(Session.ASSETS + "sounds/" + FOLEY[kind] + ".mp3")
	_update_view(0)
	_update_camera(0)


func _physics_process(dt: float) -> void:
	if Input.is_action_just_pressed(&"pause_game") and stage != &"end":
		if paused:
			_resume()
		else:
			paused = true
			hud.show_overlay("Pausa", true)
	if paused:
		return
	var pose_dt := dt
	if stage == &"intro":
		intro_time += dt
		if intro_time >= 2.4:
			stage = &"fight"
	elif stage == &"fight":
		if Input.is_action_just_pressed(&"lock_target"):
			locked = not locked
		for action in [&"swap_next", &"light", &"heavy", &"parry", &"dodge", &"flask", &"skill", &"forma", &"ultimate"]:
			if Input.is_action_just_pressed(action):
				fight.queue_action(action)
		var stick := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
		var basis_forward := Vector3(sin(camera_yaw), 0, cos(camera_yaw))
		var basis_right := Vector3(-basis_forward.z, 0, basis_forward.x)
		var wish := basis_right * stick.x - basis_forward * stick.y
		var before := fight.clock
		fight.step(dt, wish, Input.is_action_pressed(&"heavy"), Input.is_action_pressed(&"charge"))
		pose_dt = fight.clock - before
	else:
		end_time += dt
	_update_view(dt, pose_dt)
	_update_camera(dt)


func _resume() -> void:
	paused = false
	hud.hide_overlay()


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


func _setup_hero(model: Dictionary, id: StringName, poses: Hero, data: Dictionary) -> bool:
	var node: Node3D = model.node
	var skeleton := node.find_child("Skeleton3D", true, false) as Skeleton3D
	var rest := Rig.skeleton_rest(skeleton) if skeleton != null else {}
	var moves := StringName(data.get("moves", ""))
	var clips := poses.clips(id, moves)
	if not rest.has_all(Rig.BONES) or clips.is_empty():
		return false
	var animator := Animator.new(poses.stance(id, moves), poses.locomotion_style(id, moves))
	animator.weight = true
	animator.size = data.scale
	animator.snap = fight.tune.anim.snap
	var weapon := node.find_child("weapon", true, false) as Node3D
	var hair := skeleton.get_node_or_null("body") as MeshInstance3D
	var indices := PackedInt32Array()
	if hair != null:
		for shape in HAIR_SHAPES:
			indices.append(hair.find_blend_shape_by_name(shape))
	var anim: AnimationPlayer = model.anim
	anim.stop()
	anim.active = false
	model.merge({"skeleton": skeleton, "rig": Rig.new(rest, data.scale, data.get("lift", 0.0)),
		"animator": animator, "sway": Sway.new(id, fight.tune.hair), "clips": clips, "plant": {},
		"weapon": weapon, "weapon_scale": weapon.scale if weapon != null else Vector3.ONE,
		"hair": hair, "hair_indices": indices, "pose_cursor": 0.0})
	return true


func _update_view(dt: float, pose_dt: float = 0.0) -> void:
	var extra := end_time if fight.result == &"defeat" else 0.0
	if fight.trio == null:
		var action := fight.player_action
		var locomotion := action in [&"idle", &"run"]
		_pose_hero(models.shinkai, {"position": fight.player_position, "yaw": fight.player_yaw,
			"action": action, "age": fight.player_age, "rate": fight.player_rate, "velocity": fight.velocity,
			"locomotion": locomotion, "stance": &"move" if locomotion else action}, extra, pose_dt)
	else:
		for id in fight.hero_states:
			_pose_hero(models[id], fight.hero_states[id], extra, pose_dt)
	_pose("cronos", fight.boss_position, fight.boss_yaw, fight.boss_action, fight.boss_age, fight.boss_rate, end_time if fight.result == &"victory" else 0.0)
	hud.update_values(fight, dt)


func _pose_hero(model: Dictionary, state: Dictionary, extra: float, dt: float) -> void:
	var node: Node3D = model.node
	node.position = state.position
	node.rotation.y = state.yaw
	var animator: Animator = model.animator
	var action: StringName = &"intro" if stage == &"intro" else state.action
	var clip: Dictionary = {} if stage != &"intro" and state.locomotion else model.clips.get(action, {})
	var cursor: float = intro_time if stage == &"intro" else (state.age + extra) * state.rate
	if action != model.action or clip.is_empty() != animator.animation.is_empty() or (not clip.is_empty() and cursor < model.pose_cursor - 0.0001):
		if clip.is_empty():
			animator.stop()
		else:
			animator.play(clip, {"blend": 0.02} if model.action == &"" else {})
	model.action = action
	model.pose_cursor = cursor
	if not clip.is_empty():
		animator.rate = state.rate
		animator.time = cursor - dt * animator.rate
	var speed: float = fight.tune.player.run
	var local_velocity := Basis(Vector3.UP, -float(state.yaw)) * Vector3(state.velocity)
	var pose := animator.update(dt, local_velocity.x, local_velocity.z, speed)
	var rig: Rig = model.rig
	var grounded: bool = stage == &"fight" and state.position.y <= 0.0 and state.velocity.length() < fight.tune.plant.fast
	var can_plant: bool = state.stance in [&"move", &"attack", &"l1", &"l2", &"l3", &"l4", &"heavy",
		&"parry", &"parryHit", &"riposte", &"hurt", &"exec"]
	pose = Pose.plant(model.plant, pose, state.position, state.yaw, rig.model_scale, dt, grounded and can_plant, fight.tune.plant.most)
	if not rig.apply_pose(model.skeleton, pose, state.position, state.yaw, dt):
		return
	if model.weapon != null:
		model.weapon.global_transform = rig.weapon.scaled_local(model.weapon_scale)
	_pose_hair(model, rig.world("head"), dt)


func _pose_hair(model: Dictionary, head: Transform3D, dt: float) -> void:
	var sway: Sway = model.sway
	var offset := head.basis.inverse() * sway.update(dt, head) / HAIR_MORPH_METRES
	for axis in model.hair_indices.size():
		var index: int = model.hair_indices[axis]
		if index >= 0:
			model.hair.set_blend_shape_value(index, offset[axis])


func _pose(id: String, pos: Vector3, yaw: float, pose: StringName, age: float, rate: float, extra: float) -> void:
	var model: Dictionary = models[id]
	var node: Node3D = model.node
	node.position = pos
	node.rotation.y = yaw
	var anim: AnimationPlayer = model.anim
	var action := &"intro" if stage == &"intro" else pose
	if not anim.has_animation(action):
		action = &"idle"
	if model.action != action:
		anim.play(action)
		anim.advance(0.0)
		anim.pause()
		model.action = action
	var clip := anim.get_animation(action)
	var cursor := intro_time if stage == &"intro" else (age + extra) * rate
	var sample_time := fposmod(cursor, clip.length) if action in model.loops else minf(cursor, clip.length)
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
	hud.show_overlay("Fim da hora" if result == &"victory" else "O tempo acabou", false)
