extends RefCounted

const Data = preload("res://scripts/world/data.gd")


static func level(state: Dictionary, hero: String) -> int:
	var result := 1
	for amount in state.at.get(hero, {}).values():
		result += int(amount)
	return result


static func cost(state: Dictionary, hero: String) -> int:
	return roundi(60 * pow(1.17, level(state, hero) - 1) / 5) * 5


static func raise_attribute(state: Dictionary, hero: String, key: String) -> bool:
	var price := cost(state, hero)
	if not state.at.has(hero) or not Data.ATTR.has(key) or state.souls < price:
		return false
	state.souls -= price
	state.at[hero][key] += 1
	return true


static func learn(state: Dictionary, hero: String, key: String) -> bool:
	var item: Dictionary = Data.TREE.get(key, {})
	if item.is_empty() or not state.skills.has(hero) or item.get("who", hero) != hero:
		return false
	var known: Array = state.skills[hero]
	if known.has(key) or state.pts < item.cost or not item.get("need", []).all(known.has):
		return false
	state.pts -= item.cost
	known.append(key)
	return true


static func afford(state: Dictionary, price: Dictionary) -> bool:
	for key in price:
		var have: int = state.souls if key == "souls" else state.mats.get(key, 0)
		if have < price[key]:
			return false
	return true


static func pay(state: Dictionary, price: Dictionary) -> bool:
	if not afford(state, price):
		return false
	for key in price:
		if key == "souls":
			state.souls -= price[key]
		else:
			state.mats[key] -= price[key]
	return true


static func temper(state: Dictionary, key: String) -> bool:
	var rank: int = state.plus.get(key, 0)
	if rank >= Data.STEPS.size() or not pay(state, Data.STEPS[rank]):
		return false
	state.plus[key] = rank + 1
	return true


static func make(state: Dictionary, key: String) -> bool:
	if not Data.MAKE.has(key) or state.items.has(key) or not pay(state, Data.MAKE[key]):
		return false
	state.items.append(key)
	return true


static func give(state: Dictionary, reward: Dictionary) -> void:
	for key in ["souls", "pts"]:
		state[key] += reward.get(key, 0)
	for key in reward.get("mats", {}):
		state.mats[key] = state.mats.get(key, 0) + reward.mats[key]
	for pair in [["note", "notes"], ["item", "items"], ["relic", "relics"], ["recipe", "recipes"]]:
		if reward.has(pair[0]) and not state[pair[1]].has(reward[pair[0]]):
			state[pair[1]].append(reward[pair[0]])
	if reward.get("bornal", false):
		state.bornal = 1
	var flags: Dictionary = state.flags
	if reward.has("tool"):
		flags["x_" + reward.tool] = 1
	var pieces: int = flags.get("x_pieces", 0)
	var total: int = pieces + reward.get("piece", 0)
	if total != pieces:
		flags.x_pieces = total
	var seeds: int = reward.get("seed", 0) + floori(total / 4.0) - floori(pieces / 4.0)
	state.flasks += seeds
	state.flask += seeds
