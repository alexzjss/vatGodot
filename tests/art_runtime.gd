extends SceneTree

const Materials := preload("res://scripts/vfx/materials.gd")
const Mood := preload("res://scripts/vfx/mood_controller.gd")
const SkyController := preload("res://scripts/vfx/sky_rig.gd")
const ArenaStage := preload("res://scenes/arenas/arena_stage.tscn")
const MISSING := "res://tests/nonexistent_art"

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_check_arenas()
	var headless := DisplayServer.get_name() == "headless"
	var missing := Materials.new(MISSING, true)
	var materials := Materials.new()
	var world := WorldEnvironment.new()
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	var mood := Mood.new()
	root.add_child(mood)
	mood.configure(world, sun, materials, MISSING.path_join("moods.json"))
	mood.apply_mood(&"unknown")
	_check(mood.active_mood == &"padrao" and world.environment != null, "mood padrão sem manifesto")
	var sky := SkyController.new()
	root.add_child(sky)
	sky.build({}, missing)
	_check(sky.dome == null, "sem domo em interior ou com metadados vazios")

	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(0.0, 2.2, 9.0)
	camera.look_at(Vector3(0, 1.0, 0))
	camera.make_current()
	_check_vfx(mood, headless)
	var arena := {
		"id": "courtyard", "sky": {"is_interior": false, "has_stars": true, "has_moon": true,
			"zenith": [0.020, 0.033, 0.082], "horizon": [0.12, 0.15, 0.23]},
	}
	sky.build(arena, materials, camera)
	_check(sky.dome != null and sky.dome.material_override != null, "domo externo com montanhas")

	if FileAccess.file_exists(Mood.MOODS_PATH):
		mood.configure(world, sun, materials)
		mood.apply_arena(arena)
		_check(mood.active_mood == &"sombrio" and mood.dust_color == Color("#6c6766")
			and is_equal_approx(world.environment.glow_bloom, 0.3), "mood do pátio, poeira e bloom")
	var mesh := SphereMesh.new()
	mesh.radius = 0.45
	mesh.height = 0.90
	var position_index := 0
	var shaders: Dictionary = {}
	for category: StringName in Materials.SHADERS:
		var options := {&"hero_photos": true} if category == &"cel_fighter" else {}
		var fallback := missing.create_material(category, options)
		var material := materials.create_material(category, options)
		if fallback == null or material == null:
			_check(false, "material " + category)
			continue
		shaders[material.shader] = true
		if category == &"sky_dome":
			continue
		var instance := MeshInstance3D.new()
		instance.mesh = mesh
		instance.material_override = material
		instance.position = Vector3(float(position_index % 5 - 2) * 1.15, 0.52 + floorf(position_index / 5.0) * 1.1, 3.0)
		root.add_child(instance)
		position_index += 1
	_check(shaders.size() == 8 and missing.create_material(&"unknown") == null, "8 shaders, 13 categorias e categoria desconhecida")
	var plain := missing.create_material(&"cel_env")
	var outline_material := materials.create_material(&"cel_fighter")
	_check(not plain.get_shader_parameter(&"has_sheets") and outline_material.next_pass != null,
		"fallback sem texturas e contorno de lutador")
	var fighter_path := Materials.ASSETS.path_join("duel/shinkai.glb")
	if ResourceLoader.exists(fighter_path, "PackedScene"):
		var fighter_scene := load(fighter_path) as PackedScene
		var fighter := fighter_scene.instantiate()
		var body := fighter.find_child("body", true, false) as MeshInstance3D
		var ids := {}
		if body != null:
			var coords: PackedVector2Array = body.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
			for uv in coords:
				ids[uv.x] = true
		_check(ids.has(0.0) and ids.has(3.0) and ids.size() > 3, "Godot importou os IDs de material do lutador em UV2.x")
		fighter.free()
	if not headless and FileAccess.file_exists(Materials.ASSETS.path_join("world/tex/p/rock.webp")):
		var terrain := materials.create_material(&"cel_env")
		var cached := materials.create_material(&"cel_env")
		var stack: Texture2DArray = terrain.get_shader_parameter(&"sheets_albedo")
		var normals: Texture2DArray = terrain.get_shader_parameter(&"sheets_normal")
		_check(stack != null and normals != null and stack.get_layers() == 15 and normals.get_layers() == 15
			and stack == cached.get_shader_parameter(&"sheets_albedo"), "pilhas de 15 camadas em cache")
	mood.set_special_darken(4.0)
	var scene_material := materials.create_material(&"cel_env")
	_check(scene_material.get_shader_parameter(&"special_darken") == 1.0, "escurecimento de especial limitado e repassado")
	mood.set_special_darken(0.0)
	for i in range(8):
		await process_frame
	_check(sky.elapsed > 0.0 and sky.dome.global_position.is_equal_approx(camera.global_position),
		"animação e acompanhamento da câmera")
	var screenshot := OS.get_environment("VAT_ART_SCREENSHOT")
	if not headless and not screenshot.is_empty():
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png(screenshot) == OK, "captura do teste de arte")
	print("Arte (%s): %d falha(s)." % [RenderingServer.get_current_rendering_method(), failures])
	quit(failures)


