class_name HuntsSave
extends RefCounted

const Store := preload("res://scripts/progress/save_service.gd")
const KEY := "vat_hunts"


static func progress() -> Dictionary:
	var data: Dictionary = Store.read_json(KEY, {})
	for field in ["done", "spared"]:
		if not data.get(field) is Array:
			data[field] = []
	return data


static func close(id: String, spared: bool) -> void:
	var data := progress()
	if not data.done.has(id):
		data.done.append(id)
	data.spared = data.spared.filter(func(value: Variant) -> bool: return value != id)
	if spared:
		data.spared.append(id)
	Store.write_json(KEY, data)


static func wipe() -> void:
	Store.erase(KEY)
