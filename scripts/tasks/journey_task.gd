extends "task_base.gd"

const START := 56.0
const END := -48.0

var traveler := {}
var road := {}
var next_leg := {}
var _found := {}
var _open := -1
var _reading := 0.0
var _skip := 0.0
var _leaving := -1.0
var _fast := false
var _line := 0
var _bell := false


func setup(data: Dictionary = {}) -> void:
	super.setup(data)
	traveler = {}
	road = data.get("road", {}).duplicate(true)
	next_leg = {}
	_found.clear()
	for key in data.get("clues", []):
		_found[key] = true
	_open = -1
	_reading = 0.0
	_skip = 0.0
	_leaving = -1.0
	_fast = false
	_line = 0
	_bell = false
	hud.cinematic = true
	_update_objective(START, road.get("finds", []))


func _on_step(dt: float) -> void:
	var s: float = traveler.get("distance", START)
	var position: Vector3 = traveler.get("position", Vector3(0.0, 0.0, s))
	var finds: Array = road.get("finds", [])
	if _leaving >= 0.0:
		_leaving += dt
		if _leaving >= (0.75 if _fast else 1.5):
			next_leg = context.get("to", {}).duplicate(true)
			if not next_leg.is_empty():
				next_leg.walked = true
				emit_feedback(&"shift", next_leg)
			finish(&"exit")
		return
	hud.cinematic = elapsed < 3.4
	if _open >= 0:
		_reading -= dt
		if _reading < 0.0 or _near_distance(finds[_open].at, position) > 3.6:
			_close()
	_skip = _skip + dt if traveler.get("charge", false) else 0.0
	if _skip >= 0.9 or (not hud.cinematic and s < END + 0.6):
		_fast = s > END + 3.0
		hud.cinematic = true
		hud.prompt = &""
		_leaving = 0.0
		_close()
		return
	var index := _nearest(finds, position)
	hud.prompt = &""
	if not hud.cinematic:
		if _open >= 0:
			hud.prompt = &"close"
		elif index >= 0:
			hud.prompt = &"reread" if _found.has(finds[index].name) else &"examine"
		if traveler.get("examine", false):
			traveler.examine = false
			if _open >= 0:
				_close()
			elif index >= 0:
				var clue: Dictionary = finds[index]
				_open = index
				_reading = 14.0
				hud.clue = clue.duplicate(true)
				if not _found.has(clue.name):
					_found[clue.name] = true
					emit_feedback(&"clue", clue)
	if id == &"Walk":
		if not _bell and s < road.get("bell", -INF):
			_bell = true
			emit_feedback(&"bell")
		var lines: Array = road.get("lines", [])
		if not hud.cinematic and _line < lines.size() and s < lines[_line][0]:
			var line: Array = lines[_line]
			_line += 1
			emit_feedback(&"dialogue", {"speaker": StringName(line[1]), "line": line[2],
				"duration": line[3] if line.size() > 3 else 3.6})
	_update_objective(s, finds)


func _nearest(finds: Array, position: Vector3) -> int:
	var limit := 2.1
	var index := -1
	for i in finds.size():
		var point: Vector3 = finds[i].at
		if absf(point.y - position.y) > 3.0:
			continue
		var d := _near_distance(point, position)
		if d < limit:
			limit = d
			index = i
	return index


func _near_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _close() -> void:
	_open = -1
	hud.erase("clue")


func _update_objective(s: float, finds: Array) -> void:
	var count := 0
	for clue: Dictionary in finds:
		if _found.has(clue.name):
			count += 1
	set_objective(&"road", {"progress": clampf((START - s) / (START - END), 0.0, 1.0),
		"skip": clampf(_skip / 0.9, 0.0, 1.0), "clues": count, "total": finds.size()})
