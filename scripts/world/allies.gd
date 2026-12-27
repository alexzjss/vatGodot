extends RefCounted

const Save = preload("res://scripts/world/save.gd")

var members := {}


func _init() -> void:
	for id in Save.TEAM:
		members[id] = {"hp": 1.0, "at": Vector3.ZERO, "yaw": 0.0, "velocity": Vector3.ZERO}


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


func step(dt: float, hero: String, at: Vector3, yaw: float, speed: float = 0.0) -> void:
	var index := 0
	for id: String in members:
		var ally: Dictionary = members[id]
		if id == hero:
			ally.at = at
			ally.yaw = yaw
		elif ally.hp > 0:
			var p: Vector3 = ally.at
			p.y = at.y
			var offset := Vector3(3.2 if index == 0 else -3.2, 0, -1.4).rotated(Vector3.UP, yaw)
			var target := at + offset
			var distance := p.distance_to(at)
			var delta := target - p
			if distance > 30.0:
				ally.at = target
				ally.velocity = Vector3.ZERO
				ally.yaw = yaw
			elif speed < 1.0 and delta.length() < 3.4 and distance > 2.0:
				ally.velocity *= exp(-9.0 * dt)
				ally.at = p + ally.velocity * dt
				ally.yaw = rotate_toward(ally.yaw, yaw, 2.0 * dt)
			else:
				var pace := maxf(5.5, speed) * (1.5 if distance > 9.0 else 1.12)
				var movement := delta.limit_length(minf(pace * dt, maxf(0.0, delta.length() - 0.3)))
				ally.at = p + movement
				ally.velocity = movement / maxf(dt, 0.001)
				if movement.length_squared() > 0.000001:
					ally.yaw = rotate_toward(ally.yaw, atan2(movement.x, movement.z), 11.0 * dt)
			index += 1
