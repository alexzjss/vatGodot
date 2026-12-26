extends RefCounted

signal encounter_requested(descriptor: Dictionary)

const Foes = preload("res://scripts/world/foes.gd")
const Bosses = preload("res://scripts/world/bosses.gd")
const Progress = preload("res://scripts/world/progress.gd")

var battle := false
var pending := {}
var defeated := {}
var session: Node


func _init(bridge: Node = null) -> void:
	session = bridge


func begin(group: Dictionary, party: Array) -> bool:
	if battle or group.is_empty() or party.is_empty() or group.get("kinds", []).is_empty() or defeated.has(group.id):
		return false
	var descriptor := {"mode": &"wild", "party": party.duplicate(), "boss": StringName(group.kinds[0]),
		"arena": StringName(group.zone), "encounter_id": StringName(group.id),
		"enemies": group.kinds.duplicate(), "multiplier": group.get("mul", 1.0)}
	return _request(descriptor, group)


func boss(id: String, party: Array) -> bool:
	var descriptor := Bosses.encounter(id, party)
	return not descriptor.is_empty() and _request(descriptor, {"id": id, "once": true})


func _request(descriptor: Dictionary, group: Dictionary) -> bool:
	if battle:
		return false
	if session == null or session.route != &"world":
		encounter_requested.emit(descriptor)
		return false
	battle = true
	pending = group
	encounter_requested.emit(descriptor)
	session.call_deferred("start_encounter", descriptor)
	return true


func finish(result: StringName, state: Dictionary) -> void:
	if not battle:
		return
	if result == &"victory":
		defeated[pending.id] = true
		if pending.get("once", false):
			state.flags[pending.id] = 1
		state.kills += pending.get("kinds", []).size()
		Progress.give(state, pending.get("give", {}))
	pending = {}
	battle = false
