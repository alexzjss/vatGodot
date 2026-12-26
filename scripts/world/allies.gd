extends RefCounted

const Save = preload("res://scripts/world/save.gd")

var members := {}


func _init() -> void:
	for id in Save.TEAM:
		members[id] = {"hp": 1.0, "at": Vector3.ZERO}


func can_switch(id: String) -> bool:
	return members.has(id) and members[id].hp > 0.0


func revive(id: String, battle: bool) -> bool:
	if battle or not members.has(id) or members[id].hp > 0.0:
		return false
	members[id].hp = 0.4
	return true


func rest() -> void:
	for ally: Dictionary in members.values():
		ally.hp = 1.0


func step(dt: float, hero: String, at: Vector3, yaw: float) -> void:
	var index := 0
	for id: String in members:
		if id == hero:
			members[id].at = at
		elif members[id].hp > 0:
			var p: Vector3 = members[id].at
			var offset := Vector3(1.6 if index == 0 else -1.6, 0, -3.3).rotated(Vector3.UP, yaw)
			var target := at + offset
			members[id].at = target if p.distance_to(target) > 16 else p.move_toward(target, 5.5 * dt)
			index += 1
