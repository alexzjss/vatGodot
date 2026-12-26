extends RefCounted

signal solved(id: String, at: Vector3)
signal cue(id: String, values: Array)

const Sites = preload("res://scripts/world/sites.gd")
const Dungeons = preload("res://scripts/world/dungeons.gd")
const Data = preload("res://scripts/world/data.gd")
const Land = preload("res://scripts/world/land.gd")
const Progress = preload("res://scripts/world/progress.gd")
const Lamp = preload("res://scripts/world/lamp.gd")
const KINDS = {
	"mill": "Um moinho parado. As pás rangem, mas não saem do lugar.",
	"yard": "Muro alto e porta sem maçaneta. Lá dentro, um mastro com uma argola de ferro no topo.",
	"fires": "Um braseiro que não apaga. Os três em volta estão frios.",
	"stones": "Cinco pedras em volta de outra, no meio.",
	"rock": "Um monte de pedra rachada. Algo de ferro brilha no fundo.",
	"chain": "Um baú enrolado em corrente enferrujada. A ferrugem é funda.",
	"mast": "Um mastro com bobinas de cobre. Um cabo corre até um bloco de pedra. Está morto.",
	"eye": "Um olho de pedra, no alto, aberto. A gaiola embaixo não tem fechadura.",
	"salt": "Um círculo onde nada cresce. O ar aqui dentro é mais frio, como se alguém tivesse acabado de passar.",
	"levers": "Uma alavanca pintada. Não cede para qualquer mão.",
	"cache": "A terra aqui já foi revirada.",
	"statues": "As figuras olham em direções diferentes.",
	"vanes": "Um cata-vento emperrado. Há outros por perto.",
	"blocks": "Um bloco de pedra perto de uma placa encaixada no chão.",
	"tombs": "Cinco lápides de alturas diferentes.",
	"light": "Uma luz pálida paira acima da terra.",
	"bells": "Três sinos no alto, sem corda.",
	"conductor": "Uma bobina no meio de três hastes de cobre.",
	"hang": "Um baú pendurado, alto demais.",
	"night": "Um círculo de pedras claras.",
	"rain": "Uma cisterna seca. No fundo, marcas de ferro.",
	"dial": "Um relógio de sol. Gravado na borda, um sol baixo e laranja.",
	"race": "Uma alavanca diante de uma grade.",
	"dig": "Terra revirada, com duas ripas cruzadas em cima.",
	"shed": "Uma casinha sem porta. A parede da frente está rachada.",
	"web": "Dois postes com argolas no alto.",
	"cairn": "Uma pilha de pedras achatadas.",
	"jar": "Um pote de barro no alto de um poste. Alguma coisa chacoalha dentro.",
	"pebble": "Uma pedra rachada de fora a fora. Tilinta quando se bate o pé.",
	"sluice": "Uma placa de ferro no chão, com folga em volta. Com o seu peso, nem se mexe.",
	"relay": "Uma engrenagem parada, com dois pinos de cobre em cima. Nenhum fio chega aqui.",
	"prize": "Um baú.",
	"mouth": "Uma parede de gelo rachada. Atrás dela está escuro, e sopra um vento.",
	"tomb": "Um jazigo. A tampa no chão é pesada demais para as mãos.",
	"liftpower": "A plataforma do elevador não se move.",
	"crow": "Um corvo de ferro.",
	"pit": "O chão acabou, junto de fragmentos de madeira.",
	"ghostlever": "Um toco de alavanca, quebrado rente ao chão.",
}
const TOOLS = {
	"shinkai": ["raio", "rifle", "carretel"],
	"thomas": ["corrosao", "sal", "teia", "lampiao"],
	"mikhail": ["vento", "rifle", "picareta", "corda", "botas"],
}
const HELD = ["botas", "carretel", "lampiao"]
const NO_LOOT = ["cache", "crow", "salt", "dig", "cairn", "jar", "pebble", "mouth", "tomb", "prize", "pit", "ghostlever"]
const DIG_LOOT = {"cache": {"mats": {"amber": 2}, "souls": 250}, "dig": {"souls": 60}, "cairn": {"souls": 50}}
const SONG = [0, 3, 1, 4, 2]
const TONES = [392, 440, 523, 587, 659]
const GRAVES = [2, 0, 4, 1, 3]
const WISP = [Vector2.ZERO, Vector2(11, 7), Vector2(3, 17), Vector2(-10, 10), Vector2(-6, -6)]
const CHESTS = {"mill": [0, 4.6], "yard": [2.6, -2.4], "fires": [-3, 3.2], "stones": [0, -9],
	"mast": [4, 0], "eye": [-4.5, 0], "statues": [0, -8.5], "vanes": [0, -7], "blocks": [0, -6],
	"light": [-6, -6], "conductor": [0, -6], "dial": [3.6, 0], "race": [0, -20]}

