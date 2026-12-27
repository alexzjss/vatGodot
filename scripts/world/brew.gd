extends RefCounted

const Data = preload("res://scripts/world/data.gd")
const Progress = preload("res://scripts/world/progress.gd")


static func closed(state: Dictionary, id: String) -> String:
	if not Data.BREW.has(id) or not state.recipes.has(id):
		return "Falta a receita"
	if state.use.get(id, 0) >= (4 if state.bornal else 2):
		return "Não cabe mais"
	return "" if Progress.afford(state, Data.BREW[id].cost) else "Faltam materiais"


static func brew(state: Dictionary, id: String) -> bool:
	if not closed(state, id).is_empty():
		return false
	Progress.pay(state, Data.BREW[id].cost)
	state.use[id] = state.use.get(id, 0) + 1
	return true


static func consume(state: Dictionary, id: String) -> bool:
	if state.use.get(id, 0) <= 0:
		return false
	state.use[id] -= 1
	return true
