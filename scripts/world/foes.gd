extends RefCounted

const Data = preload("res://scripts/world/data.gd")
const Dungeons = preload("res://scripts/world/dungeons.gd")
const Finds = preload("res://scripts/world/finds.gd")
const KINDS = Data.ENEMIES


static func groups(zone: String, p: Vector3) -> Array:
	if Dungeons.DUNGEONS.has(zone):
		var result := []
		for line: Array in Dungeons.DUNGEONS[zone].foes:
			result.append({"id": zone + "_" + str(result.size()), "zone": zone,
				"at": Vector3(line[0], 0, line[1]), "kinds": line[2]})
		return result
	var all := Data.GROUPS.filter(func(group: Dictionary) -> bool: return group.zone == zone)
	if zone == "land":
		var cell := Vector2i(floori(p.x / Finds.LAIR), floori(p.z / Finds.LAIR))
		for x in range(-1, 2):
			for z in range(-1, 2):
				var group := Finds.lair(cell.x + x, cell.y + z)
				if not group.is_empty():
					all.append(group)
	return all


static func eligible(group: Dictionary, flags: Dictionary, night: bool) -> bool:
	if group.get("night", false) and not night:
		return false
	if group.get("once", false) and flags.get(group.id, false):
		return false
	return not group.has("when") or flags.get(group.when, false)