var zones := {}
var by_id := {}
var flags: Dictionary
var state: Dictionary
var lamp := Lamp.new()
var wire: Array[Vector3] = []
var local := {}
var zone := "land"
var time := 0.0
var torch_until := 0.0
var _loot := 0


func _init(progress: Dictionary) -> void:
	state = progress
	flags = state.flags
	_add_zone("land", Sites.SITES + Dungeons.ENTRIES)
	for id in Dungeons.DUNGEONS:
		_add_zone(id, Dungeons.DUNGEONS[id].sites)


func _add_zone(id: String, rows: Array) -> void:
	var entries := []
	for i in rows.size():
		var row: Array = rows[i]
		var opts: Dictionary = {} if row.size() < 5 or row[4] == null else row[4].duplicate(true)
		if row[0] not in NO_LOOT:
			if not opts.has("give"):
				opts.give = Data.LOOT_SECRET[_loot % Data.LOOT_SECRET.size()]
			_loot += 1
		var spot := {"kind": row[0], "id": row[1], "at": Vector3(row[2], 0, row[3]), "o": opts, "index": i}
		entries.append(spot)
		by_id[spot.id] = spot
	zones[id] = entries


func change_zone(id: String) -> void:
	if zone == id:
		return
	zone = id
	wire.clear()
	local.clear()
	torch_until = 0.0
	lamp.home()


func has(id: String) -> bool:
	return bool(flags.get("x_" + id, false))


func completed() -> Array:
	var ids := []
	for key: String in flags:
		if key.begins_with("x_") and flags[key]:
			ids.append(key.substr(2))
	for id in local:
		if local[id].get("live", false):
			ids.append(id)
	return ids


func can_use(hero: String, tool: String) -> bool:
	return tool in TOOLS.get(hero, []) and (tool not in HELD or tool in state.items)


func stake(hero: String, p: Vector3, clear_path: Callable) -> bool:
	if not can_use(hero, "carretel"):
		return false
	for existing: Vector3 in wire:
		if flat_distance(p, existing) < 1.2:
			wire.clear()
			return true
	if wire.size() >= 3:
		return false
	if not wire.is_empty() and (flat_distance(wire[-1], p) > 16 or not clear_path.call(wire[-1], p)):
		return false
	wire.append(p)
	return true


static func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _ground(at: Vector3, y: float = 0.0) -> Vector3:
	at.y = y + (Land.floor(at.x, at.z) if zone == "land" else 0.0)
	return at


func _at(s: Dictionary, offset: Vector2 = Vector2.ZERO, y: float = 0.0) -> Vector3:
	return _ground(s.at + Vector3(offset.x, 0, offset.y), y)


func _chest(s: Dictionary) -> Vector3:
	match s.kind:
		"relay":
			return _ground(Vector3(3, 0, -158))
		"sluice":
			return _ground(Vector3(4, 0, Dungeons.POOL.z0 - 3))
		"web":
			return _at(s, Vector2(s.o.to[0], s.o.to[1]) * 1.12)
	var offset: Array = CHESTS.get(s.kind, [0, 0])
	return _at(s, Vector2(offset[0], offset[1]))


