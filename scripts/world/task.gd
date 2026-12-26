extends RefCounted

const Data = preload("res://scripts/world/data.gd")
const Save = preload("res://scripts/world/save.gd")
const Secrets = preload("res://scripts/world/secrets.gd")
const Dungeons = preload("res://scripts/world/dungeons.gd")
const Great = preload("res://scripts/world/great.gd")
const Globe = preload("res://scripts/world/globe.gd")
const Rooms = preload("res://scripts/world/rooms.gd")
const Road = preload("res://scripts/world/road.gd")
const Regions = preload("res://scripts/world/regions.gd")
const Land = preload("res://scripts/world/land.gd")
const Travel = preload("res://scripts/world/travel.gd")
const Horses = preload("res://scripts/world/horses.gd")
const Allies = preload("res://scripts/world/allies.gd")
const Field = preload("res://scripts/world/field.gd")
const Foes = preload("res://scripts/world/foes.gd")
const Finds = preload("res://scripts/world/finds.gd")
const Progress = preload("res://scripts/world/progress.gd")
const ENTRY_FLAGS = {"d_cata": "e_tomb", "d_engine": "e_lift", "d_ice": "e_ice"}
const INFINITY_REACH = 5.0

var save_game: Save
var state: Dictionary
var secrets: Secrets
var travel := Travel.new()
var horses := Horses.new()
var allies := Allies.new()
var field: Field
var hero := "shinkai"
var zone := "land"
var back := Vector3.ZERO
var find_cache := {}
var _f_cell := Vector2i.MAX
var groups := []
var _g_cell := Vector2i.MAX
var _persistent: bool
var _night_wait := 0.0
var _ambush_sequence := 0


func _init(slot: String = Save.PATH, session: Node = null, persistent: bool = true) -> void:
	_persistent = persistent
	save_game = Save.new(slot)
	if _persistent:
		save_game.restore()
	state = save_game.state
	secrets = Secrets.new(state)
	field = Field.new(session)
	var lead: String = state.lead
	if lead in Save.TEAM:
		hero = lead


func switch_hero(id: String) -> bool:
	if field.battle or travel.mounted or not allies.can_switch(id):
		return false
	if hero != id:
		travel.iron = false
		hero = id
		state.lead = id
	return true


func camp_start() -> Vector3:
	var camp := Road.camp(state.camp)
	if camp.is_empty():
		camp = Road.camp("start")
	travel.yaw = camp.yaw
	return Data.point(camp.at)


func entry_allowed(id: String) -> bool:
	if id == "d_bunker":
		return bool(state.flags.get("cut", false))
	if id == "d_well":
		return hero in ["thomas", "mikhail"]
	if ENTRY_FLAGS.has(id):
		return secrets.has(ENTRY_FLAGS[id])
	return true


func entrance(id: String) -> Vector3:
	var p: Array = Dungeons.LAND_ENTRANCES.get(id, [])
	if not p.is_empty():
		return Vector3(p[0], 0, p[1])
	if Rooms.ROOMS.has(id) and Rooms.ROOMS[id].door is Dictionary:
		return Data.point(Rooms.ROOMS[id].door)
	if id in ["domino", "infinity"]:
		p = Great.DOMINO_DOOR if id == "domino" else Great.INFINITY_DOOR
		return Vector3(p[0], 0, p[1])
	if id in ["giza", "forja"]:
		var site := Globe.place_of("T-07" if id == "giza" else "M-17")
		p = Great.GIZA_DOOR if id == "giza" else Great.FORGE_GATE
		return Vector3(site.x + p[0], 0, site.z + p[1])
	return Vector3.INF


func enter(id: String, position: Vector3) -> Dictionary:
	if field.battle or travel.swimming or travel.mounted or zone != "land" or not entry_allowed(id):
		return {}
	var at := entrance(id)
	if Secrets.flat_distance(at, position) >= (INFINITY_REACH if id == "infinity" else 3.4):
		return {}
	back = position
	return _arrive(id)


