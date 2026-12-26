extends RefCounted

const Structures = preload("res://scripts/world/structures.gd")
const Globe = preload("res://scripts/world/globe.gd")
const Regions = preload("res://scripts/world/regions.gd")
const Data = preload("res://scripts/world/data.gd")


static func camp(id: String) -> Dictionary:
	return Regions.SPOTS.camps.get(id, {})


static func rest(state: Dictionary, id: String) -> bool:
	if camp(id).is_empty():
		return false
	if id not in state.camps:
		state.camps.append(id)
		state.souls += 40
	state.camp = id
	state.rests += 1
	state.flask = state.flasks
	return true


static func sign_text(sign: Dictionary) -> String:
	var labels := PackedStringArray()
	for arm in sign.arms:
		if arm is Dictionary:
			labels.append(str(arm.get("name", arm.get("id", arm.get("to", "")))))
		else:
			labels.append(str(arm))
	return ". ".join(labels) + "."


static func nearby(at: Vector3) -> Array:
	var choices := []
	for id: String in Regions.SPOTS.camps:
		var site := camp(id)
		var p := Data.point(site.at)
		if Vector2(at.x - p.x, at.z - p.z).length() < 3.2:
			choices.append({"text": "Descansar", "key": "camp", "id": id, "at": p})
	for sign: Dictionary in Structures.SIGNS:
		var p := Data.point(sign)
		if Vector2(at.x - p.x, at.z - p.z).length() < 2:
			choices.append({"text": "Ler a placa", "key": "sign", "at": p, "line": sign_text(sign)})
	return choices