func _memory(s: Dictionary) -> Dictionary:
	if not local.has(s.id):
		local[s.id] = {}
	return local[s.id]


func _solve(s: Dictionary, at: Vector3) -> bool:
	if has(s.id):
		return false
	flags["x_" + s.id] = 1
	solved.emit(s.id, at)
	return true


func _open(s: Dictionary) -> bool:
	if has(s.id + "c"):
		return false
	flags["x_" + s.id + "c"] = 1
	Progress.give(state, s.o.get("give", {}))
	solved.emit(s.id + "c", _chest(s))
	return true


func _collect(s: Dictionary, at: Vector3) -> bool:
	if not _solve(s, at):
		return false
	if s.kind == "crow":
		var count: int = flags.get("x_crows", 0) + 1
		flags.x_crows = count
		Progress.give(state, Data.TITHE.get(str(count), {}))
		cue.emit(s.id, [1200])
	else:
		Progress.give(state, s.o.get("give", DIG_LOOT.get(s.kind, {})))
	return true


func examine(id: String) -> String:
	var s: Dictionary = by_id.get(id, {})
	if s.is_empty():
		return ""
	if s.kind == "chain" and s.o.get("roots", false):
		return "Raízes grossas abraçam um baú."
	if s.kind == "shed" and s.o.get("ghost", false):
		return "Uma casinha sem porta. Uma das paredes é fria demais."
	return KINDS[s.kind]


func _action(list: Array, s: Dictionary, verb: String, at: Vector3, radius: float, key: String,
		index: int = -1, hero: String = "") -> void:
	list.append({"id": s.id, "text": verb, "at": at, "radius": radius, "key": key, "index": index, "hero": hero})


