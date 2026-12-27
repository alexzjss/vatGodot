extends Node3D

signal encounter_requested(descriptor: Dictionary)
signal exploration_audio_changed(battle: int, zone: String)

const Task = preload("res://scripts/world/task.gd")
const Dungeons = preload("res://scripts/world/dungeons.gd")
const Rooms = preload("res://scripts/world/rooms.gd")
const Land = preload("res://scripts/world/land.gd")
const Great = preload("res://scripts/world/great.gd")
const Structures = preload("res://scripts/world/structures.gd")
const Trees = preload("res://scripts/world/trees.gd")
const ChapterSpots = preload("res://scripts/world/chapterspots.gd")
const FieldCombat = preload("res://scripts/world/field_combat.gd")
const StoryFlow = preload("res://scripts/story/flow.gd")
const Props = preload("res://scripts/world/props.gd")
const Progress = preload("res://scripts/world/progress.gd")
const Travel = preload("res://scripts/world/travel.gd")
const Life = preload("res://scripts/world/life.gd")
const Secrets = preload("res://scripts/world/secrets.gd")
const Weather = preload("res://scripts/world/sky.gd")
const Ambience = preload("res://scripts/world/ambience.gd")
const Data = preload("res://scripts/world/data.gd")
const Finds = preload("res://scripts/world/finds.gd")
const Save = preload("res://scripts/world/save.gd")
const Road = preload("res://scripts/world/road.gd")
const TacMap = preload("res://scenes/world/tacmap.tscn")
const Visual := preload("res://scripts/characters/fighter_visual.gd")
const HeroPoses := preload("res://scripts/anim/hero_poses.gd")
const AIR := preload("res://shaders/wild_air.gdshader")
const FAR_BLUR := preload("res://shaders/wild_distance.gdshader")
const WildHUD := preload("res://scripts/ui/wild_hud.gd")
const YAW_OFFSET = PI / 8
const TOOLS = {"raio": "Descarga", "rifle": "Rifle de Caça", "carretel": "Carretel de Cobre",
	"corrosao": "Corrosão", "sal": "Pedra de Sal", "teia": "Teia de Aura", "lampiao": "Lampião Azul",
	"vento": "Vento", "corda": "Gancho", "picareta": "Picareta", "botas": "Botas de Ferro"}

@export var save_path := "user://vat-wild.json"
@export var persistent := true
@export_range(0, 2) var terrain_radius := 1

@onready var player: CharacterBody3D = $Jogador
@onready var camera: Camera3D = $Camera
@onready var lamp_light: OmniLight3D = $Lampiao
@onready var prompt: Label = $Interface/Margem/Texto/Acao
@onready var status: Label = $Interface/Margem/Texto/Estado
var avatar: Dictionary
var avatar_id: StringName
var air: MultiMeshInstance3D
var distance_filter: MeshInstance3D
var grass: Node3D
var grass_center := Vector2.INF
var wild_hud := WildHUD.new()
var _avatar_tune: Dictionary

var task: Task
var life := Life.new()
var terrain: Node3D
var zone_geometry: Node3D
var sites_root: Node3D
var animals_root: Node3D
var site_nodes := {}
var animal_nodes := {}
var horse_nodes := {}
var ally_nodes := {}
var wire_root: Node3D
var pit_bridge: Node3D
var scene_cell := Vector2i.MAX
var nearby: Array = []
var option_index := 0
var tool_index := 0
var steps := 0
var hour := 0.4
var rain := 0.0
var clock := 0.0
var shot_left := 0.0
var shot := Vector3.ZERO
var message := ""
var message_until := 0.0
var camera_yaw := 0.0
var camera_pitch := 0.38
var _dirty := false
var _shown_wire: Array = []
var session: Node
var story_flow: StoryFlow
var skirmish: FieldCombat
var skirmish_origin := Vector3.ZERO
var enemy_models: Array[Dictionary] = []
var resume_state := {}
var encounter_result: StringName
var tactical_map: Control


func _ready() -> void:
	session = get_node_or_null("/root/Session")
	var spawn: Vector3
	if resume_state.is_empty():
		task = Task.new(save_path, session, persistent)
		hour = task.state.time
		spawn = task.camp_start()
		camera_yaw = task.travel.yaw
		var trail: Dictionary = task.state.trail
		if trail.has_all(["at", "yaw", "zone", "back"]):
			task.change_zone(trail.zone)
			task.back = Data.point(trail.back)
			spawn = Data.point(trail.at)
			camera_yaw = trail.yaw
			task.state.trail = {}
	else:
		task = resume_state.task
		life = resume_state.life
		hour = task.state.time
		persistent = resume_state.persistent
		clock = resume_state.clock
		rain = resume_state.rain
		tool_index = resume_state.tool
		camera_yaw = resume_state.camera_yaw
		camera_pitch = resume_state.camera_pitch
		spawn = resume_state.position
		task.state.trail = {}
		_finish_encounter(encounter_result)
	task.secrets.solved.connect(_solved)
	task.secrets.cue.connect(_cue)
	task.field.encounter_requested.connect(_on_encounter_requested)
	task.field.skirmish_started.connect(_start_skirmish)
	_show_zone(spawn)
	if resume_state.is_empty():
		_place(spawn, camera_yaw)
	else:
		player.position = spawn
		player.velocity = resume_state.velocity
		resume_state = {}
	_update_camera(1.0)
	$Interface.add_child(wild_hud)
	_refresh_sky(player.position)
	_update_avatar(0.0, Vector3.ZERO)
	_update_company(0.0)
	_refresh_hud()
	$Interface/Margem/Texto/Mapa.pressed.connect(_toggle_map)


func _on_encounter_requested(descriptor: Dictionary) -> void:
	exploration_audio_changed.emit(1, task.zone)
	descriptor["world_position"] = player.position
	if task.field.battle:
		_remember_exploration()
	encounter_requested.emit(descriptor)


func _remember_exploration() -> void:
	session.world_state = {
		"task": task, "life": life, "persistent": persistent,
		"position": player.position, "velocity": player.velocity,
		"camera_yaw": camera_yaw, "camera_pitch": camera_pitch,
		"clock": clock, "rain": rain, "tool": tool_index,
	}


