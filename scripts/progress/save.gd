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
	return {"xp": 0, "souls": 0, "pts": 1, "wins": {}, "heroes": heroes}

# what the file holds goes over the defaults; anything of the wrong kind is left out
static func _merge(into: Dictionary, from: Dictionary) -> void:
	for k in from:
		if not into.has(k):
			if k is String and into.is_empty():
				into[k] = from[k]
		elif into[k] is Dictionary and from[k] is Dictionary:
			if k == "wins":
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
	var after := level()
	var pts := (after - before) + (1 if first else 0)
	D.pts = int(D.pts) + pts
	var news: Array = []
	for table: Dictionary in [Catalog.SKILLS, Catalog.ULTS, Catalog.WEAPONS, Catalog.ACCS]:
		for k: String in table:
			var lv := int(table[k].lv)
			if lv > before and lv <= after:
				news.append(table[k].name)
	save()
	return {"xp": xp, "souls": souls, "pts": pts, "level": after, "up": after > before, "new": news, "first": first, "combo": best_combo, "won": won}