func _arrive(id: String, point: Dictionary = {}, yaw: float = PI) -> Dictionary:
	var data: Dictionary = Dungeons.DUNGEONS.get(id, Rooms.ROOMS.get(id, Great.DEEP.get(id, {})))
	if data.is_empty() and id in ["domino", "infinity"]:
		data = Great.DOMINO if id == "domino" else Great.INFINITY
	if data.is_empty():
		return {}
	change_zone(id)
	return {"at": Data.point(data.start if point.is_empty() else point), "yaw": data.get("yaw", yaw) if point.is_empty() else yaw}


func leave(p: Vector3) -> Dictionary:
	if field.battle or zone == "land":
		return {}
	var data: Dictionary = Dungeons.DUNGEONS.get(zone, Rooms.ROOMS.get(zone, Great.DEEP.get(zone, {})))
	if data.is_empty() and zone in ["domino", "infinity"]:
		data = Great.DOMINO if zone == "domino" else Great.INFINITY
	if not data.has("out") or Secrets.flat_distance(p, Data.point(data.out)) >= 2.8:
		return {}
	if data.has("up"):
		return _arrive(data.up[0], data.up[1], data.up[2])
	change_zone("land")
	return {"at": back, "yaw": 0.0}


func change_zone(id: String) -> void:
	zone = id
	secrets.change_zone(id)
	travel.swimming = false
	travel.gliding = false
	travel.vertical = 0.0
	travel.horizontal = Vector3.ZERO
	travel.coil = 0.0
	_g_cell = Vector2i.MAX
	if id == "d_cata" and secrets.has("c_prizec"):
		Progress.give(state, {"item": "lampiao"})
	if id == "d_well" and secrets.has("p_prizec"):
		Progress.give(state, {"item": "botas"})
	if id == "d_engine" and secrets.has("m_prizec"):
		Progress.give(state, {"item": "carretel"})


func use_tool(id: String, p: Vector3, end: Vector3, clear_path: Callable, night: bool) -> bool:
	if not travel.can_attack() or field.battle or not secrets.can_use(hero, id):
		return false
	match id:
		"lampiao":
			return secrets.lamp.use(hero, state.items, p)
		"botas":
			travel.iron = not travel.iron
			return true
		"carretel":
			return secrets.stake(hero, p, clear_path)
		_:
			return secrets.touch(hero, id, p, end, night)


func rest(id: String) -> bool:
	if field.battle or zone != "land" or not Road.rest(state, id):
		return false
	allies.rest()
	field.defeated.clear()
	if _persistent:
		save_game.persist()
	return true


func _finds(p: Vector3) -> Array:
	var cell := Vector2i(floori(p.x / Finds.SIDE), floori(p.z / Finds.SIDE))
	if cell != _f_cell:
		var next := {}
		for z in range(-1, 2):
			for x in range(-1, 2):
				var key := cell + Vector2i(x, z)
				next[key] = find_cache[key] if find_cache.has(key) else Finds.roll(key.x, key.y)
		find_cache = next
		_f_cell = cell
	return find_cache.values()


