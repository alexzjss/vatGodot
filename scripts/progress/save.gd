class_name Progress
extends Object
# O que a equipe ganhou, guardado em user://. Nível (experiência), almas (atributos), pontos (árvore)
# e o que cada herói equipa. Os testes trocam `path` para não mexer no progresso de verdade.

static var path := "user://progresso.json"
static var _data := {}

static func data() -> Dictionary:
	if _data.is_empty():
		_data = _fresh()
		if FileAccess.file_exists(path):
			var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if read is Dictionary:
				_merge(_data, read)
	return _data

## forgets what is in memory, so the next call reads the file again
static func forget() -> void:
	_data = {}

static func _fresh() -> Dictionary:
	var heroes := {}
	for id: String in Catalog.HEROES:
		var L: Dictionary = Catalog.START[id].duplicate(true)
		L["tree"] = []
		L["attr"] = {"power": 0, "vigor": 0, "agility": 0, "spirit": 0}
		heroes[id] = L
	return {"xp": 0, "souls": 0, "pts": 1, "wins": {}, "heroes": heroes,
		"mats": {"aco": 0, "osso": 0, "gelo": 0, "chifre": 0, "ambar": 0}, "plus": {}, "made": [], "relics": []}

# what the file holds goes over the defaults; anything of the wrong kind is left out
static func _merge(into: Dictionary, from: Dictionary) -> void:
	for k in from:
		if not into.has(k):
			if k is String and into.is_empty():
				into[k] = from[k]
		elif into[k] is Dictionary and from[k] is Dictionary:
			if k in ["wins", "plus"]:
				into[k] = from[k]
			else:
				_merge(into[k], from[k])
		elif typeof(into[k]) == typeof(from[k]):
			into[k] = from[k]
		elif into[k] is int and from[k] is float:
			into[k] = int(from[k])

static func save() -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data(), "\t"))

static func hero(id: String) -> Dictionary:
	return data().heroes[id]

# ---- nível ----
static func need(level_: int) -> int:
	return 220 + 90 * (level_ - 1)

## [level, xp inside it, xp the next one asks]
static func standing() -> Array:
	var xp := int(data().xp)
	var l := 1
	while xp >= need(l):
		xp -= need(l)
		l += 1
	return [l, xp, need(l)]

static func level() -> int:
	return standing()[0]

static func unlocked(k: String) -> bool:
	# as de forja só existem depois de feitas
	if Catalog.item(k).has("forge"):
		return k in data().made
	return level() >= int(Catalog.item(k).get("lv", 1))

# ---- equipamento ----
static func equipped(id: String, kind: String, i := 0) -> String:
	var v: Variant = hero(id)[kind]
	var k := str(v[i]) if v is Array else str(v)
	if k != "" and (k not in Catalog.choices(id, kind) or not unlocked(k)):
		k = "" if v is Array else str(Catalog.START[id][kind])
	return k

## an item already sitting in another slot of the row trades places; returns false when it cannot be taken
static func equip(id: String, kind: String, i: int, k: String) -> bool:
	if k != "" and (k not in Catalog.choices(id, kind) or not unlocked(k)):
		return false
	var H := hero(id)
	if H[kind] is Array:
		var row: Array = H[kind]
		var from := row.find(k) if k != "" else -1
		if from >= 0:
			row[from] = row[i]
		row[i] = k
	elif k != "":
		H[kind] = k
	save()
	return true

static func slots(id: String) -> int:
	return 3 if knows(id, "art3") else 2

# ---- árvore ----
static func knows(id: String, node: String) -> bool:
	return node in hero(id).tree

## "" when it can be learned, or why not
static func closed(id: String, node: String) -> String:
	var N: Dictionary = Catalog.TREE[node]
	if knows(id, node):
		return "Aprendido"
	if node not in Catalog.nodes(id):
		return "Não é deste herói"
	for q: String in N.get("need", []):
		if not knows(id, q):
			return "Depois de %s" % Catalog.TREE[q].name
	if int(data().pts) < int(N.cost):
		return "Faltam pontos"
	return ""

static func learn(id: String, node: String) -> bool:
	if closed(id, node) != "":
		return false
	data().pts = int(data().pts) - int(Catalog.TREE[node].cost)
	hero(id).tree.append(node)
	save()
	return true

# ---- atributos ----
static func attr(id: String, k: String) -> int:
	return int(hero(id).attr[k])

