extends Node3D

const Simulation := preload("res://scripts/combat/duel_state.gd")
const SessionState := preload("res://scripts/core/session.gd")
const Hud := preload("res://scripts/ui/duel_hud.gd")
const ArenaStage := preload("res://scenes/arenas/arena_stage.tscn")
const Land := preload("res://scripts/world/land.gd")
const Structures := preload("res://scripts/world/structures.gd")
const BLADE_WINDOWS := {
	&"l1": Vector2(0.085, 0.22), &"l2": Vector2(0.075, 0.21), &"l3": Vector2(0.085, 0.22),
	&"l4": Vector2(0.13, 0.26), &"heavy": Vector2(0.33, 0.48), &"riposte": Vector2(0.10, 0.52),
}
const Rig := preload("res://scripts/characters/rig.gd")
const Sway := preload("res://scripts/characters/sway.gd")
const Animator := preload("res://scripts/anim/pose_animator.gd")
const Pose := preload("res://scripts/anim/pose.gd")
const Hero := preload("res://scripts/anim/hero_poses.gd")
const HAIR_SHAPES := [&"HairSwayX", &"HairSwayY", &"HairSwayZ"]
const HAIR_MORPH_METRES := 0.1
const Options := preload("res://scripts/progress/options_store.gd")
const AudioEngine := preload("res://scripts/audio/audio_engine.gd")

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
var vfx: VfxManager
var camera_yaw := PI
var camera_look := Vector3.ZERO
var orbit := Vector2.ZERO
var models: Dictionary
var audio: AudioEngine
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
	hud.options_closed.connect(_apply_sfx_volume)
	if _tuning.is_empty() or _duel_assets.is_empty():
		hud.show_overlay("Assets ausentes. Execute tools/convert_assets.mjs e importe o projeto.", false)
		set_physics_process(false)
		return
	camera = Camera3D.new()
	camera.fov = _tuning.tune.camera.fov
	camera.current = true
	add_child(camera)
	audio = AudioEngine.new()
	add_child(audio)
	audio.start()
	_apply_sfx_volume()
	session.encounter_shifted.connect(_enter_leg)
	_enter_leg(session.encounter)


func _exit_tree() -> void:
	if is_instance_valid(audio):
		audio.music(-1)
	if is_instance_valid(session) and session.encounter_shifted.is_connected(_enter_leg):
		session.encounter_shifted.disconnect(_enter_leg)


func _enter_leg(descriptor: Dictionary) -> void:
	descriptor = SessionState.DEFAULT_DUEL.merged(descriptor, true)
	var roster_data := session.read_data("data/roster.json")
	var roster := Simulation.Roster.new(roster_data, _tuning)
	var party: Variant = descriptor.party
	if not party is Array or party.is_empty() or not party.all(func(id: Variant) -> bool:
		return (id is String or id is StringName) and not roster.get_hero(StringName(id)).is_empty()
	):
		fight = null
		hud.show_overlay("Elenco indisponível neste duelo.", false)
		set_physics_process(false)
		return
	var catalog := session.boss_catalog if not session.boss_catalog.ids().is_empty() else null
	fight = Simulation.new(_tuning, _duel_assets, {}, descriptor, catalog, roster_data)
	fight.retain_feedback = true
	fight.feedback.connect(_feedback)
	fight.player_hit.connect(_player_hit)
	fight.finished.connect(_fight_finished)
	fight.boss.feedback.connect(_boss_event)
	fight.boss.encounter_hook = _boss_effect
	audio.theme = String(fight.boss.id)
	if descriptor.get("mode") == &"wild" and descriptor.has("encounter_id"):
		audio.theme = "wildfight"
	if descriptor.has("leg"):
		audio.music(fight.phase + 1)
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
		if task.has_method(&"update_world"):
			var at: Vector3 = descriptor.get("world_position", fight.player_position)
			task.update_world({"position": at, "region": Land.region(at.x, at.z),
				"ground_probe": _ground_probe})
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
	if is_instance_valid(vfx):
		remove_child(vfx)
		vfx.queue_free()
	if is_instance_valid(arena_view):
		remove_child(arena_view)
		arena_view.queue_free()
	for model: Dictionary in models.values():
		remove_child(model.node)
		model.node.queue_free()
	models.clear()
	var arena := ArenaStage.instantiate() as ArenaLoader
	arena_view = arena
	add_child(arena)
	if arena_id in [&"wild", &"land"] or session.encounter.get("mode") == &"wild":
		var at: Vector3 = session.encounter.get("world_position", Vector3.ZERO)
		var ground := Structures.build([Structures.chunk_at(at.x, at.z)]) if arena_id in [&"wild", &"land"] else Structures.zone(String(arena_id))
		if ground == null:
			return false
		arena.add_child(ground)
		ground.position = -at
	else:
		if arena.load_arena(String(arena_id)).is_empty():
			return false
		fight.radius = arena.radius
	fight.boss.arena_radius = fight.radius
	if fight.trio != null:
		fight.trio.arena_radius = fight.radius - 0.3
	var poses := Hero.new(session.read_data("data/actors.json"))
	for member in fight.party_ids:
		if not _load_fighter(String(member), member, null, arena.materials, poses):
			return false
	if not _load_fighter("cronos", fight.boss.id, fight.boss.entry.get("fig"), arena.materials, poses):
		return false
	vfx = VfxManager.new()
	vfx.name = "VfxManager"
	vfx.mood = arena.mood_controller
	add_child(vfx)
	for id in models:
		vfx.register_fighter(StringName(id), models[id].node, models[id].get("blade", {}))
	return true


