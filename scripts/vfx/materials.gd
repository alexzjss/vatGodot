class_name ArtMaterials
extends RefCounted

const ASSETS := "res://assets/generated/"
const SHEETS := ["grass", "dirt", "rock", "bark", "wood", "blocks", "tiles", "plaster",
	"brick", "cobble", "thatch", "strata", "sand", "shingle", "moss"]
const HERO_SHEETS := ["cloth", "leather", "metal", "skin", "hair"]
const SHADERS := {
	&"cel_env": preload("res://shaders/cel_env.gdshader"),
	&"cel_tree": preload("res://shaders/cel_tree.gdshader"),
	&"cel_see": preload("res://shaders/cel_tree.gdshader"),
	&"cel_fighter": preload("res://shaders/cel_fighter.gdshader"),
	&"outline": preload("res://shaders/outline.gdshader"),
	&"contact_shadow": preload("res://shaders/contact_shadow.gdshader"),
	&"sky_dome": preload("res://shaders/sky_dome.gdshader"),
	&"surface_water": preload("res://shaders/surface_fx.gdshader"),
	&"surface_lava": preload("res://shaders/surface_fx.gdshader"),
	&"surface_cloud": preload("res://shaders/surface_fx.gdshader"),
	&"effect": preload("res://shaders/arena_effect.gdshader"),
	&"emissive": preload("res://shaders/arena_effect.gdshader"),
}
const SCENERY := [&"cel_env", &"cel_tree", &"cel_see", &"sky_dome", &"surface_water",
	&"surface_lava", &"surface_cloud", &"effect", &"emissive"]

static var _textures: Dictionary = {}
static var _stacks: Dictionary = {}

var _assets_root: String
var _load_textures: bool
var _bound: Dictionary = {}
var _lighting: Dictionary = {}
var _mood: Dictionary = {}
var _darken := 0.0


func _init(assets_root: String = ASSETS, load_textures: Variant = null) -> void:
	_assets_root = assets_root
	_load_textures = DisplayServer.get_name() != "headless" if load_textures == null else bool(load_textures)


func create_material(category: StringName, options: Dictionary = {}) -> ShaderMaterial:
	var shader: Shader = SHADERS.get(category)
	if shader == null:
		return null
	var material := ShaderMaterial.new()
	material.shader = shader
	match category:
		&"cel_env":
			var albedo := _stack("albedo", SHEETS, "p/", ".webp", 1024, Color.WHITE)
			var normal := _stack("normal", SHEETS, "p/", "_n.webp", 512, Color(0.5, 0.5, 1.0))
			material.set_shader_parameter(&"has_sheets", albedo != null and normal != null)
			if albedo != null and normal != null:
				material.set_shader_parameter(&"sheets_albedo", albedo)
				material.set_shader_parameter(&"sheets_normal", normal)
		&"cel_tree", &"cel_see":
			material.set_shader_parameter(&"see_through", true)
			material.set_shader_parameter(&"leaf_cards", category == &"cel_tree")
			_bind_texture(material, &"cards", "cards.webp", &"has_cards")
			_bind_texture(material, &"bark", "p/bark.webp", &"has_bark")
		&"cel_fighter":
			if options.get(&"hero_photos", false):
				var photos := _stack("hero", HERO_SHEETS, "c_", ".webp", 512, Color.WHITE)
				material.set_shader_parameter(&"has_hero_photos", photos != null)
				if photos != null:
					material.set_shader_parameter(&"hero_photos", photos)
			material.next_pass = create_material(&"outline")
		&"sky_dome":
			_bind_texture(material, &"clouds", "clouds.webp", &"has_cloud_texture")
			_bind_texture(material, &"stars", "stars.webp", &"has_star_texture")
			_bind_texture(material, &"moon", "moon.webp", &"has_moon_texture")
		&"surface_water", &"surface_lava", &"surface_cloud":
			var kind := [&"surface_water", &"surface_lava", &"surface_cloud"].find(category)
			material.set_shader_parameter(&"surface_type", kind)
			_bind_texture(material, &"rock", "p/rock.webp", &"has_rock_texture")
			_bind_texture(material, &"clouds", "clouds.webp", &"has_cloud_texture")
		&"emissive":
			material.set_shader_parameter(&"emissive", true)
	for key in options:
		if key != &"hero_photos":
			material.set_shader_parameter(key, options[key])
	_bound[material.get_instance_id()] = [weakref(material), category]
	_apply(material, category)
	return material


