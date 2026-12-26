class_name MoodController
extends Node

signal dust_changed(color: Color)

const DEFAULT := {
	"sat": 0.88, "expo": 0.91, "tint": [0.98, 0.99, 1.02], "bloom": 0.65,
	"gloss": 1.0, "rim": 1.7, "line": 1.7, "glow": 1.15,
}
const DARK_TINT := Vector3(0.30, 0.36, 0.54)
const MOODS_PATH := "res://assets/generated/data/moods.json"

var active_mood: StringName = &"padrao"
var values := DEFAULT.duplicate(true)
var dust_color := Color.WHITE
var special_darken := 0.0

var _manifest: Dictionary = {}
var _world: WorldEnvironment
var _sun: DirectionalLight3D
var _materials: ArtMaterials
var _ambient_color := Color.WHITE
var _sun_color := Color.WHITE


func configure(world: WorldEnvironment, sun: DirectionalLight3D = null,
		materials: ArtMaterials = null, path: String = MOODS_PATH, manifest: Variant = null) -> void:
	_world = world
	_sun = sun
	_materials = materials
	if _world != null:
		if _world.environment == null:
			_world.environment = Environment.new()
		else:
			_world.environment = _world.environment.duplicate()
		_ambient_color = _world.environment.ambient_light_color
	if _sun != null:
		_sun_color = _sun.light_color
	_manifest = manifest if manifest is Dictionary else {}
	if manifest == null and FileAccess.file_exists(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary:
			_manifest = parsed
	apply_mood(active_mood)


func apply_arena(arena: Dictionary) -> void:
	var mapping: Dictionary = _manifest.get("arenas", {})
	apply_mood(StringName(arena.get("mood", mapping.get(arena.get("id", ""), &"padrao"))))
	if _materials != null:
		_materials.set_stage(arena)


func apply_mood(key: StringName) -> void:
	var definitions: Dictionary = _manifest.get("definitions", {})
	active_mood = key if definitions.get(key) is Dictionary else &"padrao"
	values = DEFAULT.duplicate(true)
	var definition: Variant = definitions.get(active_mood)
	if definition is Dictionary:
		values.merge(definition, true)
	dust_color = Color.from_string(str(values.get("dust", "")), Color.WHITE)
	dust_changed.emit(dust_color)
	_apply()


func set_special_darken(amount: float) -> void:
	special_darken = clampf(amount, 0.0, 1.0)
	_apply()


func _apply() -> void:
	var tint := ArtMaterials.rgb(values.get("tint"), Vector3.ONE)
	var fallback_tint := tint * Vector3.ONE.lerp(DARK_TINT, special_darken)
	if _materials != null:
		_materials.set_mood(values, special_darken)
	if _world != null:
		var env := _world.environment
		env.glow_enabled = float(values.bloom) > 0.0
		env.glow_intensity = float(values.glow)
		env.glow_strength = float(values.bloom)
		env.glow_bloom = float(values.bloom)
		if _materials == null:
			env.adjustment_enabled = true
			env.adjustment_saturation = float(values.sat)
			env.adjustment_brightness = float(values.expo) * lerpf(1.0, 0.36, special_darken)
		env.ambient_light_color = _color_mult(_ambient_color, fallback_tint)
	if _sun != null:
		_sun.light_color = _color_mult(_sun_color, fallback_tint)


static func _color_mult(color: Color, factor: Vector3) -> Color:
	return Color(color.r * factor.x, color.g * factor.y, color.b * factor.z, color.a)