func _exit_tree() -> void:
	if persistent and task != null:
		task.save_game.persist()
	if task != null:
		task.field.encounter_requested.disconnect(_on_encounter_requested)
		task.field.skirmish_started.disconnect(_start_skirmish)


func _solved(_id: String, at: Vector3) -> void:
	shot = at
	shot_left = 2.2
	_dirty = true
	_tell("Algo mudou.")
	_notify_tones([523, 659, 784, 1046], 0.12)


func _cue(_id: String, tones: Array) -> void:
	_notify_tones(tones, 0.65)


func _notify_tones(tones: Array, spacing: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 16000
	var frames := int((spacing * (tones.size() - 1) + 0.38) * stream.mix_rate)
	var samples := PackedByteArray()
	samples.resize(frames * 2)
	for i in frames:
		var t := float(i) / stream.mix_rate
		var sum := 0.0
		for n in tones.size():
			var age := t - n * spacing
			if age >= 0.0 and age < 0.38:
				sum += sin(TAU * tones[n] * age) * exp(-age * 12) * minf(1.0, age * 200)
		samples.encode_s16(i * 2, roundi(sum * 3200))
	stream.data = samples
	var audio := AudioStreamPlayer.new()
	audio.stream = stream
	audio.finished.connect(audio.queue_free)
	add_child(audio)
	audio.play()


func _tell(text: String) -> void:
	message = text
	message_until = clock + 4


func _finish_encounter(result: StringName) -> void:
	task.field.finish(result, task.state)
	_dirty = true


func _place(at: Vector3, yaw: float) -> void:
	player.position = at
	player.position.y = _floor(at.x, at.z) + 0.06
	player.velocity = Vector3.ZERO
	task.travel.yaw = yaw
	camera_yaw = yaw


func _floor(x: float, z: float) -> float:
	if task.zone == "land":
		return Land.floor(x, z)
	if Dungeons.DUNGEONS.has(task.zone):
		return Dungeons.height(task.zone, x, z, Dungeons.POOL.deep if task.travel.iron else Dungeons.POOL.float)
	if Great.DEEP.has(task.zone):
		return Great.deep_height(task.zone, x, z)
	if task.zone == "domino":
		return Great.domino_height(z)
	return 0.0


func _show_zone(at: Vector3) -> void:
	exploration_audio_changed.emit(0, task.zone)
	if is_instance_valid(terrain):
		remove_child(terrain)
		terrain.queue_free()
	if is_instance_valid(zone_geometry):
		remove_child(zone_geometry)
		zone_geometry.queue_free()
	for child in [sites_root, animals_root, wire_root]:
		if is_instance_valid(child):
			remove_child(child)
			child.queue_free()
	site_nodes.clear()
	animal_nodes.clear()
	horse_nodes.clear()
	ally_nodes.clear()
	_shown_wire.clear()
	pit_bridge = null
	sites_root = Node3D.new()
	sites_root.name = "Segredos"
	add_child(sites_root)
	animals_root = Node3D.new()
	animals_root.name = "Vida"
	add_child(animals_root)
	wire_root = Node3D.new()
	wire_root.name = "Estacas"
	add_child(wire_root)
	$LuzInterior.visible = task.zone != "land"
	zone_geometry = null
	terrain = null
	if is_instance_valid(grass):
		remove_child(grass)
		grass.queue_free()
		grass = null
		grass_center = Vector2.INF
	scene_cell = Vector2i.MAX
	if task.zone == "land":
		_stream(at)
	else:
		zone_geometry = Structures.zone(task.zone)
		if zone_geometry != null:
			add_child(zone_geometry)
			_update_doors()
	if is_instance_valid(air):
		air.visible = task.zone == "land"
	if is_instance_valid(distance_filter):
		distance_filter.visible = task.zone == "land"
	shot_left = 0.0
	nearby.clear()
	option_index = 0


func _stream(at: Vector3) -> void:
	_stream_grass(Vector2(at.x, at.z))
	var cell := Structures.chunk_at(at.x, at.z)
	if cell == scene_cell:
		return
	if is_instance_valid(terrain):
		remove_child(terrain)
		terrain.queue_free()
	var cells: Array[Vector2i] = [cell]
	for z in range(-terrain_radius, terrain_radius + 1):
		for x in range(-terrain_radius, terrain_radius + 1):
			if x != 0 or z != 0:
				cells.append(cell + Vector2i(x, z))
	terrain = Structures.build(cells, hour, Vector2(at.x, at.z))
	add_child(terrain)
	scene_cell = cell


func _stream_grass(at: Vector2) -> void:
	if DisplayServer.get_name() == "headless" or grass_center.distance_to(at) < 10.0:
		return
	grass_center = at
	if is_instance_valid(grass):
		remove_child(grass)
		grass.queue_free()
	grass = Node3D.new()
	grass.name = "Capim"
	add_child(grass)
	Trees.grass(grass, at)


func _refresh_sky(p: Vector3) -> void:
	if not is_instance_valid(terrain):
		return
	var sky := terrain.get_node_or_null("Ceu")
	if sky == null:
		return
	var env: Environment = sky.get_child(0).environment
	var sun: DirectionalLight3D = sky.get_child(1)
	var climate := Ambience.climate(p.x, p.z, hour)
	var options := Ambience.weathers(p.x, p.z)
	rain = 0.65 if "rain" in options and fposmod(clock + 80, 220) > 165 else 0.0
	Weather.update_light(env, sun, hour, climate.mist, rain)
	Weather.update_scenery(terrain.get_meta(&"scenery_materials"), sun, hour, rain, climate.mist, climate.far)
	var under_roof := Land.covered(p.x, p.z)
	sun.shadow_enabled = not under_roof
	if under_roof:
		sun.light_energy *= 0.28
		env.ambient_light_color = env.ambient_light_color.lerp(Color("#b1a49b"), 0.5)
	var dome := sky.get_node_or_null("Exterior") as SkyRig
	if dome != null:
		Weather.update_dome(dome, sun, hour)
		if air == null:
			_create_atmosphere()
		var air_material := air.material_override as ShaderMaterial
		var spec: Dictionary = climate.air
		air_material.set_shader_parameter(&"air_color", Vector3(spec.c[0], spec.c[1], spec.c[2]))
		air_material.set_shader_parameter(&"fall", float(spec.fall))
		air_material.set_shader_parameter(&"size", float(spec.size))
		air_material.set_shader_parameter(&"blink", float(spec.blink))
		air_material.set_shader_parameter(&"density", 0.0 if under_roof else float(spec.k))


func _create_atmosphere() -> void:
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.use_custom_data = true
	copies.mesh = QuadMesh.new()
	copies.instance_count = 520
	var rng := RandomNumberGenerator.new()
	rng.seed = 607
	for i in copies.instance_count:
		copies.set_instance_transform(i, Transform3D.IDENTITY)
		copies.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	air = MultiMeshInstance3D.new()
	air.name = "ParticulasDoClima"
	air.multimesh = copies
	air.custom_aabb = AABB(-Vector3.ONE * 20, Vector3.ONE * 40)
	air.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var air_material := ShaderMaterial.new()
	air_material.shader = AIR
	air_material.render_priority = 1
	air.material_override = air_material
	camera.add_child(air)
	distance_filter = MeshInstance3D.new()
	distance_filter.name = "DesfoqueDistante"
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	distance_filter.mesh = quad
	distance_filter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var distance_material := ShaderMaterial.new()
	distance_material.shader = FAR_BLUR
	distance_filter.material_override = distance_material
	distance_filter.position.z = -1.0
	camera.add_child(distance_filter)


func _update_doors() -> void:
	if is_instance_valid(zone_geometry) and Dungeons.DUNGEONS.has(task.zone):
		var ids := task.secrets.completed()
		if zone_geometry.get_meta("completed", []) != ids:
			zone_geometry.set_meta("completed", ids)
			Dungeons.update_doors(zone_geometry, ids)


func _physics_process(dt: float) -> void:
	if is_instance_valid(tactical_map):
		return
	var wish := Vector3.ZERO
	if InputMap.has_action("move_forward"):
		var stick := Input.get_vector("move_left", "move_right", "move_back", "move_forward")
		wish = Vector3(-stick.x, 0, stick.y).rotated(Vector3.UP, camera_yaw + YAW_OFFSET)
		camera_yaw = wrapf(camera_yaw + Input.get_axis("look_right", "look_left") * dt * 1.8, -PI, PI)
		camera_pitch = clampf(camera_pitch + Input.get_axis("look_up", "look_down") * dt * 1.5, -0.65, 1.1)
	simulate(dt, wish, Input.is_physical_key_pressed(KEY_SHIFT), Input.is_physical_key_pressed(KEY_SPACE))


func simulate(dt: float, wish: Vector3, running: bool = false, jumping: bool = false) -> void:
	if skirmish != null:
		_step_skirmish(dt, wish)
		return
	steps += 1
	clock += dt
	task.field.step(dt)
	hour = fposmod(hour + dt / 1080.0, 1.0)
	task.state.time = hour
	task.state.played += dt
	var p := player.position
	if task.zone == "land":
		_stream(p)
	var level_y := _floor(p.x, p.z)
	var depth := Travel.water_at(p.x, p.z, task.zone)
	var travel := task.travel
	var grounded := player.is_on_floor() or p.y <= level_y + 0.07
	var velocity := travel.step(dt, wish, running, grounded, depth, jumping, maxf(0, p.y - level_y),
		func(offset: Vector3) -> float: return Travel.water_at(p.x + offset.x, p.z + offset.z, task.zone),
		task.hero == "mikhail", p.y - _floor(p.x + sin(travel.yaw) * 14, p.z + cos(travel.yaw) * 14))
	player.velocity = velocity
	if travel.swimming:
		player.position.y = maxf(level_y, Land.WATER - 1.35)
	player.move_and_slide()
	p = player.position
	if p.y < _floor(p.x, p.z) - 0.25:
		p.y = _floor(p.x, p.z) + 0.05
	if task.zone == "d_well" and p.z > Dungeons.POOL.z0 and p.z < Dungeons.POOL.z1 and absf(p.x) < Dungeons.POOL.x:
		p.y = _floor(p.x, p.z)
	if travel.mounted and Travel.water_at(p.x, p.z, task.zone) > 0.95:
		p.x -= velocity.x * dt
		p.z -= velocity.z * dt
	var darkness := Weather.dark(hour)
	var night := darkness > 0.5
	task.secrets.lamp.step(task.hero, task.state.items, p)
	p = task.secrets.step(dt, p, {"night": darkness, "rain": rain, "time": hour}, travel.iron)
	player.position = p
	_update_avatar(dt, player.get_real_velocity(), grounded)
	lamp_light.visible = task.secrets.lamp.on
	lamp_light.position = task.secrets.lamp.at + Vector3.UP * 0.9
	_update_company(dt)
	if task.zone == "land":
		task.horses.step(dt, p, travel.yaw)
		life.step(p, night, dt, travel.mounted, task.field.battle)
		if steps % 12 == 1:
			var cell := Vector2i(floori(p.x / 36), floori(p.z / 36))
			task.state.seen["%d,%d" % [cell.x, cell.y]] = 1
		if steps % 60 == 1:
			_refresh_sky(p)
	if steps % 6 == 1:
		nearby = _choices(p, night)
		task.encounter_step(p, night, dt * 6.0)
		_refresh_markers(p, night)
		_refresh_hud()
	_update_doors()
	shot_left = maxf(shot_left - dt, 0.0)
	_update_camera(dt)
	if _dirty and persistent:
		task.save_game.persist()
	_dirty = false


func _load_world_fighter(id: StringName, enemy := false) -> Dictionary:
	if session == null:
		return {}
	var path := "res://assets/generated/duel/%s.glb" % id
	var motion: Dictionary = {}
	var data: Dictionary = session.read_data("data/duel.json").get("fighters", {}).get(String(id), {})
	if enemy:
		motion = session.read_data("data/boss_motion/%s.json" % id)
		var body: String = motion.get("body", String(id))
		data = session.read_data("data/boss_motion/models.json").get(body, {})
		if not ResourceLoader.exists(path, "PackedScene"):
			path = "res://assets/generated/fighters/%s/model.glb" % body
	if not ResourceLoader.exists(path, "PackedScene"):
		return {}
	var node := (load(path) as PackedScene).instantiate() as Node3D
	add_child(node)
	_avatar_tune = session.read_data("data/tuning.json").tune
	node.scale *= float(data.get("scale", 1.0))
	var players := node.find_children("*", "AnimationPlayer", true, false)
	var anim := players.front() as AnimationPlayer if not players.is_empty() else null
	var motions := HeroPoses.new()
	var style := StringName(data.get("moves", ""))
	if not enemy:
		motion = {"stance": motions.stance(id, style), "style": motions.locomotion_style(id, style),
			"clips": motions.clips(id, style)}
	var model := {"node": node, "anim": anim, "action": &""}
	if not Visual.setup(model, id, motion, data, _avatar_tune):
		node.queue_free()
		return {}
	model.animator.natural = not enemy
	return model


func _start_skirmish(descriptor: Dictionary) -> void:
	var data: Dictionary = session.read_data("data/tuning.json")
	var duel: Dictionary = session.read_data("data/duel.json")
	if data.is_empty() or duel.is_empty() or not session._load_catalog():
		task.field.finish(&"", task.state)
		return
	var at: Variant = task.field.pending.at
	skirmish_origin = Data.point(at) if at is Dictionary else at
	skirmish_origin.y = 0.0
	var start := player.position - skirmish_origin
	start.y = 0.0
	var request := descriptor.merged({"field": true, "player": {
		"position": start, "yaw": task.travel.yaw, "flask": task.state.flask,
	}})
	skirmish = FieldCombat.new(data, duel, request, session.boss_catalog, session.read_data("data/roster.json"))
	for id: StringName in skirmish.party_ids:
		var member: Dictionary = task.allies.members[String(id)]
		var actor = skirmish.trio.heroes[id]
		actor.hp = actor.max_hp * float(member.hp)
		if id != skirmish.active_hero_id:
			var local: Vector3 = member.at - skirmish_origin
			if Vector2(local.x - start.x, local.z - start.z).length() < 12.0:
				actor.position = Vector3(local.x, 0.0, local.z)
				actor.yaw = member.yaw
	skirmish._sync_party()
	for enemy in skirmish.fighters:
		enemy_models.append(_load_world_fighter(enemy.id, true))
	nearby.clear()
	if descriptor.ambush:
		_tell("Algo segue você no escuro")
	exploration_audio_changed.emit(1, task.zone)
	_refresh_hud()


func _step_skirmish(dt: float, wish: Vector3) -> void:
	if not is_equal_approx(dt, FieldCombat.Boss.STEP):
		return
	clock += dt
	skirmish.select_target()
	for action in [&"light", &"heavy", &"parry", &"dodge", &"swap_next", &"flask", &"skill", &"forma", &"ultimate"]:
		if Input.is_action_just_pressed(action):
			skirmish.queue_action(action)
	var active: StringName = skirmish.active_hero_id
	var before: Vector3 = skirmish.player_position
	skirmish.step(dt, wish, Input.is_action_pressed(&"heavy"), Input.is_action_pressed(&"light"))
	var at := _field_point(skirmish.player_position)
	var motion := at - player.position
	if active == skirmish.active_hero_id and (Travel.water_at(at.x, at.z, task.zone) >= 0.95
			or player.test_move(player.global_transform, Vector3(motion.x, 0.0, motion.z))):
		skirmish.trio.active().position = before
		skirmish._sync_party()
		at = _field_point(before)
	player.position = at
	player.velocity = Vector3.ZERO
	task.hero = String(skirmish.active_hero_id)
	task.state.lead = task.hero
	task.state.flask = skirmish.flask
	task.travel.yaw = skirmish.player_yaw
	_sync_avatar()
	for id: StringName in skirmish.party_ids:
		var actor = skirmish.trio.heroes[id]
		var frame: Dictionary = skirmish.hero_states[id].duplicate()
		var local: Vector3 = frame.position
		frame.position = _field_point(local) + Vector3.UP * local.y
		var member: Dictionary = task.allies.members[String(id)]
		member.merge({"at": frame.position, "yaw": actor.yaw, "velocity": actor.velocity,
			"hp": actor.hp / actor.max_hp}, true)
		if id == skirmish.active_hero_id:
			if ally_nodes.has(task.hero):
				ally_nodes[task.hero].node.hide()
			_draw_field_pose(avatar, frame, dt)
		else:
			if not ally_nodes.has(String(id)):
				var model := _load_world_fighter(id)
				if not model.is_empty():
					model.node.reparent(animals_root)
					ally_nodes[String(id)] = model
			_draw_field_pose(ally_nodes.get(String(id), {}), frame, dt)
	for i in skirmish.fighters.size():
		var enemy := skirmish.fighters[i]
		var idle := enemy.state == &"idle"
		var rate: float = enemy.rate() if enemy.state == &"attack" else 1.0
		_draw_field_pose(enemy_models[i], {"position": _field_point(enemy.position) + Vector3.UP * (enemy.altitude + enemy.leap_height),
			"yaw": enemy.yaw, "action": &"run" if idle and enemy.velocity.length() > 1.7 else enemy.clip,
			"age": enemy.attack_time / rate if enemy.state == &"attack" else enemy.age, "rate": rate,
			"locomotion": idle, "stance": &"move" if idle else enemy.state, "velocity": enemy.velocity}, dt)
	_update_camera(dt)
	if skirmish.result != &"":
		_end_skirmish(skirmish.result)
	elif skirmish.fighters.all(func(enemy: FieldCombat.Boss) -> bool:
		return enemy.over or Secrets.flat_distance(enemy.position, skirmish.player_position) > 58.0):
		_end_skirmish(&"")
	_refresh_hud()


func _field_point(local: Vector3) -> Vector3:
	var at := skirmish_origin + local
	at.y = _floor(at.x, at.z) + 0.06
	return at


func _draw_field_pose(model: Dictionary, frame: Dictionary, dt: float) -> void:
	if model.is_empty():
		return
	model.node.show()
	Visual.animate(model, frame, _avatar_tune, dt)


func _end_skirmish(result: StringName) -> void:
	for model in enemy_models:
		if not model.is_empty():
			model.node.queue_free()
	enemy_models.clear()
	skirmish = null
	task.field.finish(result, task.state)
	exploration_audio_changed.emit(0, task.zone)
	if result == &"defeat":
		task.change_zone("land")
		task.allies.rest()
		task.state.flask = task.state.flasks
		var camp: Dictionary = Road.camp(task.state.camp)
		var spawn := task.camp_start()
		_show_zone(spawn)
		_place(spawn, float(camp.get("yaw", PI)))
		_update_camera(1.0)
	_dirty = true
	if persistent:
		task.save_game.persist()


func _sync_avatar() -> void:
	if avatar_id != StringName(task.hero):
		avatar_id = StringName(task.hero)
		if not avatar.is_empty():
			remove_child(avatar.node)
			avatar.node.queue_free()
			avatar.clear()
		avatar = _load_world_fighter(avatar_id)


func _update_avatar(dt: float, movement: Vector3, on_ground := false) -> void:
	_sync_avatar()
	if avatar.is_empty():
		return
	var travel = task.travel
	var velocity := Vector3(movement.x, 0.0, movement.z)
	var grounded: bool = on_ground and not (travel.mounted or travel.swimming or travel.gliding)
	var action := &"idle"
	if travel.mounted:
		action = &"ride"
	elif travel.gliding:
		action = &"glide"
	elif grounded and velocity.length_squared() > 0.04:
		action = &"run"
	if not grounded:
		velocity = Vector3.ZERO
	var lift: float = Travel.RIDE.seat if travel.mounted else (0.94 if travel.swimming else 0.0)
	var locomotion := action in [&"idle", &"run"]
	var age: float = avatar.pose_cursor + dt if avatar.action == action else 0.0
	var frame := {"position": player.global_position + Vector3.UP * lift,
		"yaw": travel.yaw, "action": action, "age": age, "rate": 1.0, "locomotion": locomotion,
		"stance": &"move", "grounded": grounded, "velocity": velocity, "speed": Travel.ROAM.run}
	if travel.swimming:
		frame["tilt"] = 48.0
	elif travel.gliding:
		frame["tilt"] = 58.0
	Visual.animate(avatar, frame, _avatar_tune, dt)


func _update_camera(dt: float) -> void:
	var orbit := Vector3(sin(camera_yaw + YAW_OFFSET), 0, cos(camera_yaw + YAW_OFFSET))
	var target := player.position + Vector3.UP * (2.1 if task.travel.mounted else 1.5)
	var wanted := target - orbit * (6.4 * cos(camera_pitch)) + Vector3.UP * (6.4 * sin(camera_pitch))
	if shot_left > 0.0 and not task.field.battle:
		target = shot + Vector3.UP * 1.2
		wanted = target - orbit * (6.5 + shot_left * 0.8) + Vector3.UP * 2.3
	if Rooms.ROOMS.has(task.zone):
		wanted = Rooms.camera_hold(task.zone, wanted)
	elif Dungeons.DUNGEONS.has(task.zone):
		wanted = Dungeons.keep(task.zone, wanted, 0.12)
	var q := PhysicsRayQueryParameters3D.create(target, wanted, 1, [player.get_rid()])
	var obstruction := get_world_3d().direct_space_state.intersect_ray(q)
	if not obstruction.is_empty():
		wanted = obstruction.position + obstruction.normal * 0.18
	camera.position = camera.position.lerp(wanted, 1.0 - exp(-10 * dt))
	if camera.position.distance_squared_to(target) > 0.01:
		camera.look_at(target)


func _marker(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	return Props.box(parent, size, at, color)


func _refresh_markers(p: Vector3, night: bool) -> void:
	var visible_sites := {}
	for s: Dictionary in task.secrets.zones.get(task.zone, []):
		if Secrets.flat_distance(s.at, p) > 85:
			continue
		if s.kind == "crow" and (task.secrets.has(s.id) or s.o.get("night", false) and not night):
			continue
		var anchor: Vector3 = s.at
		anchor.y = _floor(anchor.x, anchor.z)
		var node: Node3D = site_nodes.get(s.id)
		if node == null:
			node = Node3D.new()
			node.position = anchor
			sites_root.add_child(node)
			site_nodes[s.id] = node
			_draw_site(node, s, night)
		visible_sites[s.id] = true
		if node.has_meta("block"):
			var offset: Vector2 = task.secrets._memory(s).get("block", Vector2(-2, 4))
			node.get_meta("block").position = Vector3(offset.x, 0.65, offset.y)
		if node.has_meta("lever"):
			node.get_meta("lever").visible = task.secrets.lamp.lit(anchor)
		if node.has_meta("chest"):
			node.get_meta("chest").visible = task.secrets.has(s.id) and not task.secrets.has(s.id + "c") and (s.kind != "night" or night)
		if node.has_meta("free_chest"):
			node.get_meta("free_chest").visible = not task.secrets.has(s.id + "c")
		if node.has_meta("gate"):
			var gate: StaticBody3D = node.get_meta("gate")
			var opened := task.secrets.has(s.id)
			gate.visible = not opened
			for child in gate.get_children():
				if child is CollisionShape3D and child.disabled != opened:
					child.set_deferred("disabled", opened)
		if node.has_meta("turns"):
			var parts: Array = node.get_meta("turns")
			var turns := task.secrets.turns_for(s)
			var target: Vector3 = task.secrets._chest(s) if s.kind == "vanes" else node.position
			for i in parts.size():
				var point: Vector3 = parts[i].global_position
				var goal := atan2(target.x - point.x, target.z - point.z) + int(turns[i]) * PI * 0.5
				parts[i].rotation.y = goal
		if node.has_meta("wisp"):
			var i: int = mini(task.secrets._memory(s).get("wisp", 0), Secrets.WISP.size() - 1)
			var wisp: Node3D = node.get_meta("wisp")
			var next := task.secrets._at(s, Secrets.WISP[i], 1.3) - node.position
			wisp.position = wisp.position.lerp(next, 0.35)
			wisp.visible = not task.secrets.has(s.id)
		if s.kind == "pit" and is_instance_valid(pit_bridge):
			for plank: Node3D in pit_bridge.get_children():
				plank.visible = task.secrets.lamp.lit(plank.global_position)
	for id in site_nodes.keys():
		if id not in visible_sites:
			site_nodes[id].queue_free()
			site_nodes.erase(id)
	_draw_animals(p)
	_draw_wire(p)


func _draw_site(node: Node3D, s: Dictionary, night: bool) -> void:
	var stone := Color("#69616b")
	var wood := Color("#615140")
	match s.kind:
		"crow":
			var h: float = s.o.get("h", 1.0)
			Props.cylinder(node, 0.08, 0.11, h, Vector3.UP * h * 0.5, wood, 6)
			_marker(node, Vector3(0.34, 0.24, 0.45), Vector3.UP * (h + 0.2), Color("#201e28"))
			return
		"pit":
			var hole := _marker(node, Vector3(Data.PIT.x * 2, 0.03, Data.PIT.z1 - Data.PIT.z0), Vector3.UP * 0.025, Color("#0c0c11"))
			hole.visible = true
			pit_bridge = Node3D.new()
			node.add_child(pit_bridge)
			for i in range(1, Data.PIT.path.size()):
				var a: Array = Data.PIT.path[i - 1]
				var b: Array = Data.PIT.path[i]
				var start := Vector3(a[0], 0.07, a[1])
				var end := Vector3(b[0], 0.07, b[1])
				var count := ceili(start.distance_to(end) * 2)
				for k in count:
					_marker(pit_bridge, Vector3(0.72, 0.05, 0.72), start.lerp(end, k / float(count)) - node.position, Color("#627996"))
			return
		"ghostlever":
			node.set_meta("lever", _marker(node, Vector3(0.12, 1.1, 0.12), Vector3.UP * 0.55, Color("#8d724c")))
			_marker(node, Vector3(0.6, 0.15, 0.6), Vector3.UP * 0.075, wood)
			return
		"sluice":
			var grate := StaticBody3D.new()
			node.add_child(grate)
			var center := Vector3(0, 0, Dungeons.POOL.grate) - node.position
			for i in range(-14, 15):
				_marker(grate, Vector3(0.1, 3.5, 0.1), center + Vector3(i * 0.72, 0.6, 0), stone)
			Props.box(grate, Vector3(Dungeons.POOL.x * 2.0, 0.65, 0.5), center + Vector3.UP * 2.45, stone)
			var grate_shape := BoxShape3D.new()
			grate_shape.size = Vector3(Dungeons.POOL.x * 2.0, 3.95, 0.5)
			node.set_meta("grate", Props.shape(grate, grate_shape, center + Vector3.UP * 0.825))
			_marker(node, Vector3(1.8, 0.18, 1.8), Vector3(-5, 0.09, Dungeons.POOL.z0 - 2.6) - node.position, stone)
		"relay":
			var wall := StaticBody3D.new()
			node.add_child(wall)
			Props.box(wall, Vector3(14, 3.6, 0.8), Vector3(-3, 1.8, -150) - node.position, stone, 0, wall)
			Props.cylinder(node, 0.26, 0.4, 2.45, Vector3(-6, 1.225, -144.5) - node.position, wood)
			_marker(node, Vector3(1.2, 1.3, 0.7), Vector3(-6, 0.65, -155.5) - node.position, stone)
		"blocks":
			node.set_meta("block", _marker(node, Vector3(1.5, 1.3, 1.5), Vector3(-2, 0.65, 4), stone))
			_marker(node, Vector3(2.1, 0.12, 2.1), Vector3(4, 0.06, 2), Color("#9e864a"))
		"light":
			node.set_meta("wisp", _marker(node, Vector3.ONE * 0.22, Vector3.UP * 1.3, Color("#9fe8ff")))
		"yard":
			var wall := StaticBody3D.new()
			node.add_child(wall)
			for x in [-6, 6]:
				Props.box(wall, Vector3(0.7, 2.4, 12.6), Vector3(x, 1.2, 0), stone, 0, wall)
			Props.box(wall, Vector3(12.6, 2.4, 0.7), Vector3(0, 1.2, -6), stone, 0, wall)
			var gate := StaticBody3D.new()
			node.add_child(gate)
			Props.box(gate, Vector3(12.6, 2.4, 0.7), Vector3(0, 1.2, 6), stone, 0, gate)
			node.set_meta("gate", gate)
			Props.cylinder(node, 0.35, 0.5, 8, Vector3.UP * 4, wood)
			_marker(node, Vector3(0.55, 0.35, 0.55), Vector3.UP * 8.3, Color("#9f8450"))
		_:
			var count: int = {"stones": 5, "tombs": 5, "statues": task.secrets._count(s), "fires": 3, "vanes": 3,
				"levers": 3, "bells": 3, "conductor": 3}.get(s.kind, 0)
			for i in count:
				var center := task.secrets._part(s, i) - node.position
				var height: float = (0.8 + Secrets.GRAVES[i] * 0.32) if s.kind == "tombs" else 1.4
				if s.kind in ["bells", "vanes"]:
					height = [4.0, 6.0, 5.0][i] if s.kind == "bells" else 3.2
				_marker(node, Vector3(0.28, height, 0.28), center + Vector3.UP * height * 0.5, stone)
				if s.kind in ["statues", "vanes"]:
					var pivot := Node3D.new()
					node.add_child(pivot)
					pivot.position = center + Vector3.UP * height
					_marker(pivot, Vector3(0.25, 0.22, 0.6), Vector3(0, 0, 0.2), Color("#9f8450"))
					if not node.has_meta("turns"):
						node.set_meta("turns", [])
					node.get_meta("turns").append(pivot)
				elif s.kind in ["bells", "levers"]:
					_marker(node, Vector3(0.46, 0.24, 0.64), center + Vector3.UP * height, Color("#9f8450"))
			if count == 0 and s.kind not in ["prize", "web", "night"]:
				var height: float = {"eye": 4.8, "hang": 5.2, "jar": 3, "mill": 7.4, "mast": 6.7, "yard": 8}.get(s.kind, 0.8)
				_marker(node, Vector3(0.55, height, 0.55), Vector3.UP * height * 0.5, wood)
	if s.kind not in Secrets.NO_LOOT or s.kind == "prize":
		var chest := _marker(node, Vector3(1.1, 0.6, 0.7), task.secrets._chest(s) - node.position + Vector3.UP * 0.3, Color("#795739"))
		if s.kind not in ["prize", "web"]:
			node.set_meta("chest", chest)
			chest.visible = task.secrets.has(s.id) and (s.kind != "night" or night)
		else:
			node.set_meta("free_chest", chest)


func _draw_animals(p: Vector3) -> void:
	var active := {}
	if task.zone == "land":
		for key: Vector3i in life.herds:
			var herd: Dictionary = life.herds[key]
			if herd.is_empty():
				continue
			var info: Dictionary = Data.ANIMALS[herd.kind]
			for i in herd.members.size():
				var animal: Dictionary = herd.members[i]
				if Secrets.flat_distance(p, animal.at) > 120:
					continue
				var id := "%s:%s" % [key, i]
				if not animal_nodes.has(id):
					var height: float = maxf(0.24, info.get("h", 0.35))
					animal_nodes[id] = _marker(animals_root, Vector3(0.46, height, 0.8), animal.at,
						Color(info.get("c", "#625348")))
				animal_nodes[id].position = animal.at + Vector3.UP * 0.24
				animal_nodes[id].rotation.y = animal.yaw
				active[id] = true
		for i in task.horses.list.size():
			var horse: Dictionary = task.horses.list[i]
			if Secrets.flat_distance(p, horse.at) < 120:
				if not horse_nodes.has(i):
					var node := Node3D.new()
					animals_root.add_child(node)
					_marker(node, Vector3(0.7, 0.72, 1.7), Vector3(0, 1.15, 0), Color("#655042"))
					_marker(node, Vector3(0.34, 0.8, 0.44), Vector3(0, 1.54, 0.66), Color("#655042"))
					for x in [-0.25, 0.25]:
						for z in [-0.54, 0.54]:
							_marker(node, Vector3(0.16, 0.88, 0.19), Vector3(x, 0.44, z), Color("#48382e"))
					horse_nodes[i] = node
				horse_nodes[i].position = horse.at
				horse_nodes[i].rotation.y = horse.yaw
				horse_nodes[i].visible = true
			elif horse_nodes.has(i):
				horse_nodes[i].visible = false
	for id in animal_nodes.keys():
		if id not in active:
			animal_nodes[id].queue_free()
			animal_nodes.erase(id)


func _update_company(dt: float) -> void:
	var movement := player.get_real_velocity()
	task.allies.step(dt, task.hero, player.position, task.travel.yaw, Vector2(movement.x, movement.z).length())
	for id: String in task.allies.members:
		if id == task.hero:
			if ally_nodes.has(id):
				ally_nodes[id].node.hide()
			continue
		if not ally_nodes.has(id):
			var created := _load_world_fighter(StringName(id))
			if created.is_empty():
				continue
			created.node.reparent(animals_root)
			ally_nodes[id] = created
		var ally: Dictionary = task.allies.members[id]
		var model: Dictionary = ally_nodes[id]
		var point: Vector3 = ally.at
		point.y = _floor(point.x, point.z)
		model.node.show()
		var action := &"die" if ally.hp <= 0 else (&"run" if ally.velocity.length_squared() > 0.04 else &"idle")
		var age: float = model.pose_cursor + dt if model.action == action else 0.0
		Visual.animate(model, {"position": point, "yaw": ally.yaw, "action": action,
			"age": age, "rate": 1.0, "locomotion": ally.hp > 0, "stance": &"move",
			"grounded": true, "velocity": ally.velocity, "speed": Travel.ROAM.run}, _avatar_tune, dt)


func _draw_wire(_p: Vector3) -> void:
	if _shown_wire == task.secrets.wire:
		return
	_shown_wire = task.secrets.wire.duplicate()
	for child in wire_root.get_children():
		child.queue_free()
	for i in _shown_wire.size():
		var at: Vector3 = _shown_wire[i]
		at.y = _floor(at.x, at.z)
		_marker(wire_root, Vector3(0.11, 0.65, 0.11), at + Vector3.UP * 0.325, Color("#976c47"))
		if i > 0:
			var previous: Vector3 = _shown_wire[i - 1]
			previous.y = _floor(previous.x, previous.z)
			var distance := previous.distance_to(at)
			var link := _marker(wire_root, Vector3(0.035, 0.035, distance), (previous + at) * 0.5 + Vector3.UP * 0.58, Color("#976c47"))
			link.look_at(at + Vector3.UP * 0.58)


func _clear_wire(a: Vector3, b: Vector3) -> bool:
	a.y = _floor(a.x, a.z) + 0.5
	b.y = _floor(b.x, b.z) + 0.5
	var query := PhysicsRayQueryParameters3D.create(a, b, 1, [player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _transition(next: Dictionary) -> bool:
	if next.is_empty():
		return false
	_show_zone(next.at)
	_place(next.at, next.yaw)
	_dirty = true
	return true


func _choices(p: Vector3, night: bool) -> Array:
	var result := task.choices(p, night)
	if story_flow == null or task.field.battle or task.travel.swimming or task.travel.mounted:
		return result
	var next := story_flow.catalog.next_pending(story_flow.won)
	var bunker := "ouroboros" if &"door" in story_flow.won and next.get("id") == "ouroboros" else "door"
	for id: String in ChapterSpots.CHAPTER_SPOTS:
		var at := ChapterSpots.start(id, task.zone, bunker)
		if not at.is_finite() or Secrets.flat_distance(p, at) >= 3.0:
			continue
		var chapter := story_flow.catalog.chapter(StringName(id))
		if not chapter.has("foe"):
			continue
		var verb := "Reviver" if StringName(id) in story_flow.won else "Começar"
		result.append({"key": "chapter", "id": id, "at": at, "text": "%s %s: %s" % [verb, chapter.cod, chapter.nome]})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Secrets.flat_distance(p, a.at) < Secrets.flat_distance(p, b.at))
	return result


func _start_chapter(id: String, at: Vector3) -> bool:
	if story_flow == null or task.travel.swimming or task.travel.mounted or Secrets.flat_distance(player.position, at) >= 3.0:
		return false
	return not task.field.battle and story_flow.start_on_foot(StringName(id), _save_trail.bind(id))


func _save_trail(id: String) -> void:
	var p := player.position
	task.state.trail = {"at": {"x": p.x, "z": p.z}, "yaw": camera_yaw, "zone": task.zone,
		"back": {"x": task.back.x, "z": task.back.z}}
	task.state.time = ChapterSpots.HOURS.get(id, hour)
	_remember_exploration()
	if persistent:
		task.save_game.persist()


func interact() -> bool:
	if nearby.is_empty():
		return false
	var p := player.position
	var current: Dictionary = nearby[option_index % nearby.size()]
	var result := true
	match current.key:
		"chapter":
			return _start_chapter(current.id, current.at)
		"enter":
			result = _transition(task.enter(current.id, p))
		"leave":
			result = _transition(task.leave(p))
		"gym":
			result = _transition(task._arrive("in-gym"))
		"cut":
			task.state.flags.cut = 1
			_tell("Um corte só, mais fundo que o meu braço. Quem fez isso não queria derrubar a árvore.")
		"camp":
			result = task.rest(current.id)
		"sign":
			_tell(current.line)
		"revive":
			result = task.allies.revive(current.id, task.field.battle)
		"mount":
			result = task.horses.mount(current.id, p)
			if result:
				task.travel.mounted = true
				var horse: Dictionary = task.horses.list[current.id]
				_place(horse.at, horse.yaw)
		"dismount":
			task.travel.mounted = false
			_place(task.horses.dismount(p, task.travel.yaw), task.travel.yaw)
		"find":
			var reward := Finds.take(task.state, current.find)
			result = not reward.is_empty()
			if result:
				var ally: Dictionary = task.allies.members[task.hero]
				ally.hp = clampf(ally.hp + reward.heal, 0, 1)
		"loot":
			task.state.taken.append(current.id)
			Progress.give(task.state, current.give)
			var note: Dictionary = Data.NOTES.get(current.give.get("note", ""), {})
			if not note.is_empty():
				_tell(note.text)
		"look":
			_tell(task.secrets.examine(current.id))
		_:
			result = task.secrets.interact(current, task.hero, p, Weather.dark(hour) > 0.5)
			if result and current.key == "note":
				var id := "wire" if task.zone == "d_engine" else "iron"
				_tell(Data.NOTES[id].text)
	_dirty = _dirty or result
	nearby = _choices(player.position, Weather.dark(hour) > 0.5)
	option_index = 0
	_refresh_hud()
	return result


func _current_tools() -> Array:
	return Secrets.TOOLS[task.hero].filter(func(tool: String) -> bool: return task.secrets.can_use(task.hero, tool))


func use_tool() -> bool:
	var tools := _current_tools()
	if tools.is_empty():
		return false
	var tool: String = tools[tool_index % tools.size()]
	var origin := player.position + Vector3.UP * 1.25
	var aim := -camera.global_transform.basis.z
	if tool in ["sal", "corrosao", "raio", "vento"]:
		origin = player.position
		aim = Vector3(sin(task.travel.yaw), 0, cos(task.travel.yaw))
	var from := player.position if tool in Secrets.HELD else origin
	if tool == "corda" and task.travel.can_attack() and not task.field.battle:
		var anchor := task.secrets.rope_anchor(origin, origin + aim * 24)
		if anchor != Vector3.INF:
			_place(anchor, task.travel.yaw)
			return true
	return task.use_tool(tool, from, origin + aim * (60 if tool == "rifle" else 16), _clear_wire, Weather.dark(hour) > 0.5)


func _refresh_hud() -> void:
	prompt.text = "" if nearby.is_empty() else "E — " + nearby[option_index % nearby.size()].text
	var tools := _current_tools()
	var tool: String = tools[tool_index % tools.size()] if not tools.is_empty() else ""
	wild_hud.refresh(task.hero, task.allies.members[task.hero].hp, task.state, tools, tool_index, TOOLS.get(tool, ""))
	status.text = "Corvos de ferro %d/%d" % [task.state.flags.get("x_crows", 0), 155]
	if task.travel.iron:
		status.text += " · Botas de Ferro"
	if message_until > clock:
		status.text += "\n" + message
	if skirmish != null:
		status.text += "\n%s · Vida %d%% · Postura %d%%" % [
			skirmish.boss.entry.get("name", skirmish.boss.id), roundi(100.0 * skirmish.boss_hp / skirmish.boss_max),
			roundi(skirmish.posture)]


func _toggle_map() -> void:
	if is_instance_valid(tactical_map):
		_close_map()
		return
	if task.field.battle:
		return
	tactical_map = TacMap.instantiate()
	var in_land := task.zone == "land"
	var center := player.position if in_land else Data.point(Road.camp(task.state.camp).get("at", Road.camp("start").at))
	tactical_map.look(Vector2(center.x, center.z), 1600)
	tactical_map.close_requested.connect(_close_map)
	$MapaTatico.add_child(tactical_map)
	tactical_map.set_player(player.position if in_land else null, task.travel.yaw)
	tactical_map.set_fog(task.state.seen)
	var marks := [{"id": "arvore", "x": 0, "z": -140, "name": "A Árvore de Luz", "kind": "main"}]
	if story_flow != null:
		var destination := story_flow.walking_destination()
		var target := ChapterSpots.destination(String(destination.chapter))
		if target.is_finite():
			var mission := story_flow.catalog.chapter(destination.chapter)
			var title: String = mission.get("nome", "Destino da história")
			marks.append({"id": "historia", "x": target.x, "z": target.z, "name": title, "kind": "main"})
			tactical_map.set_mission(title)
	for id: String in task.state.camps:
		var camp := Road.camp(id)
		if not camp.is_empty():
			marks.append({"id": "camp:" + id, "x": camp.at.x, "z": camp.at.z, "name": camp.name, "kind": "camp"})
	tactical_map.set_markers(&"world", marks)
	$Interface.hide()


func _close_map() -> void:
	if not is_instance_valid(tactical_map):
		return
	tactical_map.hide()
	tactical_map.queue_free()
	tactical_map = null
	$Interface.show()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_M:
		_toggle_map()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if task == null or is_instance_valid(tactical_map):
		return
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		camera_yaw -= event.relative.x * 0.005
		camera_pitch = clampf(camera_pitch - event.relative.y * 0.004, -0.65, 1.1)
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.physical_keycode:
		KEY_E:
			interact()
		KEY_J:
			use_tool()
		KEY_Q:
			tool_index += 1
		KEY_TAB:
			option_index += 1
		KEY_1, KEY_2, KEY_3:
			if task.switch_hero(Save.TEAM[event.physical_keycode - KEY_1]):
				tool_index = 0
				_dirty = true
		KEY_H:
			if task.zone == "land":
				task.horses.call_horse(player.position)
	_refresh_hud()
