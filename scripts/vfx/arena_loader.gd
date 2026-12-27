class_name ArenaLoader
extends Node3D

const DATA_ROOT := "res://assets/generated/"
const ARENAS_DATA := "data/arenas.json"
const MOODS_DATA := "data/moods.json"
const ARENAS_WITH_RAIN := ["harbour", "dakota", "mine", "marMonstro", "stadium"]
const CATEGORIES := [&"cel_env", &"cel_tree", &"cel_see", &"surface_water", &"surface_lava",
	&"surface_cloud", &"sky_dome", &"effect", &"emissive"]

var radius := 0.0
var arena_id := ""
var mood_controller: MoodController
var sky_rig: SkyRig
var materials := ArtMaterials.new()

var _active_stage: Node3D
var _arena_index: Dictionary = {}


func list_arenas() -> Array[String]:
	_index_arenas()
	var ids: Array[String] = []
	ids.assign(_arena_index.keys())
	return ids


func get_arena_info(id: String) -> Dictionary:
	_index_arenas()
	var info: Dictionary = _arena_index.get(id, {})
	return info.duplicate(true)


func load_arena(id: String) -> Dictionary:
	var info := get_arena_info(id)
	if info.is_empty():
		return {}
	var path := str(info.get("glb", DATA_ROOT.path_join("arenas").path_join(id + ".glb")))
	if not ResourceLoader.exists(path, "PackedScene"):
		return {}
	var scene := ResourceLoader.load(path, "PackedScene") as PackedScene
	if scene == null:
		return {}
	var geometry := scene.instantiate() as Node3D
	if geometry == null:
		return {}
	if _active_stage != null:
		remove_child(_active_stage)
		_active_stage.queue_free()
	_active_stage = Node3D.new()
	_active_stage.name = "LoadedArena"
	add_child(_active_stage)
	arena_id = id
	radius = float(info.radius)
	var sky: Dictionary = info.get("sky", {})
	var interior := bool(sky.get("is_interior", true))
	materials.set_stage(info)
	_assign_materials(geometry, interior, {})
	_active_stage.add_child(geometry)

	var world := _make_environment(info)
	var sun := _make_lights(info.get("lights", []), world.environment)
	mood_controller = MoodController.new()
	mood_controller.name = "Mood"
	_active_stage.add_child(mood_controller)
	mood_controller.configure(world, sun, materials, MoodController.MOODS_PATH, _read_data(MOODS_DATA))
	mood_controller.apply_arena(info)
	sky_rig = null
	if not interior:
		sky_rig = SkyRig.new()
		sky_rig.name = "SkyRig"
		_active_stage.add_child(sky_rig)
		sky_rig.build(info, materials)
	_make_weather(interior)
	return info


func set_special_darken(amount: float) -> void:
	if mood_controller != null:
		mood_controller.set_special_darken(amount)


func _index_arenas() -> void:
	if not _arena_index.is_empty():
		return
	var data: Variant = _read_data(ARENAS_DATA)
	var entries: Array = data if data is Array else data.get("arenas", [])
	for entry: Dictionary in entries:
		if entry.has("glb"):
			_arena_index[entry.id] = entry


func _read_data(path: String) -> Variant:
	var file := FileAccess.open(DATA_ROOT.path_join(path), FileAccess.READ)
	var session := get_tree().root.get_node_or_null("Session") if is_inside_tree() else null
	if file == null:
		return {}
	if session != null and session.has_method(&"read_data"):
		# O primeiro bake escrevia arenas.json como um array; Session armazena dicionários.
		if path != ARENAS_DATA or file.get_8() != "[".unicode_at(0):
			return session.read_data(path)
		file.seek(0)
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	return parsed if parsed is Dictionary or parsed is Array else {}


func _assign_materials(node: Node, interior: bool, shared: Dictionary) -> void:
	if node is MeshInstance3D and node.mesh != null:
		var extras: Dictionary = node.get_meta("extras", {})
		node.visible = extras.get("visible", true)
		for index in node.mesh.get_surface_count():
			var original: Material = node.get_active_material(index)
			var category := _category(node.name, original, extras)
			var material: ShaderMaterial
			if category in [&"effect", &"emissive"]:
				var options := {}
				if original is BaseMaterial3D:
					options = {&"opacity": original.albedo_color.a,
						&"effect_texture": original.albedo_texture,
						&"has_effect_texture": original.albedo_texture != null}
				if arena_id == "courtyard" and node.mesh is ArrayMesh and node.mesh.surface_get_primitive_type(index) == Mesh.PRIMITIVE_POINTS:
					var bounds: AABB = node.mesh.get_aabb()
					if AABB(Vector3(-0.001, -0.001, -0.001), Vector3.ONE * 1.002).encloses(bounds):
						options[&"point_seeds"] = true
						var extent := radius * 1.6 + 0.3
						node.custom_aabb = AABB(Vector3(-extent, 0.0, -extent), Vector3(extent * 2.0, 13.0, extent * 2.0))
				material = materials.create_material(category, options)
				material.render_priority = clampi(int(extras.get("render_order", 0)), -128, 127)
			else:
				if not shared.has(category):
					var options := {&"baked_interior": true} if category == &"sky_dome" and interior else {}
					shared[category] = materials.create_material(category, options)
				material = shared[category]
			node.set_surface_override_material(index, material)
			if category in [&"effect", &"emissive", &"sky_dome"]:
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if category == &"sky_dome" and not interior:
				node.hide()
	for child in node.get_children():
		_assign_materials(child, interior, shared)


