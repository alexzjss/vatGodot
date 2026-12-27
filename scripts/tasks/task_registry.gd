extends RefCounted

const Task := preload("task_base.gd")
const Flight := preload("flight_task.gd")
const CharlieFlight := preload("charlie_flight_task.gd")
const Ritual := preload("ritual_task.gd")
const Reaping := preload("reaping_task.gd")
const TowerEscape := preload("tower_escape_task.gd")
const Assault := preload("assault_task.gd")
const Journey := preload("journey_task.gd")
const NorteFlight := preload("norte_flight_task.gd")
const NorteDoor := preload("norte_door_task.gd")
const NorteStreets := preload("norte_streets_task.gd")
const Opening := preload("prologue_opening_task.gd")
const Meet := preload("prologue_meet_task.gd")
const Night := preload("prologue_night_task.gd")
const CinzeiroDuel := preload("cinzeiro_duel_task.gd")
const CinzeiroScene := preload("cinzeiro_scene_task.gd")
const Campaign := preload("campaign_task.gd")
const Hunt := preload("hunts/hunt_task.gd")
const Coliseum := preload("coliseum_task.gd")
const Frontier := preload("frontier_task.gd")
const Wild := preload("wild_task.gd")
const CATALOG_PATH := "res://assets/data/bosses.json"
const CAMPAIGN_PATH := "res://assets/data/tasks.json"

var _factories := {
	&"Flight": func() -> Task: return CharlieFlight.new(),
	&"Ritual": func() -> Task: return Ritual.new(),
	&"Reaping": func() -> Task: return Reaping.new(),
	&"Escape": func() -> Task: return TowerEscape.new(),
	&"Refuge": func() -> Task: return TowerEscape.new(),
	&"Duo": func() -> Task: return Ritual.new(),
	&"Below": func() -> Task: return Ritual.new(),
	&"Assault": func() -> Task: return Assault.new(),
	&"Journey": func() -> Task: return Journey.new(),
	&"Walk": func() -> Task: return Journey.new(),
	&"Opening": func() -> Task: return Opening.new(),
	&"Meet": func() -> Task: return Meet.new(),
	&"Night": func() -> Task: return Night.new(),
	&"Voo": func() -> Task: return NorteFlight.new(),
	&"Porta": func() -> Task: return NorteDoor.new(),
	&"Ruas": func() -> Task: return NorteStreets.new(),
	&"Duelo": func() -> Task: return CinzeiroDuel.new(),
	&"Cinzas": func() -> Task: return CinzeiroScene.new(),
	&"Conves": func() -> Task: return CinzeiroScene.new(),
}
var _boss_factories := {}
var _known := {}
var _by_boss := {}
var _campaign := {}
var _campaign_defaults := {}
var _side := {}


func _init() -> void:
	if FileAccess.file_exists(CATALOG_PATH):
		var entries: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
		if entries is Dictionary:
			load_catalog(entries)
	if FileAccess.file_exists(CAMPAIGN_PATH):
		var entries: Variant = JSON.parse_string(FileAccess.get_file_as_string(CAMPAIGN_PATH))
		if entries is Dictionary:
			_load_campaign(entries.get("bosses", {}))
	_load_side()


func _load_side() -> void:
	var hunts := Hunt.load_data(Hunt.PATH)
	if not hunts.is_empty():
		_add_side(&"hunts", &"Camp", &"hunts", Hunt)
	for row: Dictionary in hunts.get("routes", {}).values():
		_add_side(StringName(row.boss), StringName(row.task), &"hunts", Hunt)
	var river: Dictionary = hunts.get("river", {})
	if not river.is_empty():
		_add_side(StringName(river.boss), StringName(river.task), &"hunts", Hunt)
	var coliseum := Coliseum.load_data(Coliseum.PATH)
	for key in coliseum.get("order", []):
		_add_side(StringName(key), &"Bout", &"coliseum", Coliseum)
	for key in coliseum.get("frontier", {}):
		var task: StringName = task_id(coliseum.frontier[key].get("task"))
		if task != &"":
			_add_side(StringName(key), task, &"frontier", Frontier)
	var world := Wild.load_data(Wild.PATH)
	for key in world.get("bosses", {}):
		var task: StringName = task_id(world.bosses[key].get("task"))
		if task != &"":
			_add_side(StringName(key), task, &"wild", Wild)


