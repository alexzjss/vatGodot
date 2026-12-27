class_name WildSave
extends RefCounted

const Store := preload("res://scripts/progress/save_service.gd")
const KEY := "vat_wild"
const TEAM := ["shinkai", "thomas", "mikhail"]
const RENAMED := {
	"Snape wedding ring": "Aliança dos Snape",
	"Brass eyelid": "Pálpebra de latão",
	"Frozen lark": "Cotovia congelada",
	"Cracked halo": "Auréola rachada",
	"Golden splinter": "Farpa dourada",
	"Tooth of the first Snape": "Dente do primeiro Snape",
	"Violet ember": "Brasa violeta",
	"Coin from the still pool": "Moeda do lago parado",
	"Peg of the lord's lute": "Cravelha do alaúde do senhor",
	"String of the endless castle": "Corda do castelo infinito",
	"Knight's last breath": "Último suspiro do cavaleiro",
	"Velvet of the Antlered One": "Veludo do Galhado",
	"Salazar's spare key": "Chave reserva de Salazar",
	"Water that never froze": "Água que nunca congelou",
	"Ring of the one who watched": "Anel daquele que observava",
	"Sorcerer's ward": "Amuleto do feiticeiro",
	"Charm of the hunt": "Talismã da caça",
}

static var _state: Dictionary
static var _loaded_dir := ""


static func blank() -> Dictionary:
	var attributes := {}
	var skills := {}
	for id in TEAM:
		attributes[id] = {"power": 0, "vigor": 0, "agility": 0, "spirit": 0}
		skills[id] = []
	return {
		"v": 1, "begun": 0, "lead": "", "camp": "start", "camps": ["start"],
		"time": 0.40, "played": 0.0, "souls": 0, "drop": null, "pts": 2,
		"flask": 1, "flasks": 1, "flaskBase": 1, "at": attributes, "skills": skills,
		"gear": {}, "mats": {"steel": 2, "bone": 0, "frost": 0, "horn": 0, "amber": 0},
		"items": [], "recipes": [], "use": {}, "bornal": 0, "plus": {}, "relics": [],
		"notes": [], "taken": [], "flags": {}, "seen": {}, "kills": 0,
	}


static func load_save() -> Dictionary:
	if _loaded_dir == Store.base_dir and not _state.is_empty():
		return _state
	_loaded_dir = Store.base_dir
	_state = blank()
	var saved: Dictionary = Store.read_json(KEY, {})
	if saved.get("v") != 1:
		return _state
	var merged := _state.duplicate()
	merged.merge(saved, true)
	for field in ["at", "skills", "mats"]:
		var value: Variant = saved.get(field)
		if value is Dictionary:
			_state[field].merge(value, true)
		merged[field] = _state[field]
	if merged.relics is Array:
		for i in range(merged.relics.size()):
			var relic: Variant = merged.relics[i]
			merged.relics[i] = RENAMED.get(relic, relic)
	else:
		merged.relics = _state.relics
	if merged.camps is Array:
		var camps := []
		for camp in merged.camps:
			var id: Variant = "V-N06" if camp == "V-N05" else camp
			if not camps.has(id):
				camps.append(id)
		merged.camps = camps
	else:
		merged.camps = _state.camps
	if merged.camp == "V-N05":
		merged.camp = "V-N06"
	if not saved.get("flaskBase"):
		merged.flasks = maxi(1, int(merged.flasks) - 3)
		merged.flask = mini(int(merged.flask), merged.flasks)
		merged.flaskBase = _state.flaskBase
	_state = merged
	return _state


static func save() -> void:
	Store.write_json(KEY, load_save())


static func wipe() -> Dictionary:
	_loaded_dir = Store.base_dir
	_state = blank()
	save()
	return _state
