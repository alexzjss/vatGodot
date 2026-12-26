class_name OptionsStore
extends RefCounted

const Store := preload("res://scripts/progress/save_service.gd")
const KEY := "cronos-opt"
const DEFAULTS := {
	"shake": 1, "flash": 1, "cuts": 1, "quality": "Auto", "hero": "shinkai",
	"boss": "cronos", "sfx": 0.8, "mus": 0.6,
}


static func load_options() -> Dictionary:
	var options := DEFAULTS.duplicate()
	options.merge(Store.read_json(KEY, {}), true)
	return options


static func save_options(opt: Dictionary) -> void:
	Store.write_json(KEY, opt)


static func set_option(key: String, value: Variant) -> void:
	var options := load_options()
	options[key] = value
	save_options(options)


static func reset() -> Dictionary:
	Store.erase(KEY)
	return DEFAULTS.duplicate()