func _category(node_name: StringName, material: Material, extras: Dictionary) -> StringName:
	var tag := StringName(extras.get("category", ""))
	if CATEGORIES.has(tag):
		return tag
	for name: String in [material.resource_name if material != null else "", str(node_name)]:
		for category: StringName in CATEGORIES:
			if name == category or name.begins_with(str(category) + "_"):
				return category
	return &"cel_env"


func _make_environment(info: Dictionary) -> WorldEnvironment:
	var world := WorldEnvironment.new()
	world.name = "Environment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = _color(info.get("background"), Vector3(0.12, 0.15, 0.18))
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment = env
	_active_stage.add_child(world)
	return world


func _make_lights(infos: Array, env: Environment) -> DirectionalLight3D:
	var sun: DirectionalLight3D
	for info: Dictionary in infos:
		var color := _color(info.get("color"), Vector3.ONE)
		var energy := float(info.get("intensity", 1.0))
		var light: Light3D
		match info.get("type"):
			"DirectionalLight":
				light = DirectionalLight3D.new()
				if sun == null or info.get("role") == "sun":
					sun = light
					sun.shadow_enabled = true
			"PointLight":
				light = OmniLight3D.new()
				if float(info.get("distance", 0.0)) > 0.0:
					light.omni_range = float(info.distance)
			"SpotLight":
				light = SpotLight3D.new()
				if float(info.get("distance", 0.0)) > 0.0:
					light.spot_range = float(info.distance)
			"AmbientLight", "HemisphereLight":
				if info.get("role") != "deep":
					env.ambient_light_color = color
					env.ambient_light_energy = energy
		if light == null:
			continue
		light.light_color = color
		light.light_energy = energy
		light.position = ArtMaterials.rgb(info.get("position"), Vector3.ZERO)
		if light is DirectionalLight3D or light is SpotLight3D:
			var direction := ArtMaterials.rgb(info.get("direction"), Vector3.DOWN)
			if not direction.is_zero_approx():
				var up := Vector3.FORWARD if absf(direction.normalized().dot(Vector3.UP)) > 0.99 else Vector3.UP
				light.basis = Basis.looking_at(direction, up)
		_active_stage.add_child(light)
	return sun


func _make_weather(interior: bool) -> void:
	var key := mood_controller.active_mood
	var kind := &"dust"
	if arena_id in ARENAS_WITH_RAIN:
		kind = &"rain"
	elif not interior:
		if key in [&"diaDeNeve", &"nevasca", &"cabanaFria", &"luaNoRio", &"neveNoPoco", &"natalNoPatio"]:
			kind = &"snow"
		elif key in [&"temporal", &"aguaceiro", &"chuvaDeLua", &"tempestadeMar", &"sinoNaChuva"]:
			kind = &"rain"
		elif key in [&"cinzas", &"luaDeCinza"]:
			kind = &"ash"
	if kind == &"dust" and not mood_controller.values.has("dust"):
		return
	var rain := kind == &"rain"
	var snow := kind == &"snow"
	var span := maxf(radius, 4.0)
	var particles := GPUParticles3D.new()
	particles.name = "Weather"
	particles.set_meta("weather", kind)
	particles.amount = 420 if rain else (180 if snow else 64)
	particles.lifetime = 1.0 if rain else (7.0 if snow else 5.0)
	particles.preprocess = particles.lifetime
	particles.visibility_aabb = AABB(Vector3(-span, -6.0, -span), Vector3(span * 2.0, 20.0, span * 2.0))
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.position.y = 7.0 if rain or snow else 2.0
	var drift := ParticleProcessMaterial.new()
	drift.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	drift.emission_box_extents = Vector3(span, 3.0 if rain or snow else 1.5, span)
	drift.direction = Vector3(0.17, -1.0, 0.08) if rain else Vector3(0.5, -0.35, 0.2)
	drift.spread = 4.0 if rain else 35.0
	drift.gravity = Vector3(0.0, -0.05, 0.0)
	drift.initial_velocity_min = 10.0 if rain else 0.22
	drift.initial_velocity_max = 14.0 if rain else (1.0 if snow else 0.52)
	drift.scale_min = 0.5
	drift.scale_max = 1.25
	particles.process_material = drift
	var quad := QuadMesh.new()
	quad.size = Vector2(0.012, 0.23) if rain else Vector2.ONE * (0.045 if snow else 0.027)
	var dust := StandardMaterial3D.new()
	dust.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	dust.albedo_color = Color(mood_controller.dust_color, 0.30 if rain else (0.65 if snow else 0.24))
	quad.material = dust
	particles.draw_pass_1 = quad
	_active_stage.add_child(particles)


static func _color(data: Variant, fallback: Vector3) -> Color:
	var rgb := ArtMaterials.rgb(data, fallback)
	return Color(rgb.x, rgb.y, rgb.z).linear_to_srgb()