func _check_vfx(mood: MoodController, headless: bool) -> void:
	var fx := VfxManager.new()
	root.add_child(fx)
	fx.mood = mood
	var warm := Node3D.new()
	warm.position = Vector3(0.0, 1.1, 0.0)
	root.add_child(warm)
	var instances := fx.power.warm(warm)
	var types := {}
	var all_renderable := true
	for effect in instances:
		types[StringName(effect.name)] = true
		all_renderable = all_renderable and not effect.parts.is_empty()
	_check(all_renderable and types.size() == VfxPower.TYPES.size()
		and types.has(&"mist") and types.has(&"gust") and types.has(&"stormblade") and types.has(&"horse_fire")
		and types.has(&"hex_shield") and types.has(&"snow_burst") and types.has(&"lance_aura")
		and types.has(&"shatter") and types.has(&"flame_chain") and types.has(&"void_orbs")
		and types.has(&"cloak") and types.has(&"threads") and types.has(&"bolt_step"),
		"warm: %d tipos com geometria" % types.size())
	var children := fx.get_child_count()
	fx.power.lens_distort(Vector3.ONE, 5.0)
	_check(fx.play(&"tell", Vector3.ZERO, Vector3.UP) == null
		and fx.play(&"unknown", Vector3.ZERO, Vector3.UP) == null
		and fx.play(&"fire", Vector3(INF, 0, 0), Vector3.UP) == null
		and fx.get_child_count() == children, "sem avisos, distorção ou efeito para entradas inválidas")
	var strike := fx.play(&"lightning", Vector3(0, 1, 0), Vector3(1, 2, 0), {"seed": 9})
	var bolt: Mesh = strike.parts[0].node.mesh
	_check(strike.global_position == Vector3(0, 1, 0)
		and bolt.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() > 12 * 12,
		"raio 3D com tronco e ramificações")
	var beam := fx.play(&"beam", Vector3.UP, Vector3(1, 1, 0), {"duration": 0.30})
	var storm := fx.play(&"storm", Vector3.ZERO, Vector3.UP, {"duration": 0.18, "darken": 0.8})
	_check(is_equal_approx(mood.special_darken, storm.darken)
		and fx.power.blow(Vector3.RIGHT).x > 0.0, "poder aplica escurecimento e rajada")
	var mist := fx.play(&"mist", Vector3.RIGHT, Vector3.ZERO, {"duration": 0.45})
	var puff: MeshInstance3D = mist.parts[0].node
	var puff_start := puff.position
	fx.step(0.20)
	_check(storm.get_parent() == null and beam.get_parent() == fx and mist.get_parent() == fx
		and puff.position != puff_start and mood.special_darken > 0.0 and mood.special_darken < 0.8,
		"efeitos animam, expiram separadamente e sobrepõem escurecimento")
	fx.clear()
	_check(fx.get_child_count() == 0 and mood.special_darken == 0.0 and fx.power.blow(Vector3.RIGHT).is_zero_approx(),
		"limpeza restaura mood e remove todos os efeitos")
	var trail := VfxTrail.new()
	warm.add_child(trail)
	trail.sample(Vector3.ZERO, Vector3.UP)
	trail.step(0.0)
	_check(not trail.visible, "trilha inativa não cria malha")
	var base := Vector3(-0.8, 1.65, 2.0)
	trail.begin()
	trail.sample(base, base + Vector3.UP * 0.7)
	trail.step(0.0)
	_check(not trail.visible, "um ponto só não forma fita")
	trail.sample(base + Vector3.RIGHT * 0.36, base + Vector3(0.59, 0.54, 0.0))
	trail.step(0.0)
	var vertices: PackedVector3Array = trail.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	_check(trail.visible and vertices.size() == VfxTrail.SUBDIVISIONS * 6 and vertices[0].is_equal_approx(base),
		"trilha leve interpola os pontos reais no espaço")
	trail.end()
	trail.step(0.15)
	_check(not trail.visible, "trilha leve expira em 0,14 s")
	trail.begin(true)
	trail.sample(base, base + Vector3.UP * 0.7)
	trail.sample(base + Vector3.RIGHT * 0.36, base + Vector3(0.59, 0.54, 0.0))
	trail.end()
	trail.begin(true)
	trail.sample(base + Vector3.RIGHT * 0.8, base + Vector3(1.1, 0.42, 0.0))
	trail.step(0.17)
	var painted := trail.material_override as ShaderMaterial
	_check(trail.visible and painted.get_shader_parameter(&"painted")
		and trail.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() == VfxTrail.SUBDIVISIONS * 6,
		"trilha pesada dura mais sem unir golpes distintos")
	if headless:
		trail.clear()
		_check(not trail.visible and trail.mesh.get_surface_count() == 0, "trilha limpa sem deixar superfícies")
		warm.free()
	fx.free()


