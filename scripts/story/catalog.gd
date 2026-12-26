extends RefCounted

const HEROES := [&"shinkai", &"thomas", &"mikhail"]
const RANKS := [["C", "Sobrevivente"], ["B", "Duelista"], ["A", "Mestre"], ["S", "Atemporal"]]

var acts: Array
var chapters: Array
var scenes: Dictionary
var index: Dictionary
var meta: Dictionary


func _init(chapter_data: Dictionary, scene_data: Dictionary, stage_data: Dictionary) -> void:
	acts = chapter_data.get("acts", [])
	chapters = chapter_data.get("chapters", [])
	scenes = scene_data
	meta = stage_data
	for c: Dictionary in chapters:
		index[StringName(c.id)] = c


func chapter(id: StringName) -> Dictionary:
	return index.get(id, {})


func playable(c: Dictionary) -> bool:
	return c.has("foe") or c.has("abre")


func on_foot(c: Dictionary, won: Array) -> bool:
	return c.has("foe") and not c.has("tutorial") and not won.has(StringName(c.id))


func rival(c: Dictionary) -> StringName:
	return StringName(meta.get("rivals", {}).get(c.get("id", ""), c.get("foe", "")))


func actor(id: StringName) -> Dictionary:
	return meta.get("actors", {}).get(id, {})


func arena_of(c: Dictionary) -> StringName:
	return &"wild" if c.has("abre") else StringName(actor(rival(c)).get("arena", "courtyard"))


func art(c: Dictionary) -> String:
	return c.get("art", actor(rival(c)).get("art", ""))


func icon(c: Dictionary) -> String:
	return "campaign/icons/%s.webp" % c.id if playable(c) else ""


func raw(c: Dictionary, when: StringName) -> Array:
	return scenes.get(c.get("id", ""), {}).get(when, [])


func directed(c: Dictionary, when: StringName) -> Array[Dictionary]:
	var output: Array[Dictionary] = []
	var left: Array = c.get("heroes", HEROES)
	var right: Array = []
	var where := arena_of(c)
	for source: Dictionary in raw(c, when):
		if source.has("com"):
			var sides: PackedStringArray = String(source.com).split("|", true, 1)
			left = Array(sides[0].split(" ", false))
			right = Array(sides[1].split(" ", false)) if sides.size() > 1 else []
		if source.has("onde"):
			where = StringName(source.onde)
		var l := left.duplicate()
		var r := right.duplicate()
		var who := StringName(source.get("quem", ""))
		var figure := actor(who)
		if figure.has("body") and not l.has(who) and not r.has(who):
			if figure.hero:
				l.append(who)
			else:
				r.push_front(who)
		var line := source.duplicate()
		line.merge({"left": l, "right": r, "where": where})
		output.append(line)
	return output


func pieces(c: Dictionary, won: Array) -> Array[Dictionary]:
	if not playable(c):
		return [{"kind": &"soon", "chapter": c}]
	var out: Array[Dictionary] = []
	if not raw(c, &"antes").is_empty():
		out.append({"kind": &"scene", "when": &"antes", "chapter": c})
	out.append({"kind": &"wild" if c.has("abre") else &"fight", "chapter": c})
	if not raw(c, &"depois").is_empty():
		out.append({"kind": &"scene", "when": &"depois", "chapter": c, "locked": not won.has(StringName(c.id))})
	return out


func next_playable(id: StringName) -> Dictionary:
	var after := id == &""
	for c: Dictionary in chapters:
		if after and playable(c):
			return c
		if StringName(c.id) == id:
			after = true
	return {}


func next_pending(won: Array, include_tutorial := false) -> Dictionary:
	for c: Dictionary in chapters:
		if c.has("foe") and (include_tutorial or not c.has("tutorial")) and not won.has(StringName(c.id)):
			return c
	return {}


func encounter(c: Dictionary, party: Array) -> Dictionary:
	var boss := StringName(c.foe)
	var arena := arena_of(c)
	var start: Dictionary = c.get("from", {})
	var hunt := StringName(start.get("hunt", ""))
	if hunt != &"":
		var route: Dictionary = meta.get("routes", {}).get(hunt, {})
		boss = StringName(route.get("boss", boss))
		arena = StringName(route.get("arena", arena))
	else:
		boss = StringName(start.get("boss", boss))
		arena = StringName(start.get("arena", arena))
	return {
		"mode": &"campaign", "chapter": StringName(c.id),
		"party": party, "boss": boss, "arena": arena, "chapter_boss": StringName(c.foe),
		"from": start.duplicate(true), "tutorial": c.has("tutorial"),
	}


func destination(c: Dictionary) -> Dictionary:
	var local: Variant = c.get("local", [])
	var places: Array = local if local is Array else [local]
	return {"chapter": StringName(c.get("id", "")),
		"places": places.map(func(place: Variant) -> StringName: return StringName(place))}