func _add_side(boss: StringName, task: StringName, scope: StringName, script: GDScript) -> void:
	_side[boss] = {"id": task, "scope": scope, "script": script}
	_known[task] = true


func load_catalog(entries: Dictionary) -> void:
	_known.clear()
	_by_boss.clear()
	for key in entries:
		if not entries[key] is Dictionary:
			continue
		var row: Dictionary = entries[key]
		var id := task_id(row.get("task"))
		if id != &"":
			_known[id] = true
			_by_boss[StringName(key)] = id


func task_id(value: Variant) -> StringName:
	if value is Dictionary:
		value = value.get("$js")
	return StringName(value) if value is String or value is StringName else &""


func _load_campaign(entries: Dictionary) -> void:
	for key in entries:
		var boss := StringName(key)
		var definition: Dictionary = entries[key]
		var id := task_id(definition.get("id"))
		if id == &"" or _by_boss.get(boss) != id or not Campaign.supports(definition):
			continue
		_campaign[boss] = definition.merged({"boss": boss}, true)
		if not _campaign_defaults.has(id):
			_campaign_defaults[id] = boss
		else:
			_campaign_defaults[id] = &""


func register(id: StringName, factory: Callable) -> bool:
	if id == &"" or not factory.is_valid() or has_implementation(id):
		return false
	_factories[id] = factory
	return true


func register_for_boss(boss: StringName, factory: Callable) -> bool:
	if not _by_boss.has(boss) or not factory.is_valid() or _boss_factories.has(boss):
		return false
	_boss_factories[boss] = {"id": _by_boss[boss], "factory": factory}
	return true


func knows(id: StringName) -> bool:
	return _known.has(id) or _factories.has(id)


func has_implementation(id: StringName) -> bool:
	return _factories.has(id) or _campaign_defaults.has(id) or _side.values().any(
		func(row: Dictionary) -> bool: return row.id == id)


func create(value: Variant, data := {}) -> Task:
	var id := task_id(value)
	if id == &"Flight" and StringName(data.get("arena", "")) == &"gallery":
		return _instantiate(id, func() -> Task: return Flight.new(), data)
	if _factories.has(id):
		return _instantiate(id, _factories[id], data)
	var scope := StringName(data.get("scope", ""))
	var requested := StringName(data.get("boss", ""))
	if requested != &"" and _side.has(requested) and _side[requested].id == id:
		if scope == &"" or _side[requested].scope == scope:
			return _create_side(id, requested, data)
		return null
	if requested == &"" and scope != &"campaign" and (scope != &"" or id not in [&"Camp", &"Judgement", &"Square"]):
		var options := _side.keys().filter(func(key: StringName) -> bool:
			return _side[key].id == id and (scope == &"" or _side[key].scope == scope))
		if options.size() == 1:
			return _create_side(id, options[0], data)
		if id == &"Bout" and not options.is_empty():
			return _create_side(id, options[0], data)
	if scope != &"" and scope != &"campaign":
		return null
	var boss: StringName = StringName(data.get("boss", _campaign_defaults.get(id, &"")))
	var definition: Dictionary = _campaign.get(boss, {})
	if definition.is_empty() or task_id(definition.id) != id:
		return null
	var instance := Campaign.new()
	instance.id = id
	instance.configure(definition)
	instance.setup(data.merged({"boss": boss}, true))
	return instance


func create_for_boss(boss: StringName, data := {}) -> Task:
	data = data.merged({"boss": boss}, true)
	if data.has("task"):
		return create(data.task, data)
	var id: StringName = _by_boss.get(boss, &"")
	if _boss_factories.has(boss) and _boss_factories[boss].id == id:
		return _instantiate(id, _boss_factories[boss].factory, data)
	if _side.has(boss):
		return create(_side[boss].id, data)
	return create(id, data)


func _create_side(id: StringName, boss: StringName, data: Dictionary) -> Task:
	var instance: Task = _side[boss].script.new()
	instance.id = id
	instance.setup(data.merged({"boss": boss}, true))
	return instance


func _instantiate(id: StringName, factory: Callable, data: Dictionary) -> Task:
	if not factory.is_valid():
		return null
	var instance: Variant = factory.call()
	if not instance is Task:
		return null
	instance.id = id
	instance.setup(data)
	return instance