func set_stage(arena: Dictionary) -> void:
	_lighting.clear()
	_lighting[&"arena_radius"] = float(arena.get("radius", 15.0))
	for light: Dictionary in arena.get("lights", []):
		if light.get("type") == "DirectionalLight" and not _lighting.has(&"sun_direction"):
			_lighting[&"sun_direction"] = -rgb(light.get("direction"), Vector3.DOWN)
			_lighting[&"sun_color"] = rgb(light.get("color"), Vector3.ONE) * float(light.get("intensity", 1.0))
		match light.get("role", ""):
			"sun":
				_lighting[&"sun_direction"] = -rgb(light.get("direction"), Vector3.DOWN)
				_lighting[&"sun_color"] = rgb(light.get("color"), Vector3.ONE) * float(light.get("intensity", 1.0))
			"shade":
				_lighting[&"shade_color"] = rgb(light.get("color"), Vector3(0.36, 0.37, 0.56))
			"deep":
				_lighting[&"deep_color"] = rgb(light.get("color"), Vector3(0.20, 0.20, 0.36))
			"rim":
				_lighting[&"rim_color"] = rgb(light.get("color"), Vector3(1.5, 1.05, 0.62))
	var fog: Variant = arena.get("fog")
	if fog is Dictionary:
		_lighting[&"fog_color"] = rgb(fog.get("color"), Vector3(0.5, 0.5, 0.62))
		var near_dist := float(fog.get("near", 18.0))
		var far_dist := float(fog.get("far", 95.0))
		if fog.get("type") == "exponential":
			var density := maxf(float(fog.get("density", 0.014)), 0.001)
			near_dist = 0.20 / density
			far_dist = 1.75 / density
		_lighting[&"fog_range"] = Vector3(near_dist, maxf(near_dist + 0.001, far_dist), float(fog.get("strength", 0.85)))
	_refresh()


func set_mood(mood: Dictionary, special_darken: float) -> void:
	_mood = mood.duplicate()
	_darken = special_darken
	_refresh()


func _refresh() -> void:
	for id in _bound.keys():
		var entry: Array = _bound[id]
		var material: ShaderMaterial = entry[0].get_ref()
		if material == null:
			_bound.erase(id)
		else:
			_apply(material, entry[1])


func _apply(material: ShaderMaterial, category: StringName) -> void:
	if SCENERY.has(category) or category == &"cel_fighter":
		for key in [&"sun_direction", &"sun_color", &"shade_color", &"deep_color", &"fog_color", &"fog_range"]:
			material.set_shader_parameter(key, _lighting.get(key))
	if SCENERY.has(category):
		material.set_shader_parameter(&"arena_radius", _lighting.get(&"arena_radius"))
		material.set_shader_parameter(&"mood_saturation", _mood.get("sat", 0.88))
		material.set_shader_parameter(&"mood_exposure", _mood.get("expo", 0.91))
		material.set_shader_parameter(&"mood_tint", rgb(_mood.get("tint"), Vector3(0.98, 0.99, 1.02)))
		material.set_shader_parameter(&"special_darken", _darken)
	if category == &"cel_fighter":
		material.set_shader_parameter(&"rim_color", _lighting.get(&"rim_color"))
		material.set_shader_parameter(&"gloss", _mood.get("gloss", 1.0))
		material.set_shader_parameter(&"rim", _mood.get("rim", 1.7))
	if category in [&"cel_env", &"cel_fighter", &"outline"]:
		material.set_shader_parameter(&"ink_strength", _mood.get("line", 1.7))


func _bind_texture(material: ShaderMaterial, parameter: StringName, name: String, flag: StringName) -> void:
	var texture := _texture(name)
	material.set_shader_parameter(flag, texture != null)
	if texture != null:
		material.set_shader_parameter(parameter, texture)


func _texture(name: String) -> Texture2D:
	if not _load_textures:
		return null
	var path := _assets_root.path_join("world/tex").path_join(name)
	if not _textures.has(path):
		if ResourceLoader.exists(path, "Texture2D"):
			_textures[path] = ResourceLoader.load(path, "Texture2D") as Texture2D
		elif FileAccess.file_exists(path):
			var image := Image.new()
			if image.load_webp_from_buffer(FileAccess.get_file_as_bytes(path)) == OK:
				image.generate_mipmaps()
				_textures[path] = ImageTexture.create_from_image(image)
	return _textures.get(path)


func _stack(key: String, names: Array, prefix: String, suffix: String, size: int, empty: Color) -> Texture2DArray:
	if not _load_textures:
		return null
	var cache_key := _assets_root.path_join(key)
	if _stacks.has(cache_key):
		return _stacks[cache_key]
	var images: Array[Image] = []
	var found := false
	var blank := Image.create_empty(size, size, true, Image.FORMAT_RGBA8)
	blank.fill(empty)
	for name: String in names:
		var texture := _texture(prefix + name + suffix)
		var image := texture.get_image() if texture != null else null
		if image == null or image.is_empty():
			images.append(blank)
			continue
		if image.is_compressed() and image.decompress() != OK:
			images.append(blank)
			continue
		image.convert(Image.FORMAT_RGBA8)
		if image.get_size() != Vector2i(size, size):
			image.resize(size, size, Image.INTERPOLATE_LANCZOS)
		image.generate_mipmaps()
		images.append(image)
		found = true
	if not found:
		_stacks[cache_key] = null
		return null
	var texture := Texture2DArray.new()
	if texture.create_from_images(images) != OK:
		return null
	_stacks[cache_key] = texture
	return texture


static func rgb(data: Variant, fallback: Vector3) -> Vector3:
	if data is Array and data.size() >= 3:
		return Vector3(float(data[0]), float(data[1]), float(data[2]))
	if data is Vector3:
		return data
	return fallback