func _ground_probe(point: Vector3) -> Vector3:
	return Vector3(point.x, Land.floor(point.x, point.z), point.z)


func _load_fighter(slot: String, id: StringName, figure: Variant, materials: ArtMaterials, poses: Hero) -> bool:
	var asset := String(id)
	var model := _load_scene(asset)
	if model == null and (figure is String or figure is StringName):
		asset = String(figure)
		model = _load_scene(asset)
	if model == null:
		return false
	add_child(model)
	var data: Dictionary = _duel_assets.fighters.get(asset, {})
	model.scale *= float(data.get("scale", 1.0))
	_dress_fighter(model, materials, slot != "cronos")
	models[slot] = {"node": model, "anim": _animation_player(model), "action": &"", "asset": asset,
		"loops": data.get("loops", ["idle", "run"]), "blade": data.get("blade", {})}
	if slot != "cronos" and not data.is_empty():
		return _setup_hero(models[slot], id, poses, data)
	return true


func _physics_process(dt: float) -> void:
	var capture_blocks_pause := hud.blocks_pause_toggle()
	if not capture_blocks_pause and Input.is_action_just_pressed(&"pause_game") and stage != &"end":
		if paused:
			_resume()
		else:
			_pause()
	if paused:
		return
	var pose_dt := dt
	if stage == &"intro":
		intro_time += dt
		if intro_time >= 2.4:
			stage = &"fight"
			audio.music(fight.phase + 1)
	elif stage == &"fight":
		if Input.is_action_just_pressed(&"lock_target"):
			locked = not locked
		var stick := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
		var basis_forward := Vector3(sin(camera_yaw), 0, cos(camera_yaw))
		var basis_right := Vector3(-basis_forward.z, 0, basis_forward.x)
		var wish := basis_right * stick.x - basis_forward * stick.y
		var actions: Array[StringName] = []
		for action in [&"light", &"heavy", &"parry", &"dodge", &"swap_next", &"flask", &"skill", &"forma", &"ultimate"]:
			if Input.is_action_just_pressed(action):
				actions.append(action)
		var before := fight.clock
		_step_encounter(dt, wish, stick, actions, Input.is_action_pressed(&"heavy"), Input.is_action_pressed(&"light"))
		pose_dt = fight.clock - before
	else:
		end_time += dt
	_update_view(dt, pose_dt)
	_update_camera(dt)
	_update_vfx(dt)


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
		fight.step(dt, wish, heavy, Input.is_action_pressed(&"charge"))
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
	if is_instance_valid(vfx):
		var origin: Vector3 = data.get("position", fight.boss_position)
		var target: Vector3 = data.get("target_position", fight.player_position)
		match kind:
			&"phase_changed":
				vfx.play(&"aura", origin, target)
			&"leap_landed":
				vfx.play(&"dust_ring", origin, target)
			&"blink":
				vfx.play(&"smoke", origin, target)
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