func choices(s: Dictionary, hero: String, night: bool) -> Array:
	var list := []
	var done := has(s.id)
	var p := _at(s)
	if not done or s.kind in ["web", "night"]:
		match s.kind:
			"mill":
				_action(list, s, "Soprar as pás", _at(s, Vector2(0, 3.4)), 3.4, "solve", -1, "mikhail")
			"yard":
				_action(list, s, "Examinar", _at(s, Vector2(0, 7.2)), 3, "look")
				_action(list, s, "Erguer a tranca", _at(s, Vector2(0, 5)), 1.6, "solve")
			"fires":
				_action(list, s, "Acender o archote" if has("archote") else "Examinar", p, 2.2,
					"torch" if has("archote") else "look")
				for i in 3:
					_action(list, s, "Acender o braseiro", _part(s, i), 2.2, "fire", i)
			"stones":
				_action(list, s, "Ouvir a pedra do meio", p, 2, "listen")
				for i in 5:
					_action(list, s, "Tocar a pedra", _part(s, i), 2, "sequence", i)
			"levers":
				for i in 3:
					_action(list, s, "Puxar a alavanca", _part(s, i), 2, "timer", i, ["shinkai", "thomas", "mikhail"][i])
			"statues", "vanes":
				for i in _count(s):
					_action(list, s, "Girar" if s.kind == "statues" else "Soprar", _part(s, i), 2, "turn", i,
						"" if s.kind == "statues" else "mikhail")
			"blocks":
				var block: Vector2 = _memory(s).get("block", Vector2(-2, 4))
				_action(list, s, "Empurrar", _at(s, block), 2.2, "push")
			"tombs":
				for i in 5:
					_action(list, s, "Bater na lápide", _part(s, i), 1.25, "sequence", i)
			"chain", "mast", "tomb", "conductor", "relay":
				var verbs := {"chain": "Corroer as raízes" if s.o.get("roots", false) else "Corroer a corrente",
					"mast": "Dar uma descarga", "tomb": "Arrancar a tampa", "conductor": "Dar uma descarga", "relay": "Dar uma descarga"}
				var at := _ground(Vector3(-6, 0, -144.5)) if s.kind == "relay" else p
				var who := "thomas" if s.kind in ["chain", "tomb"] else "shinkai"
				_action(list, s, verbs[s.kind], at, 2.4, "charge" if who == "shinkai" else "solve", -1, who)
				if s.kind == "conductor":
					for i in 3:
						if i not in _memory(s).get("rods", []):
							_action(list, s, "Erguer a haste", _part(s, i), 1.8, "rod", i)
				elif s.kind == "relay":
					_action(list, s, "Ler", _ground(Vector3(-7.6, 0, -140)), 1.8, "note")
			"cache", "dig":
				if s.kind == "dig" or state.notes.has(s.o.get("note", "cache")):
					var offset := Vector2(0.6, 0) if s.kind == "cache" else Vector2.ZERO
					_action(list, s, "Cavar" if has("pa") else "Examinar", _at(s, offset), 2,
						"collect" if has("pa") else "look")
			"cairn":
				_action(list, s, "Desmontar", p, 1.8, "collect")
			"crow":
				if not done and (not s.o.get("night", false) or night) and s.o.get("h", 1) < 2:
					_action(list, s, "Pegar o corvo de ferro", p, 1.8, "collect")
			"race":
				_action(list, s, "Puxar a alavanca", p, 2, "race")
				if _memory(s).get("until", 0.0) > time:
					_action(list, s, "Abrir o baú", _chest(s) + Vector3(0, 0, 1.9), 2.4, "prize")
			"prize", "web", "night":
				if (s.kind != "night" or night) and not has(s.id + "c"):
					_action(list, s, "Abrir o baú", _chest(s), 2.2, "prize")
			"ghostlever":
				_action(list, s, "Puxar" if lamp.lit(p) else "Examinar", p, 2, "ghost" if lamp.lit(p) else "look")
			"light", "pit", "liftpower":
				pass
			"sluice":
				_action(list, s, "Ler", _ground(Vector3(-7.6, 0, Dungeons.POOL.z1 + 2)), 1.8, "note")
				_action(list, s, "Examinar", _ground(Vector3(-5, 0, Dungeons.POOL.z0 - 2.6)), 1.6, "look")
			_:
				_action(list, s, "Examinar", p, 2.6, "look")
	if done and s.kind == "salt" and not has(s.id + "2"):
		_action(list, s, "Cavar" if has("pa") else "Examinar", _at(s, Vector2(9, 12)), 2,
			"salt_dig" if has("pa") else "look")
	elif done and s.kind not in ["night", "prize", "race", "web", "liftpower"] and (
			s.kind not in NO_LOOT) and not has(s.id + "c"):
		_action(list, s, "Abrir o baú", _chest(s), 2.2, "open")
	for action: Dictionary in list:
		if not action.hero.is_empty() and action.hero != hero:
			action.key = "look"
			action.text = "Examinar"
	return list


func nearest(p: Vector3, hero: String, night: bool) -> Dictionary:
	var best := {}
	var distance := INF
	for s: Dictionary in zones.get(zone, []):
		if flat_distance(p, s.at) > 55:
			continue
		for action: Dictionary in choices(s, hero, night):
			var d := flat_distance(p, action.at)
			if d < action.radius and d < distance:
				best = action
				distance = d
	return best


func interact(action: Dictionary, hero: String, p: Vector3, night: bool) -> bool:
	var s: Dictionary = by_id.get(action.get("id", ""), {})
	if s.is_empty() or s not in zones.get(zone, []):
		return false
	for candidate: Dictionary in choices(s, hero, night):
		if candidate.key == action.get("key") and candidate.index == action.get("index") and (
				flat_distance(p, candidate.at) < candidate.radius):
			return _perform(s, candidate, p)
	return false


