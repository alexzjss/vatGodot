class_name SaveService
extends RefCounted

const SCHEMA_VERSION := 1

static var base_dir := "user://saves/"


static func read_json(key: String, default_val: Variant = null) -> Variant:
	if not exists(key):
		return default_val
	var file := FileAccess.open(_path(key), FileAccess.READ)
	if file == null:
		return default_val
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK:
		return default_val
	var data: Variant = json.data
	if not data is Dictionary:
		return default_val
	if data.size() == 2 and data.get("schema_version") == SCHEMA_VERSION and data.get("data") is Dictionary:
		return data.data
	return data


static func write_json(key: String, data: Dictionary) -> Error:
	if not _valid_key(key):
		return ERR_INVALID_PARAMETER
	var error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(base_dir))
	if error != OK:
		return error
	var file := FileAccess.open(_path(key), FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var payload := data if data.has("schema_version") else {
		"schema_version": SCHEMA_VERSION, "data": data,
	}
	file.store_string(JSON.stringify(payload))
	file.flush()
	return file.get_error()


static func erase(key: String) -> Error:
	if not _valid_key(key):
		return ERR_INVALID_PARAMETER
	if not exists(key):
		return OK
	return DirAccess.remove_absolute(ProjectSettings.globalize_path(_path(key)))


static func exists(key: String) -> bool:
	return _valid_key(key) and FileAccess.file_exists(_path(key))


static func _path(key: String) -> String:
	return base_dir.path_join(key + ".json")


static func _valid_key(key: String) -> bool:
	return not key.is_empty() and key.is_valid_filename()
