class_name WorldSave
extends RefCounted
# the journey through the open world, kept in user://world.json

## tests point this somewhere else
static var path := "user://world.json"

static func fresh() -> Dictionary:
	return {"version": 1, "pos": [], "cam": 0.0, "leader": 0, "found": [], "cleared": [], "bosses": [], "loot": [],
		"camp": "start", "camps": ["start"], "souls": 0, "mats": {}, "relics": [], "notes": [], "seeds": 0, "points": 0, "seen": []}

## what is on disk, over a fresh journey: a missing or broken file is just a new one
static func read() -> Dictionary:
	var out := fresh()
	if not FileAccess.file_exists(path):
		return out
	var got: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if got is Dictionary:
		for k: String in out:
			if got.has(k) and typeof(got[k]) == typeof(out[k]):
				out[k] = got[k]
			elif got.has(k) and got[k] is float and out[k] is int:
				out[k] = int(got[k])
	return out

static func write(state: Dictionary) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(state))
	return true
