class_name Story
extends RefCounted
# the written side of the game: every assets/data/story_*.json merged, the Portuguese names
# (pt_titles.json) and what has been watched and finished (user://story.json)

const DIR := "res://assets/data"
static var save_path := "user://story.json"
## tools only: play the scenes even where they would be skipped
static var force := false
static var _data := {}
static var _titles := {}
static var _loaded := false

static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if v is Dictionary:
		return v
	push_warning("história: JSON inválido em " + path)
	return {}

static func reload() -> void:
	_loaded = true
	_data = {"fights": {}, "chapters": {}}
	_titles = _read(DIR + "/pt_titles.json")
	var files := Array(DirAccess.get_files_at(DIR)).filter(func(f: String): return f.begins_with("story_") and f.ends_with(".json"))
	files.sort()
	for f: String in files:
		var d := _read(DIR + "/" + f)
		for group: String in _data:
			var from: Variant = d.get(group, {})
			if from is Dictionary:
				_merge(_data[group], from)

static func _merge(into: Dictionary, from: Dictionary) -> void:
	for k: Variant in from:
		if into.get(k) is Dictionary and from[k] is Dictionary:
			_merge(into[k], from[k])
		else:
			into[k] = from[k].duplicate(true) if from[k] is Dictionary else from[k]

static func _ensure() -> void:
	if not _loaded:
		reload()

## the usable lines at e.g. ["fights", "cronos", "before"]; empty when nothing is written there
static func lines(path: Array) -> Array:
	_ensure()
	var at: Variant = _data
	for k: String in path:
		if not at is Dictionary or not at.has(k):
			return []
		at = at[k]
	if not at is Array:
		return []
	return at.filter(func(l): return l is Dictionary and str(l.get("text", "")) != "").duplicate(true)

## scenes only in a fight picked from the menu by someone watching: never for the bot or the test scripts
static func enabled(setup: Dictionary) -> bool:
	if force:
		return true
	if not setup.get("story", false) or DisplayServer.get_name() == "headless":
		return false
	for a in OS.get_cmdline_args() + OS.get_cmdline_user_args():
		if a == "--script" or a == "-s" or a == "--bot" or a.begins_with("--frames="):
			return false
	return true

# ---- Portuguese names ----
static func _boss(id: String) -> Dictionary:
	_ensure()
	var all: Variant = _titles.get("bosses", {})
	if all is Dictionary and all.get(id) is Dictionary:
		return all[id]
	return {}

static func boss_name(id: String, fallback: String) -> String:
	return str(_boss(id).get("name", fallback))

static func boss_title(id: String, fallback: String) -> String:
	return str(_boss(id).get("title", fallback))

static func phase_name(id: String, i: int, fallback: String) -> String:
	var list: Variant = _boss(id).get("phases", [])
	if list is Array and i >= 0 and i < list.size() and str(list[i]) != "":
		return str(list[i])
	return fallback

static func arena_name(id: String, fallback: String) -> String:
	_ensure()
	var all: Variant = _titles.get("arenas", {})
	return str(all.get(id, fallback)) if all is Dictionary else fallback

# ---- progress ----
static func progress() -> Dictionary:
	var p := _read(save_path)
	for k: String in ["seen", "chapters"]:
		if not p.get(k) is Dictionary:
			p[k] = {}
	return p

static func _mark(group: String, key: String) -> void:
	var p := progress()
	if p[group].has(key):
		return
	p[group][key] = true
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(p, "\t"))

static func mark_seen(key: String) -> void:
	_mark("seen", key)

static func finish_chapter(id: String) -> void:
	_mark("chapters", id)

static func chapter_done(id: String) -> bool:
	return progress().chapters.has(id)

## how many of a chapter's and its opponents' scenes have been watched
static func seen_count(chapter: String, foes: Array) -> int:
	var n := 0
	for key: String in progress().seen:
		var p := key.split(":")
		if p.size() >= 2 and ((p[0] == "chapter" and p[1] == chapter) or (p[0] == "fight" and p[1] in foes)):
			n += 1
	return n
