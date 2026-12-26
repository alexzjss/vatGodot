extends RefCounted

const DATA := "res://assets/data/"

var _bosses: Dictionary = {}
var _tuning: Dictionary = {}
var error := ""


func load_data(folder := DATA) -> bool:
	error = ""
	_bosses = _read(folder.path_join("bosses.json"))
	_tuning = _read(folder.path_join("boss_tuning.json"))
	return error.is_empty()


func _read(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		error = "%s: %s" % [path, error_string(FileAccess.get_open_error())]
		return {}
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK or not parser.data is Dictionary:
		error = "%s:%d: %s" % [path, parser.get_error_line(), parser.get_error_message()]
		return {}
	return parser.data


func ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for key: String in _bosses:
		result.append(StringName(key))
	return result


func boss(id: StringName) -> Dictionary:
	return _bosses.get(String(id), {}).duplicate(true)


func tuning() -> Dictionary:
	return _tuning.duplicate(true)


func attack(id: StringName, attack_id: StringName) -> Dictionary:
	var attacks: Dictionary = _bosses.get(String(id), {}).get("attacks", {})
	return attacks.get(String(attack_id), {}).duplicate(true)


func phase(id: StringName, index: int) -> Dictionary:
	var entry: Dictionary = _bosses.get(String(id), {})
	var phases: Array = entry.get("phases", [])
	if index < 0 or index >= phases.size():
		return {}
	var tune: Dictionary = _tuning.TUNE.boss.duplicate(true)
	tune.merge(entry.get("tune", {}), true)
	var hard: Dictionary = _tuning.TUNE.hard
	var gap: Array = tune.gap[mini(index, tune.gap.size() - 1)]
	var openers: Array = entry.get("opener", [])
	return {
		"index": index,
		"stage": 2 if index > 0 and index == phases.size() - 1 else index,
		"card": phases[index].duplicate(),
		"max_hp": tune.get("hp", 0.0) if tune.get("hp", 0.0) > 0.0 else tune.phaseHp[mini(index, tune.phaseHp.size() - 1)],
		"rate": tune.rate[mini(index, tune.rate.size() - 1)] * hard.rate,
		"gap": [gap[0] * hard.gap, gap[1] * hard.gap],
		"opener": openers[index].duplicate() if index < openers.size() else [],
	}
