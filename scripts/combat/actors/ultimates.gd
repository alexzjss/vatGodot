class_name UltimateRunner
extends RefCounted

signal event(kind: StringName, data: Dictionary)

const Roster := preload("res://scripts/combat/actors/roster.gd")
const DEFAULTS := {"shinkai": &"thousand", "thomas": &"doentio", "mikhail": &"wakaze", "kaizerluz": &"solcruz"}

var roster: Roster
var id: StringName
var time := 0.0
var active := false
var darkened := false
var _scene: Dictionary
var _hits: Array
var _index := 0
var _hit_index := 0
var _pre := 0.0
var _sealed := false
var _cue := false
var _bonus := 1.0


func _init(data: Roster = null) -> void:
	roster = data if data != null else Roster.new()


func start(hero: StringName, ultimate: StringName, aura: float, zen_ready: bool, distance: float, target: Dictionary = {}) -> bool:
	var rules: Dictionary = roster.RULES.get("ult", {})
	if active or rules.is_empty() or roster.get_hero(hero).is_empty() or aura < rules.cost or not zen_ready:
		return false
	if distance > rules.range or not target.get("hittable", true) or target.get("st") in ["phase", "kneel", "exec", "execDown", "yield", "dying", "depart", "burst", "roused"]:
		return false
	id = ultimate if ultimate != &"" else DEFAULTS.get(hero, &"")
	if id == &"trio":
		if hero not in roster.team_ids() or not target.get("team_ready", false):
			return false
	elif id != DEFAULTS.get(hero) and not (hero == &"mikhail" and id == &"wakazeG"):
		return false
	var scene_id := &"wakaze" if id == &"wakazeG" else id
	_scene = roster.SCENES.get(scene_id, {})
	if _scene.is_empty():
		return false
	_pre = 0.62 if scene_id == &"wakaze" else 0.95
	time = -_pre
	_hits = _damage_timeline(scene_id)
	_index = 0
	_hit_index = 0
	_sealed = false
	_cue = false
	_bonus = 1.0
	active = true
	darkened = true
	event.emit(&"ultimate_started", {"id": id, "cost": rules.cost, "dark": true, "invulnerable": true})
	return true


func step(dt: float, presses: Array = []) -> void:
	if not active:
		return
	time += dt
	if time < 0.0:
		if time > 0.25 - _pre and (&"light" in presses or &"heavy" in presses or &"dodge" in presses):
			time = -0.001
			event.emit(&"ultimate_skip_close", {"id": id})
		return
	_seal(presses)
	var events: Array = _scene.ev
	while _index < events.size() and time >= float(events[_index][0]):
		event.emit(&"ultimate_effect", {"id": id, "index": _index, "at": events[_index][0]})
		_index += 1
	while _hit_index < _hits.size() and time >= float(_hits[_hit_index][0]):
		var hit: Array = _hits[_hit_index]
		var final := _hit_index == _hits.size() - 1
		_hit_index += 1
		if final:
			darkened = false
		event.emit(&"ultimate_hit", {"id": id, "at": hit[0], "dmg": roster.RULES.ult.dmg * hit[1] * (_bonus if final else 1.0),
			"hitstop": hit[2], "final": final, "chill": 12.0 if final and id == &"wakazeG" else 0.0})
	if time >= _scene.dur:
		finish()


func finish() -> void:
	if not active:
		return
	active = false
	darkened = false
	event.emit(&"ultimate_ended", {"id": id, "dark": false, "safe": 0.4})


func _seal(presses: Array) -> void:
	var tap: Array = _scene.get("tap", [])
	if _sealed or tap.is_empty() or time < float(tap[0]) - 0.5:
		return
	var hit := &"light" in presses or &"heavy" in presses or &"ult" in presses
	if time < tap[0]:
		_sealed = hit
		return
	if not _cue:
		_cue = true
		event.emit(&"ultimate_seal_window", {"id": id})
	if time > tap[1]:
		_sealed = true
	elif hit:
		_sealed = true
		_bonus = roster.RULES.ult.seal
		event.emit(&"ultimate_sealed", {"id": id})


func _rows(count: int, first: float, gap: float, share: float) -> Array:
	var result := []
	for i in range(count):
		result.append([first + i * gap, share, 0.03])
	return result


func _damage_timeline(scene_id: StringName) -> Array:
	match scene_id:
		&"solcruz":
			return [[2.68, 0.14, 0.1], [3.32, 0.14, 0.12], [4.55, 0.72, 0.2]]
		&"thousand":
			return [[1.94, 0.05, 0.1]] + _rows(14, 2.34, 0.105, 0.022) + [[7.12, 0.64, 0.2]]
		&"doentio":
			return [[3.30, 0.03, 0.08], [3.68, 0.03, 0.1], [4.28, 0.03, 0.1], [5.46, 0.11, 0.18]] + _rows(7, 5.95, 0.13, 0.204 / 7.0) + [[7.26, 0.544, 0.2]]
		&"wakaze":
			return [[0.07, 0.06, 0.1]] + _rows(13, 0.34, 0.17, 0.018) + [[3.30, 0.1, 0.1], [4.36, 0.5 if id == &"wakazeG" else 0.606, 0.2]]
		&"trio":
			return _rows(3, 2.15, 0.42, 0.06) + [[3.7, 0.02, 0.03], [4.4, 0.02, 0.03], [4.7, 0.02, 0.03]] + _rows(9, 5.3, 0.11, 0.32 / 9.0) + [[7.24, 0.44, 0.2]]
	return []