func _perform(s: Dictionary, action: Dictionary, p: Vector3) -> bool:
	var memory := _memory(s)
	var i: int = action.index
	match action.key:
		"look":
			return false
		"solve":
			return _solve(s, _chest(s))
		"collect":
			return _collect(s, action.at)
		"charge":
			return _charge(s, action.at)
		"open":
			return _open(s)
		"prize":
			_solve(s, _chest(s))
			return _open(s)
		"salt_dig":
			flags["x_" + s.id + "2"] = 1
			Progress.give(state, s.o.get("give", {"piece": 1}))
		"note":
			var note := "wire" if s.kind == "relay" else "iron"
			Progress.give(state, {"note": note})
		"torch":
			torch_until = time + 16
			memory.fires = []
		"fire":
			if time >= torch_until:
				return false
			var fires: Array = memory.get("fires", [])
			if i not in fires:
				fires.append(i)
			memory.fires = fires
			if fires.size() == 3:
				_solve(s, _chest(s))
		"listen":
			if time < memory.get("listen", 0.0):
				return false
			memory.listen = time + 4
			memory.sequence = []
			var tones := []
			for n in s.o.get("song", SONG):
				tones.append(TONES[n])
			cue.emit(s.id, tones)
		"sequence":
			_sequence(s, i)
		"timer":
			_timed(s, i, 18)
		"turn":
			return _turn(s, i)
		"push":
			return _push(s, p, 1)
		"rod":
			var rods: Array = memory.get("rods", [])
			rods.append(i)
			memory.rods = rods
		"race":
			memory.until = time + 4.2
		"ghost":
			memory.live = true
		_:
			return false
	return true


func _count(s: Dictionary) -> int:
	return 3 + int(s.index) % 2 if s.kind == "statues" else 3


func _part(s: Dictionary, i: int) -> Vector3:
	var lists := {
		"fires": [Vector2(-9, -4), Vector2(8, -7), Vector2(2, 10)],
		"levers": [Vector2(-7, 0), Vector2(0, -4), Vector2(7, 0)],
		"vanes": [Vector2(-7, 2), Vector2(0, 5), Vector2(7, 2)],
		"conductor": [Vector2(-6, 3), Vector2(0, 5), Vector2(6, 3)],
		"bells": [Vector2(-8.38, 3), Vector2(1.62, -9), Vector2(10.62, 2)],
	}
	if lists.has(s.kind):
		return _at(s, lists[s.kind][i])
	if s.kind == "tombs":
		return _at(s, Vector2((i - 2) * 2.6, 0))
	var a: float = TAU * i / (5 if s.kind == "stones" else _count(s))
	if s.kind == "stones":
		a += 0.4
	return _at(s, Vector2(sin(a), cos(a)) * (6.5 if s.kind == "stones" else 6))


func _sequence(s: Dictionary, i: int) -> void:
	var memory := _memory(s)
	if s.kind == "tombs":
		var tone: int = GRAVES[i]
		cue.emit(s.id, [TONES[tone]])
		var index: int = memory.get("index", 0)
		memory.index = index + 1 if tone == index else (1 if tone == 0 else 0)
		if memory.index == 5:
			_solve(s, _chest(s))
	else:
		cue.emit(s.id, [TONES[i]])
		var song: Array = s.o.get("song", SONG)
		var sequence: Array = memory.get("sequence", [])
		sequence.append(i)
		if sequence.size() > song.size():
			sequence.pop_front()
		memory.sequence = sequence
		if sequence == song:
			_solve(s, _chest(s))


func _timed(s: Dictionary, i: int, duration: float) -> void:
	var memory := _memory(s)
	var times: Array = memory.get("times", [-1.0, -1.0, -1.0])
	times[i] = time + duration
	memory.times = times
	if times.all(func(t: float) -> bool: return t > time):
		_solve(s, _chest(s))


func _turn(s: Dictionary, i: int) -> bool:
	var memory := _memory(s)
	var turns := turns_for(s)
	var cooldown: Dictionary = memory.get("turn_until", {})
	if s.kind == "vanes" and cooldown.get(i, 0.0) > time:
		return false
	cooldown[i] = time + 0.8
	memory.turn_until = cooldown
	turns[i] = (turns[i] + 1) % 4
	if turns.all(func(k: int) -> bool: return k == 0):
		_solve(s, _chest(s))
	return true


