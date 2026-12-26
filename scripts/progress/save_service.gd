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
	var path := ProjectSettings.globalize_path(_path(key))
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		error = FileAccess.get_open_error()
		if FileAccess.file_exists(temp):
			DirAccess.remove_absolute(temp)
		return error
	var payload := data if data.has("schema_version") else {
		"schema_version": SCHEMA_VERSION, "data": data,
	}
	var stored := file.store_string(JSON.stringify(payload))
	file.flush()
	error = file.get_error()
	file.close()
	if not stored and error == OK:
		error = ERR_FILE_CANT_WRITE
	if error == OK:
		error = DirAccess.rename_absolute(temp, path)
	if error != OK:
		DirAccess.remove_absolute(temp)
	return error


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