static func price(id: String) -> int:
	var n := 0
	for k: String in Catalog.ATTR:
		n += attr(id, k)
	return int(round(60.0 * pow(1.17, n) / 5.0)) * 5

static func raise(id: String, k: String) -> bool:
	var c := price(id)
	if int(data().souls) < c:
		return false
	data().souls = int(data().souls) - c
	hero(id).attr[k] = attr(id, k) + 1
	save()
	return true

# ---- recompensa ----
## what a fight pays; part: how much of the foe's health was taken, for a lost one
static func reward(foe: String, foe_hp: float, won: bool, best_combo: int, part := 1.0) -> Dictionary:
	var D := data()
	var before := level()
	var first: bool = won and not D.wins.has(foe)
	var bonus := mini(best_combo, 60)
	var xp := int(150 + foe_hp / 60.0 + bonus * 2) if won else int(80 * clampf(part, 0.0, 1.0))
	var souls := int(90 + foe_hp / 60.0 + bonus) if won else int(50 * clampf(part, 0.0, 1.0))
	D.xp = int(D.xp) + xp
	D.souls = int(D.souls) + souls
	if won:
		D.wins[foe] = int(D.wins.get(foe, 0)) + 1
	var loot := _loot(foe_hp, won, first)
	var after := level()
	var pts := (after - before) + (1 if first else 0)
	D.pts = int(D.pts) + pts
	var news: Array = []
	for table: Dictionary in [Catalog.SKILLS, Catalog.ULTS, Catalog.WEAPONS, Catalog.ACCS]:
		for k: String in table:
			var lv := int(table[k].lv)
			if lv > before and lv <= after and not table[k].has("forge") and not table[k].has("form"):
				news.append(table[k].name)
	save()
	return {"xp": xp, "souls": souls, "pts": pts, "level": after, "up": after > before, "new": news, "first": first, "combo": best_combo, "won": won, "loot": loot}

# ---- forja e relíquias ----
## the open world may call these two as well
static func add_mats(found: Dictionary) -> void:
	for k: String in found:
		data().mats[k] = int(data().mats.get(k, 0)) + int(found[k])
	save()

static func add_relic(n: String) -> bool:
	if n in data().relics:
		return false
	data().relics.append(n)
	save()
	return true

## what a won fight leaves on the floor, as text for the reward screen
static func _loot(foe_hp: float, won: bool, first: bool) -> Array:
	if not won:
		return []
	var D := data()
	var total := 0
	for k: String in D.wins:
		total += int(D.wins[k])
	var found := {"aco": 2 + int(foe_hp / 4000.0)}
	found[["osso", "gelo", "chifre", "osso", "ambar"][total % 5]] = 1
	add_mats(found)
	var out: Array = found.keys().map(func(k): return "%d %s" % [found[k], Catalog.MATS[k]])
	# every third foe beaten for the first time leaves a relic
	if first and D.wins.size() % 3 == 0:
		for n: String in Catalog.RELICS:
			if add_relic(n):
				out.append(n)
				break
	return out

static func plus(k: String) -> int:
	return clampi(int(data().plus.get(k, 0)), 0, Catalog.TEMPER.size())

static func afford(c: Dictionary) -> bool:
	for k: String in c:
		if int(data().souls if k == "almas" else data().mats.get(k, 0)) < int(c[k]):
			return false
	return true

static func _pay(c: Dictionary) -> void:
	for k: String in c:
		if k == "almas":
			data().souls = int(data().souls) - int(c[k])
		else:
			data().mats[k] = int(data().mats[k]) - int(c[k])

static func temper(k: String) -> bool:
	var n := plus(k)
	if n >= Catalog.TEMPER.size() or not unlocked(k) or not afford(Catalog.TEMPER[n]):
		return false
	_pay(Catalog.TEMPER[n])
	data().plus[k] = n + 1
	save()
	return true

static func make(k: String) -> bool:
	var c: Dictionary = Catalog.WEAPONS[k].get("forge", {})
	if c.is_empty() or k in data().made or not afford(c):
		return false
	_pay(c)
	data().made.append(k)
	save()
	return true

static func buy_mat(k: String) -> bool:
	if not afford({"almas": Catalog.MAT_PRICE[k]}):
		return false
	_pay({"almas": Catalog.MAT_PRICE[k]})
	add_mats({k: 1})
	return true

static func buy_relic(n: String) -> bool:
	if n in data().relics or not afford({"almas": Catalog.WARES[n]}):
		return false
	_pay({"almas": Catalog.WARES[n]})
	return add_relic(n)
