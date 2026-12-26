extends Node3D

const Simulation := preload("res://scripts/combat/duel_state.gd")
const Hud := preload("res://scripts/ui/duel_hud.gd")
const ArenaStage := preload("res://scenes/arenas/arena_stage.tscn")
const BLADE_WINDOWS := {
	&"l1": Vector2(0.085, 0.22), &"l2": Vector2(0.075, 0.21), &"l3": Vector2(0.085, 0.22),
	&"l4": Vector2(0.13, 0.26), &"heavy": Vector2(0.33, 0.48), &"riposte": Vector2(0.10, 0.52),
}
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
var vfx: VfxManager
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
	fight = Simulation.new(data, duel, cronos)
	fight.feedback.connect(_feedback)
	fight.finished.connect(_finish)
	var arena := ArenaStage.instantiate() as ArenaLoader
	add_child(arena)
	var arena_id := str(Session.encounter.get("arena", "courtyard"))
	if arena.load_arena(arena_id).is_empty():
		hud.show_overlay("Arena não importada: " + arena_id, false)
		set_physics_process(false)
		return
	for id in ["shinkai", "cronos"]:
		var model := _load_scene(id)
		if model == null:
			hud.show_overlay("Modelo não importado: " + id, false)
			set_physics_process(false)
			return
		add_child(model)
		model.scale *= float(duel.fighters[id].scale)
		_dress_fighter(model, arena.materials, id == "shinkai")
		models[id] = {"node": model, "anim": _animation_player(model), "action": &""}
	vfx = VfxManager.new()
	vfx.name = "VfxManager"
	vfx.mood = arena.mood_controller
	add_child(vfx)
	for id in models:
		vfx.register_fighter(StringName(id), models[id].node, duel.fighters[id].get("blade", {}))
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
	_update_vfx(dt)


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


func _dress_fighter(model: Node3D, materials: ArtMaterials, hero: bool) -> void:
	var fighter := materials.create_material(&"cel_fighter", {&"hero_photos": hero})
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null:
			continue
		for surface in mesh.mesh.get_surface_count():
			var source := mesh.get_active_material(surface) as BaseMaterial3D
			if source != null and source.albedo_texture != null:
				var face := materials.create_material(&"cel_fighter", {
					&"face_texture": source.albedo_texture, &"has_face_texture": true, &"body_folds": false,
				})
				face.next_pass = null
				mesh.set_surface_override_material(surface, face)
			else:
				mesh.set_surface_override_material(surface, fighter)
	var footprint := PlaneMesh.new()
	footprint.size = Vector2(1.35, 1.05)
	var shadow := MeshInstance3D.new()
	shadow.name = "ContactShadow"
	shadow.mesh = footprint
	shadow.position.y = 0.018
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.material_override = materials.create_material(&"contact_shadow")
	model.add_child(shadow)


func _update_view(dt: float) -> void:
	_pose("shinkai", fight.player_position, fight.player_yaw, fight.player_action, fight.player_age, fight.player_rate, end_time if fight.result == &"defeat" else 0.0)
	_pose("cronos", fight.boss_position, fight.boss_yaw, fight.boss_action, fight.boss_age, fight.boss_rate, end_time if fight.result == &"victory" else 0.0)
	hud.update_values(fight, dt)


func _update_vfx(dt: float) -> void:
	var hero_swing := &""
	var boss_swing := &""
	var boss_painted := false
	if stage == &"fight":
		var window: Vector2 = BLADE_WINDOWS.get(fight.player_action, Vector2(-1, -1))
		var player_time := fight.player_age * fight.player_rate
		if player_time >= window.x and player_time <= window.y:
			hero_swing = fight.player_action
		var boss_time := fight.boss_age * fight.boss_rate
		var move: Dictionary = fight.attacks.get(fight.boss_action, {})
		var hits: Array = move.get("hits", [])
		for i in hits.size():
			var hit: Dictionary = hits[i]
			if hit.s.type != "circle" and boss_time > hit.t - 0.17 and boss_time < hit.t + 0.08:
				boss_swing = StringName("%s_%d" % [fight.boss_action, i])
				boss_painted = bool(hit.get("big", false)) or bool(hit.get("heavy", false)) or bool(hit.get("fin", false))
				break
	vfx.sample_fighter(&"shinkai", hero_swing, hero_swing in [&"heavy", &"riposte"], camera.global_position, dt)
	vfx.sample_fighter(&"cronos", boss_swing, boss_painted, camera.global_position, dt)
	vfx.step(dt)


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
	if vfx != null:
		var player := to_global(fight.player_position + Vector3.UP * 1.1)
		var boss := to_global(fight.boss_position + Vector3.UP * 1.2)
		var contact := player.lerp(boss, 0.46)
		if kind in [&"light_hit", &"heavy_hit", &"break"]:
			contact = boss.move_toward(player, 0.36)
		elif kind == &"hurt":
			contact = player.move_toward(boss, 0.30)
		vfx.feedback(kind, contact, boss)
	if audio != null and foley.get(kind) != null:
		audio.stream = foley[kind]
		audio.play()


func _finish(result: StringName) -> void:
	stage = &"end"
	Session.finish_encounter(result)
	hud.show_overlay("Fim da hora" if result == &"victory" else "O tempo acabou", false)
