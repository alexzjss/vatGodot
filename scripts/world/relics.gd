extends RefCounted

const Data = preload("res://scripts/world/data.gd")


static func carries(state: Dictionary, id: String) -> bool:
	return Data.RELICS.has(id) and state.relics.has(Data.RELICS[id][0])


static func effect_of(title: String) -> String:
	for relic: Array in Data.RELICS.values():
		if relic[0] == title:
			return relic[1]
	return ""