func _pause() -> void:
	paused = true
	audio.set_process(false)
	hud.show_overlay("Pausa", true)


func _resume() -> void:
	paused = false
	audio.set_process(true)
	hud.hide_overlay()
	_apply_sfx_volume()


func _apply_sfx_volume() -> void:
	if audio == null:
		return
	var sfx := float(Options.load_options().get("sfx", 0.8))
	audio.set_volume("sfx", sfx)
	audio.set_volume("music", float(Options.load_options().get("mus", 0.55)))


func _load_scene(id: String) -> Node3D:
	var cast: Dictionary = session.read_data("data/story.json").get("actors", {})
	var spec: Dictionary = cast.get(id, {})
	var paths := ["duel/%s.glb" % id]
	if spec.has("mesh"):
		paths.append("story/actors/%s.glb" % spec.mesh)
	paths.append("fighters/%s/model.glb" % spec.get("body", id))
	for path in paths:
		var resource: String = SessionState.ASSETS + path
		if ResourceLoader.exists(resource, "PackedScene"):
			return (load(resource) as PackedScene).instantiate()
	return null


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
		_pose_hero(models.shinkai, {"position": fight.player_position + Vector3.UP * fight.player_altitude, "yaw": fight.player_yaw,
			"action": action, "age": fight.player_age, "rate": fight.player_rate, "velocity": fight.velocity,
			"locomotion": locomotion, "stance": &"move" if locomotion else action}, extra, pose_dt)
	else:
		for id in fight.hero_states:
			var state: Dictionary = fight.hero_states[id]
			if models[id].has("rig"):
				_pose_hero(models[id], state, extra, pose_dt)
			else:
				_pose(id, state.position, state.yaw, state.action, state.age, state.rate, extra)
	_pose("cronos", fight.boss_position + Vector3.UP * (fight.boss.altitude + fight.boss.leap_height), fight.boss_yaw, fight.boss_action, fight.boss_age, fight.boss_rate, end_time if fight.result == &"victory" else 0.0)
	hud.update_values(fight, dt)
	hud.update_objectives(task.objectives if task != null else {})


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
		var move: Dictionary = fight.boss.current_attack
		var hits: Array = move.get("hits", [])
		for i in hits.size():
			var hit: Dictionary = hits[i]
			if hit.has("s") and hit.s.type != "circle" and boss_time > hit.t - 0.17 and boss_time < hit.t + 0.08:
				boss_swing = StringName("%s_%d" % [fight.boss_action, i])
				boss_painted = bool(hit.get("big", false)) or bool(hit.get("heavy", false)) or bool(hit.get("fin", false))
				break
	vfx.sample_fighter(fight.active_hero_id, hero_swing, hero_swing in [&"heavy", &"riposte"], camera.global_position, dt)
	vfx.sample_fighter(&"cronos", boss_swing, boss_painted, camera.global_position, dt)
	vfx.step(dt)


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
	pos.y = c.height + distance * 0.035 + orbit.y * 3.4 + fight.player_altitude
	var target := fight.player_position.lerp(fight.boss_position, minf(c.lookBias, 6 / maxf(distance, 1))) if locked else fight.player_position + facing * 2.5
	target.y = c.lookHeight + fight.player_altitude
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
	if audio != null:
		if kind == &"phase":
			audio.music(fight.phase + 1)
			audio.sting("phase")
		else:
			audio.feedback(kind)


func _finish(result: StringName) -> void:
	stage = &"end"
	if audio != null:
		var victory := result == &"victory"
		audio.music(4 if victory else -1)
		audio.sting("win" if victory else "lose")
	session.finish_encounter(result)
	if result == &"defeat":
		hud.show_defeat(fight.active_hero_id)
	else:
		hud.show_overlay("Fim da hora" if fight.boss.id == &"cronos" else "Vitória", false)
