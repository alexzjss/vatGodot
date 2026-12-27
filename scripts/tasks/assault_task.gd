extends "squad_controller.gd"

const WAVES := [[&"akademia", &"akademia", &"akademia"], [&"lancer", &"akademia", &"lancer", &"akademia"],
	[&"cultist", &"lancer", &"cultist", &"akademia", &"cultist"]]
const CARDS := [["O sino parou", "Os Alunos"], ["O arsenal está aberto", "Lanças"],
	["As serpentes de pedra despertam", "Os Encapuzados"]]
const LINE := [Vector3(0, 0, -5.5), Vector3(-3.6, 0, -4.4), Vector3(3.6, 0, -4.4)]
const DOORS := [Vector3(0, 0, -17), Vector3(0, 0, 16.5)]
const STATUES := [Vector3(9, 0, 9), Vector3(-9, 0, -9), Vector3(9, 0, -9), Vector3(-9, 0, 9)]
const HP := {&"akademia": 320, &"lancer": 290, &"cultist": 400}
const MOVES := {
	&"akademia": [[&"reap", 3.0, 3], [&"twice", 3.0, 2], [&"harvest", 2.6, 1], [&"ram", 6.0, 1]],
	&"lancer": [[&"thrust", 4.0, 3], [&"triple", 3.6, 2], [&"fan", 3.0, 1], [&"ram", 7.0, 2]],
	&"cultist": [[&"strings", 2.8, 3], [&"lunge", 6.0, 2], [&"fang", 2.6, 1]],
}

var _queue: Array = []
var _removed := 0
var _gap := 0.0
var _clear_time := 0.0
var next_leg := {}


func setup(data: Dictionary = {}) -> void:
	var spec := data.duplicate(true)
	var attack_table: Array = []
	for kind in MOVES:
		for row: Array in MOVES[kind]:
			attack_table.append({"who": kind, "id": row[0], "from": row[1], "w": row[2]})
	spec.merge({"pool": 8, "waves": [], "moves": attack_table}, true)
	super.setup(spec)
	wave = clampi(int(data.get("wave", 0)), 0, WAVES.size() - 1)
	_queue = WAVES[wave].duplicate()
	_removed = 0
	_gap = 1.2 if data.has("wave") else 0.8
	_clear_time = 0.0
	next_leg = {}
	for i in wave:
		_removed += WAVES[i].size()
	if data.has("wave"):
		_announce()
	else:
		for point: Vector3 in LINE:
			spawn(_member(_queue.pop_front(), point, point))
	_objective()


func _on_step(dt: float) -> void:
	super._on_step(dt)
	if suspended:
		return
	if not _queue.is_empty() and live_count() < 3:
		_gap -= dt
		if _gap < 0.0 and _reinforce(_queue[0]):
			_queue.pop_front()
			_gap = 1.5
	if _queue.is_empty() and live_count() == 0 and not members.any(func(m: Dictionary) -> bool: return m.state == &"blown"):
		_clear_time += dt
		if wave < WAVES.size() - 1 and _clear_time > 1.8:
			wave += 1
			_queue = WAVES[wave].duplicate()
			_clear_time = 0.0
			_gap = 1.6
			if wave == 2:
				on_phase(1)
			_announce()
		elif wave == WAVES.size() - 1 and _clear_time > 0.6:
			next_leg = {"boss": &"headmaster", "arena": &"study", "retry": "Tentar de novo a partir da sala do diretor"}
			emit_feedback(&"shift", next_leg)
			finish(&"exit")
	_objective()


func on_kill(target: StringName, details := {}) -> void:
	super.on_kill(target, details)
	_removed += 1
	_gap = maxf(_gap, 0.9)


func _reinforce(kind: StringName) -> bool:
	var player_position: Vector3 = player.get("position", Vector3.ZERO)
	if kind == &"cultist":
		var statues := STATUES.filter(func(p: Vector3) -> bool: return p.distance_to(player_position) > 5.0)
		if statues.is_empty():
			statues = STATUES
		var p: Vector3 = statues[rng.randi_range(0, statues.size() - 1)]
		return spawn(_member(kind, p * 0.9, p * 0.66)) >= 0
	var near: Vector3 = DOORS[0]
	var far: Vector3 = DOORS[1]
	if near.distance_to(player_position) > far.distance_to(player_position):
		near = DOORS[1]
		far = DOORS[0]
	var point := far if rng.randf() < 0.7 else near
	point.x += rng.randf_range(-1.5, 1.5)
	return spawn(_member(kind, point, Vector3(point.x * 2.0, 0.0, signf(point.z) * 10.5))) >= 0


func _member(kind: StringName, from: Vector3, to: Vector3) -> Dictionary:
	return {"id": kind, "hp": HP[kind], "from": from, "to": to,
		"tune": {"block": 0.12, "beside": 0.7, "gap": [[0.25, 0.6]]}}


func _announce() -> void:
	emit_feedback(&"wave", {"index": wave, "card": CARDS[wave], "mark": {
		"boss": &"akademia", "arena": &"akademia", "task": &"Assault", "wave": wave}})


func _objective() -> void:
	set_objective(&"waves", {"label": "Inimigos", "remaining": 12 - _removed, "progress": (12.0 - _removed) / 12.0,
		"wave": wave, "total": WAVES.size(), "alive": live_count(), "pending": _queue.size()})
