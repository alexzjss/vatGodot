extends RefCounted

const Data = preload("res://scripts/world/gameplay_data.gd")
const TEAM = ["shinkai", "thomas", "mikhail"]
const VERSION = 1
const PATH = "user://vat-wild.json"

var path: String
var state: Dictionary


func _init(slot: String = PATH) -> void:
	path = slot
	state = blank()


static func blank() -> Dictionary:
	var value := Data.BLANK.duplicate(true)
	value.finds = {}
	value.rests = 0
	value.played = 0.0
	value.trail = {}
	return value


func restore() -> Error:
	state = blank()
	if not path.begins_with("user://"):
		return ERR_INVALID_PARAMETER
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	var record: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not record is Dictionary or record.get("v") != VERSION or not _portable(record):
		return ERR_INVALID_DATA
	for key in state:
		if not record.has(key):
			continue
		var value: Variant = record[key]
		var expected := typeof(state[key])
		if expected == TYPE_INT and value is float:
			state[key] = int(value)
		elif expected == TYPE_NIL or expected == typeof(value):
			state[key] = value
	return OK


func persist() -> Error:
	if not path.begins_with("user://") or state.get("v") != VERSION or not _portable(state):
		return ERR_INVALID_DATA
	var pending := path + ".tmp"
	var file := FileAccess.open(pending, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(state))
	var result := file.get_error()
	file.close()
	if result != OK:
		return result
	return DirAccess.rename_absolute(pending, path)


static func _portable(value: Variant) -> bool:
	if value is Dictionary:
		for key in value:
			if not (key is String or key is StringName) or not _portable(key) or not _portable(value[key]):
				return false
	elif value is Array:
		for entry in value:
			if not _portable(entry):
				return false
	elif value is String or value is StringName:
		var id := String(value)
		return not id.contains("/") and not id.contains("\\") and not id.contains("://")
	else:
		return value == null or value is bool or value is int or value is float
	return true