func turns_for(s: Dictionary) -> Array:
	var memory := _memory(s)
	var turns: Array = memory.get("turns", [])
	if turns.is_empty():
		var random := Data.Random.new(absi(floori(s.at.x * 31 + s.at.z * 17 + 0.5)) + 1)
		for _i in _count(s):
			turns.append(0 if has(s.id) else 1 + floori(random.next() * 3))
		memory.turns = turns
	return turns


func _push(s: Dictionary, p: Vector3, direction: int) -> bool:
	var memory := _memory(s)
	var block: Vector2 = memory.get("block", Vector2(-2, 4))
	var at := _at(s, block)
	var delta := Vector2(at.x - p.x, at.z - p.z) * direction
	var axis := Vector2(signf(delta.x), 0) if absf(delta.x) > absf(delta.y) else Vector2(0, signf(delta.y))
	var next := block + axis * 2
	if absf(next.x) > 7 or absf(next.y) > 7:
		next = Vector2(-2, 4)
	memory.block = next
	if next.distance_to(Vector2(4, 2)) < 0.5:
		_solve(s, _chest(s))
	return true


func _charge(s: Dictionary, p: Vector3) -> bool:
	if s.kind == "conductor" and _memory(s).get("rods", []).size() != 3:
		return false
	if s.kind == "relay":
		if not wire.any(func(at: Vector3) -> bool: return flat_distance(at, p) < 2.6):
			return false
		if not wire.any(func(at: Vector3) -> bool: return flat_distance(at, Vector3(-6, 0, -155.5)) < 2.4):
			return false
	return _solve(s, _chest(s))


static func _hit(a: Vector3, b: Vector3, at: Vector3, radius: float) -> bool:
	return Geometry3D.get_closest_point_to_segment(at, a, b).distance_to(at) < radius


func rope_anchor(a: Vector3, b: Vector3) -> Vector3:
	for s: Dictionary in zones.get(zone, []):
		if s.kind not in ["yard", "web"] or flat_distance(a, s.at) > 26:
			continue
		var p := _at(s, Vector2.ZERO, 8.3 if s.kind == "yard" else 5.6)
		if _hit(a, b, p, 1.45):
			return _at(s, Vector2(0, 2.8)) if s.kind == "yard" else _chest(s)
		if s.kind == "web":
			var offset := Vector2(s.o.to[0], s.o.to[1])
			if _hit(a, b, _at(s, offset, 5.6), 1.45):
				return _chest(s)
	return Vector3.INF