func _check_arenas() -> void:
	var stage := ArenaStage.instantiate() as ArenaLoader
	var ids := stage.list_arenas()
	_check(ids.size() == 128 and not ids.has("wild"), "ArenaLoader lista 128 arenas sem depender de Session")
	root.add_child(stage)
	var previous: Node
	for id: String in ["courtyard", "campo", "bunker", "babel", "temploAr"]:
		var info := stage.load_arena(id)
		if info.is_empty():
			_check(false, "arena importada: " + id)
			continue
		var active := stage.get_node("LoadedArena")
		var meshes := active.find_children("*", "MeshInstance3D", true, false)
		var assigned := 0
		var point_seeds := false
		for mesh: MeshInstance3D in meshes:
			var material := mesh.get_active_material(0) as ShaderMaterial
			if material != null:
				assigned += 1
				point_seeds = point_seeds or material.get_shader_parameter(&"point_seeds") == true
		var sun := active.find_children("*", "DirectionalLight3D", true, false)
		var interior := bool(info.sky.is_interior)
		_check(stage.arena_id == id and is_equal_approx(stage.radius, float(info.radius))
			and stage.mood_controller.active_mood == StringName(info.mood)
			and (stage.sky_rig == null) == interior
			and stage.get_child_count() == 1 and (previous == null or previous.get_parent() == null)
			and assigned >= int(info.mesh_count) and not sun.is_empty() and sun[0].shadow_enabled,
			"arena importada: " + id + " (malhas, mood, céu e luz)")
		previous = active
		if id == "courtyard":
			_check(point_seeds, "brasas do pátio usam as sementes do GLB")
			_check(_courtyard_center_clear(meshes), "pátio sem quads ou malhas de efeito opacos no centro")
		if id == "campo":
			var dome := stage.sky_rig.dome.material_override as ShaderMaterial
			_check(dome.get_shader_parameter(&"meadow_night") == true and float(info.fog.far) == 72.0,
				"campo usa o céu lunar próprio e a neblina da origem")
		if id in ["courtyard", "temploAr"]:
			var weather := active.get_node_or_null("Weather") as GPUParticles3D
			var kind := &"dust" if id == "courtyard" else &"snow"
			_check(weather != null and weather.get_meta("weather") == kind, "clima " + kind + ": " + id)
	stage.set_special_darken(0.65)
	var terrain := stage.materials.create_material(&"cel_env")
	_check(is_equal_approx(float(terrain.get_shader_parameter(&"special_darken")), 0.65)
		and is_equal_approx(float(terrain.get_shader_parameter(&"arena_radius")), stage.radius)
		and terrain.get_shader_parameter(&"fog_range") is Vector3
		and terrain.get_shader_parameter(&"sun_direction") is Vector3, "uniforms de raio, neblina, sol e escurecimento")
	_check(stage.get_arena_info("wild").is_empty() and stage.load_arena("wild").is_empty()
		and stage.arena_id == "temploAr" and stage.get_child_count() == 1, "arena desconhecida não desmonta a arena ativa")
	for id: String in ["harbour", "dakota", "mine", "marMonstro", "stadium", "navioTempestade", "study"]:
		var info := stage.load_arena(id)
		var weather := stage.get_node_or_null("LoadedArena/Weather") as GPUParticles3D
		var rain: bool = weather != null and weather.get_meta("weather") == &"rain" and weather.emitting
		_check(not info.is_empty() and rain == (id != "study"), "chuva inicial: " + id)
	stage.free()


func _courtyard_center_clear(meshes: Array[Node]) -> bool:
	var fight_center := AABB(Vector3(-2.0, -0.1, -0.75), Vector3(4.0, 2.1, 1.5))
	var effect_shader := preload("res://shaders/arena_effect.gdshader")
	for mesh: MeshInstance3D in meshes:
		if not mesh.is_visible_in_tree() or not fight_center.encloses(mesh.global_transform * mesh.get_aabb()):
			continue
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(surface) as ShaderMaterial
			if material != null and material.shader == effect_shader \
					and not material.get_shader_parameter(&"point_seeds") \
					and is_equal_approx(float(material.get_shader_parameter(&"opacity")), 1.0):
				return false
	return true


func _check(condition: bool, label: String) -> void:
	print(("OK: " if condition else "FALHA: ") + label)
	if not condition:
		failures += 1