func choices(p: Vector3, night: bool) -> Array:
	if field.battle or travel.swimming:
		return []
	if travel.mounted:
		return [{"key": "dismount", "text": "Desmontar", "at": p}]
	var options := []
	var secret := secrets.nearest(p, hero, night)
	if not secret.is_empty():
		options.append(secret)
	if zone == "land":
		for id: String in Dungeons.DUNGEONS.keys() + Rooms.ROOMS.keys() + ["domino", "infinity", "giza", "forja"]:
			var at := entrance(id)
			if Secrets.flat_distance(p, at) < (INFINITY_REACH if id == "infinity" else 2.6):
				if entry_allowed(id):
					options.append({"key": "enter", "id": id, "text": "Entrar", "at": at})
				elif id == "d_bunker":
					options.append({"key": "cut", "text": "Olhar o corte", "at": at})
		options.append_array(Road.nearby(p))
		var horse := horses.near(p)
		if horse >= 0:
			options.append({"key": "mount", "id": horse, "text": "Montar", "at": horses.list[horse].at})
		for find: Dictionary in _finds(p):
			if not find.is_empty() and Secrets.flat_distance(p, find.at) < Finds.REACH and Finds.ready(state, find):
				options.append({"key": "find", "text": Finds.LABELS[find.kind], "at": find.at, "find": find})
	else:
		var data: Dictionary = Dungeons.DUNGEONS.get(zone, Rooms.ROOMS.get(zone, Great.DEEP.get(zone, {})))
		if data.is_empty() and zone in ["domino", "infinity"]:
			data = Great.DOMINO if zone == "domino" else Great.INFINITY
		if data.has("out") and Secrets.flat_distance(p, Data.point(data.out)) < 2.8:
			options.append({"key": "leave", "text": data.get("leave", "Subir"), "at": Data.point(data.out)})
		for note: Array in data.get("read", []):
			var at := Data.point(note[0])
			if Secrets.flat_distance(p, at) < 2:
				options.append({"key": "sign", "text": "Examinar", "at": at, "line": note[2]})
		if zone == "in-bar" and Secrets.flat_distance(p, Vector3(-5, 0, 0)) < 2.2:
			options.append({"key": "gym", "text": "Entrar", "at": Vector3(-5, 0, 0)})
	for loot: Array in Data.LOOT:
		if loot[0] not in state.taken and loot[1] == zone:
			var loc := Data.point(loot[2])
			if Secrets.flat_distance(p, loc) < 2.3:
				options.append({"key": "loot", "text": "Examinar", "id": loot[0], "at": loc, "give": loot[3]})
	for id: String in allies.members:
		var ally: Dictionary = allies.members[id]
		if id != hero and ally.hp <= 0 and Secrets.flat_distance(p, ally.at) < 2.4:
			options.append({"key": "revive", "text": "Levantar", "at": ally.at, "id": id})
	options.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Secrets.flat_distance(p, a.at) < Secrets.flat_distance(p, b.at))
	return options


func encounter_step(p: Vector3, night: bool, dt := 0.0) -> void:
	if not field.can_engage() or not travel.can_attack():
		return
	var cell := Vector2i(floori(p.x / Finds.LAIR), floori(p.z / Finds.LAIR))
	if cell != _g_cell:
		groups = Foes.groups(zone, p)
		_g_cell = cell
	for group: Dictionary in groups:
		if not Foes.eligible(group, state.flags, night) or field.defeated.has(group.id):
			continue
		var at: Vector3 = Data.point(group.at) if group.at is Dictionary else group.at
		var distance := Secrets.flat_distance(p, at)
		if distance > 35:
			continue
		if distance < (6 if group.get("tight", false) else 18):
			if field.begin(group, _field_party()):
				return
	if dt > 0.0 and night and zone == "land":
		_night_wait -= dt
		if _night_wait <= 0.0:
			_night_wait = randf_range(55.0, 95.0)
			_night_ambush(p)


func _field_party() -> Array:
	var party: Array = [hero]
	for id in Save.TEAM:
		if id != hero and allies.can_switch(id):
			party.append(id)
	return party


func _night_ambush(p: Vector3) -> bool:
	var region := Land.region(p.x, p.z)
	if region in ["start", "city"] or Land.covered(p.x, p.z):
		return false
	for camp: Dictionary in Regions.SPOTS.camps.values():
		if Secrets.flat_distance(p, Data.point(camp.at)) < 22.0:
			return false
	var angle := randf() * TAU
	var at := p + Vector3(sin(angle), 0.0, cos(angle)) * 15.0
	if absf(Land.floor(at.x, at.z) - p.y) > 3.0 or Travel.water_at(at.x, at.z, zone) >= 0.95:
		return false
	var kinds: Array = ["w_rime", "w_rime"] if region in ["snow", "white"] else [
		["w_wraith", "w_wraith"], ["w_wraith", "w_hollow"], ["w_wraith", "w_wraith", "w_wraith"]].pick_random()
	_ambush_sequence += 1
	return field.begin({"id": "ambush_%d" % _ambush_sequence, "zone": zone, "at": at,
		"kinds": kinds, "mul": 0.9, "ambush": true}, _field_party())
