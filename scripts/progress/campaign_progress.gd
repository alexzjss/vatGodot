class_name CampaignProgress
extends RefCounted

const Store := preload("res://scripts/progress/save_service.gd")
const KEY := "vat_campaign"
const RANK_KEY := "vat_ranks"
const TRICKSTER_KEY := "vat_trickster"
const HUNTS := ["hudson", "mine", "swamp", "piasa", "snow", "storm"]
const RANKS := [["C", "Sobrevivente"], ["B", "Duelista"], ["A", "Mestre"], ["S", "Atemporal"]]


static func cleared() -> Array:
	var data: Dictionary = Store.read_json(KEY, {})
	var won: Variant = data.get("cleared", [])
	if not won is Array:
		return []
	if won.has("hunts"):
		var expanded := []
		for id in won + HUNTS:
			if not expanded.has(id):
				expanded.append(id)
		return expanded
	return won


static func clear(id: String) -> void:
	var won := cleared()
	if not won.has(id):
		won.append(id)
	Store.write_json(KEY, {"cleared": won})


static func ranks() -> Dictionary:
	return Store.read_json(RANK_KEY, {})


static func rate(id: String, r: int) -> void:
	var all := ranks()
	if not all.has(id) or r > all[id]:
		all[id] = r
		Store.write_json(RANK_KEY, all)


static func beaten(chapters: Array = []) -> bool:
	var won := cleared()
	if won.has("shadow"):
		return true
	for chapter in chapters:
		if chapter.get("foe") and not chapter.get("tutorial") and not won.has(chapter.get("id")):
			return false
	return true


static func trickster_seen() -> bool:
	var data: Dictionary = Store.read_json(TRICKSTER_KEY, {})
	return bool(data.get("seen", false))


static func mark_trickster_seen() -> void:
	Store.write_json(TRICKSTER_KEY, {"seen": true})