func touch(hero: String, tool: String, a: Vector3, b: Vector3, night: bool) -> bool:
	if not can_use(hero, tool):
		return false
	var changed := false
	for s: Dictionary in zones.get(zone, []):
		if has(s.id) or flat_distance(s.at, a) > 60:
			continue
		var p := _at(s)
		var matches := false
		match s.kind:
			"crow":
				matches = tool in ["rifle", "picareta"] and (night or not s.o.get("night", false)) and (
					_hit(a, b, p + Vector3.UP * (s.o.get("h", 1) + 0.35), 0.7 if tool == "rifle" else 1.0))
			"mill":
				matches = tool == "vento" and _hit(a, b, _at(s, Vector2(0, 3), 7.4), 4.5)
			"rock", "pebble", "mouth":
				matches = tool == "picareta" and _hit(a, b, p + Vector3.UP * (1.6 if s.kind == "mouth" else 0.8), 2.0)
			"chain":
				matches = tool == "corrosao" and flat_distance(a, p) < 4
			"tomb":
				matches = tool == "teia" and _hit(a, b, p + Vector3.UP * 0.5, 1.8)
			"eye":
				matches = tool == "rifle" and _hit(a, b, _at(s, Vector2(-0.55, 0), 4.8), 0.8)
			"hang":
				matches = tool == "rifle" and (_hit(a, b, _at(s, Vector2(0, 0), 5.2), 0.7)
					or _hit(a, b, _at(s, Vector2(0, 0), 3.7), 0.8))
			"jar":
				matches = tool in ["rifle", "picareta"] and _hit(a, b, p + Vector3.UP * 3, 0.7)
			"mast", "conductor", "relay":
				var coil := Vector3(-6, 0, -144.5) if s.kind == "relay" else p
				if tool == "raio" and flat_distance(a, coil) < 8:
					changed = _charge(s, coil) or changed
			"liftpower":
				matches = tool == "raio" and _hit(a, b, p + Vector3.UP * 3.6, 6)
			"salt":
				matches = tool == "sal" and flat_distance(a, p) < 4.5
			"shed":
				matches = (tool == "sal" if s.o.get("ghost", false) else tool == "picareta") and (
					_hit(a, b, _at(s, Vector2(0, 2.6), 1.3), 3))
			"vanes", "bells":
				for i in 3:
					if s.kind == "vanes" and tool == "vento" and _hit(a, b, _part(s, i) + Vector3.UP * 1.5, 3):
						changed = _turn(s, i) or changed
					elif s.kind == "bells" and tool in ["rifle", "picareta"] and _hit(a, b,
							_part(s, i) + Vector3.UP * [4, 6, 5][i], 0.8):
						_timed(s, i, 8)
						changed = true
			"blocks":
				var block: Vector2 = _memory(s).get("block", Vector2(-2, 4))
				if tool == "teia" and _hit(a, b, _at(s, block, 0.7), 1.4):
					changed = _push(s, a, -1) or changed
		if matches:
			if s.kind in ["crow", "jar", "pebble"]:
				changed = _collect(s, p) or changed
			else:
				changed = _solve(s, _chest(s)) or changed
	return changed


func step(dt: float, p: Vector3, climate: Dictionary, iron: bool) -> Vector3:
	time += dt
	var rain: float = climate.get("rain", 0.0)
	if zone == "land" and rain > 0.35:
		torch_until = 0.0
	for s: Dictionary in zones.get(zone, []):
		if has(s.id) or flat_distance(s.at, p) > 130:
			continue
		match s.kind:
			"night":
				if climate.get("night", 0.0) > 0.5:
					_solve(s, _chest(s))
			"rain":
				if rain >= 0.35:
					var m := _memory(s)
					m.fill = m.get("fill", 0.0) + dt * 0.2
					if m.fill >= 0.7:
						_solve(s, _chest(s))
			"dial":
				var hour: float = climate.get("time", 0.0)
				if hour > 0.69 and hour < 0.8 and flat_distance(p, s.at) < 6:
					_solve(s, _chest(s))
			"light":
				var m := _memory(s)
				var k: int = m.get("wisp", 0)
				if flat_distance(p, _at(s, WISP[k])) < 3:
					m.wisp = k + 1
					if m.wisp == WISP.size():
						_solve(s, _chest(s))
			"pit":
				if p.z > Data.PIT.z0 + 0.2 and p.z < Data.PIT.z1 - 0.2 and not pit_lit(p):
					return Vector3(Data.PIT.back[0], 0, Data.PIT.back[1])
			"ghostlever":
				var m := _memory(s)
				if not lamp.lit(_at(s)):
					m.live = false
				elif m.get("live", false) and p.z < s.o.gate - 1.2:
					_solve(s, _at(s))
			"sluice":
				if iron and flat_distance(p, Vector3(-5, 0, Dungeons.POOL.z0 - 2.6)) < 1.1:
					_solve(s, _chest(s))
	return p


func pit_lit(p: Vector3) -> bool:
	if not lamp.lit(p):
		return false
	for i in range(1, Data.PIT.path.size()):
		var a: Array = Data.PIT.path[i - 1]
		var b: Array = Data.PIT.path[i]
		if _hit(Vector3(a[0], 0, a[1]), Vector3(b[0], 0, b[1]), Vector3(p.x, 0, p.z), 1.6):
			return true
	return false
