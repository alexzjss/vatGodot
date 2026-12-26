extends "side_encounter.gd"

const PATH := "res://assets/data/wild_encounters.json"

var defeated := []
var groups := {}
var _catalog := {}
var _guard := 0.0
var _intro := 0.0
var _rng := RandomNumberGenerator.new()


func setup(data: Dictionary = {}) -> void:
	super.setup(data)
	_catalog = load_data(PATH)
	groups = {}
	defeated = data.get("defeated_groups", []).duplicate()
	_guard = 0.0
	_intro = 0.0
	_rng.seed = int(data.get("seed", 0))
	var row: Dictionary = _catalog.get("bosses", {}).get(boss_id, {})
	if row.get("task") != String(id):
		finish(&"invalid")
		return
	if id != &"Land":
		_intro = 9.4 if id == &"Hollow" else 10.0
		hud.cinematic = true
		if data.get("back") is Vector3:
			player.position = data.back
	elif data.get("back") is Vector3:
		player.position = data.back
		player.yaw = float(data.get("yaw", PI))
	_refresh()


func _on_step(dt: float) -> void:
	if _step_exit(dt):
		return
	if player.get("hp", 1.0) <= 0.0:
		if id == &"Land":
			finish(&"defeat")
		else:
			_begin_exit(3.4, _land_leg().merged({"lost": true}))
		return
	if _intro > 0.0:
		_intro = maxf(0.0, _intro - dt)
		if _intro == 0.0:
			hud.cinematic = false
			emit_feedback(&"fight_start", {"boss": boss_id})
	elif id == &"Land":
		_guard -= dt
		if _guard <= 0.0:
			_guard = .25
			_scan()
	_refresh()


func _scan() -> void:
	var point: Vector3 = player.get("position", Vector3.INF)
	var zone: StringName = StringName(context.get("zone", "land"))
	var night: bool = context.get("night", false)
	var active := 0
	for group: Dictionary in groups.values():
		active += group.members.size()
	for row: Dictionary in _catalog.groups:
		var key := StringName(row.id)
		if row.zone != zone or key in defeated or (row.has("until_chapter") and row.until_chapter in context.get("cleared_chapters", [])):
			continue
		var origin := _vec(row.at)
		var distance := Vector2(origin.x - point.x, origin.z - point.z).length()
		if not groups.has(key):
			if distance > 58.0 or active > 9 or (row.get("night", false) and not night):
				continue
			var members := {}
			var kinds: Array = row.kinds.duplicate()
			if night and zone == &"land" and not row.get("great") and not row.get("tight") and kinds.size() < 3 and not context.get("city_open", false):
				kinds.append("w_wraith")
			for i in kinds.size():
				var token := StringName("%s:%d" % [key, i])
				var kind := StringName(kinds[i])
				var hp: float = _catalog.bosses[kind].tune.phaseHp[0] * float(row.get("mul", 1.0))
				var angle := float(i) / kinds.size() * TAU + 1.0
				var radius := (1.8 if row.get("tight", false) else 3.4) if kinds.size() > 1 else 0.0
				members[token] = {"kind": kind, "hp": roundf(hp), "position": origin + Vector3(sin(angle), 0.0, cos(angle)) * radius}
				emit_feedback(&"spawn", members[token].merged({"id": token, "group": key}))
			active += members.size()
			groups[key] = {"state": &"lurk", "members": members, "give": row.get("give", {})}
		var group: Dictionary = groups[key]
		var nearest := INF
		for member: Dictionary in group.members.values():
			nearest = minf(nearest, Vector2(point.x - member.position.x, point.z - member.position.z).length())
		var great: bool = row.get("great", false) != false
		var wake := (20.0 if great else 15.0) + (3.0 if night else 0.0)
		if group.state == &"lurk":
			if nearest < wake * (.7 if context.get("veludo", false) else 1.0):
				group.state = &"fight"
				emit_feedback(&"group_awakened", {"id": key, "card": row.get("card", [])})
			elif distance > 88.0:
				groups.erase(key)
				emit_feedback(&"group_despawned", {"id": key})
		elif nearest > 46.0 or distance > (80.0 if great else 62.0):
			group.state = &"lurk"


func enter_encounter(target: StringName) -> bool:
	if id != &"Land" or is_finished() or _outro >= 0.0 or _in_combat() or target not in [&"sata", &"mamonwild"]:
		return false
	var row: Dictionary = _catalog.bosses[target]
	if target == &"mamonwild" and context.get("allies", []).any(func(ally: Dictionary) -> bool: return ally.get("fell", false)):
		return false
	_begin_exit(.8, {"boss": target, "arena": StringName(row.arena), "task": StringName(row.task), "walked": true})
	return true


func on_kill(target: StringName, details := {}) -> void:
	if is_finished() or _outro >= 0.0 or _intro > 0.0:
		return
	if id == &"Land":
		for key in groups.keys():
			var group: Dictionary = groups[key]
			if group.state != &"fight" or not group.members.has(target):
				continue
			var kind: Dictionary = _catalog.kinds[group.members[target].kind]
			group.members.erase(target)
			var loot := {"souls": kind.souls, "materials": {}}
			for drop: Array in kind.get("drop", []):
				if _rng.randf() < float(drop[1]):
					loot.materials[drop[0]] = drop[2]
			emit_feedback(&"reward", loot)
			if group.members.is_empty():
				if not group.give.is_empty():
					emit_feedback(&"reward", group.give)
				groups.erase(key)
				defeated.append(key)
				emit_feedback(&"group_cleared", {"id": key})
			super.on_kill(target, details)
			return
	elif target == boss_id:
		super.on_kill(target, details)
		var leg := _land_leg()
		leg.merge({"won": boss_id, "yaw": PI, "back": _vec(_catalog.return_points[boss_id])})
		if not context.get("claimed", []).has(boss_id):
			var prize := {"items": ["noite"], "points": 3, "souls": 2200, "materials": {"amber": 2}}
			if id == &"Square":
				prize = {"relics": ["Anel daquele que observa"], "points": 4, "souls": 3200,
					"materials": {"horn": 4, "amber": 3}, "flasks": 1}
			emit_feedback(&"reward", prize)
		_begin_exit(10.3 if id == &"Hollow" else 10.5, leg)


func _land_leg() -> Dictionary:
	return {"boss": &"wild", "arena": &"wild", "task": &"Land", "walked": true}


func _in_combat() -> bool:
	return groups.values().any(func(g: Dictionary) -> bool: return g.state == &"fight")


func _refresh() -> void:
	set_objective(&"wild", {"combat": _in_combat() if id == &"Land" else _intro <= 0.0,
		"groups": groups, "phase": phase, "defeated": defeated})


static func _vec(row: Array) -> Vector3:
	return Vector3(row[0], row[1], row[2])
