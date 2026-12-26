extends RefCounted

const Data = preload("res://scripts/world/data.gd")
const Land = preload("res://scripts/world/land.gd")
const Lands = preload("res://scripts/world/lands.gd")
const Globe = preload("res://scripts/world/globe.gd")
const Regions = preload("res://scripts/world/regions.gd")
const Progress = preload("res://scripts/world/progress.gd")
const SIDE = 62.0
const REACH = 3.0
const RENEW = 3
const LAIR = 230.0
const ONCE = ["nest", "cairn", "cart", "bench", "bell", "grave"]
const LABELS = {"herb": "Colher", "shrooms": "Colher", "orchard": "Colher os frutos", "hive": "Tirar o mel",
	"ore": "Quebrar o veio", "crystal": "Partir o cristal", "amber": "Raspar a resina", "carcass": "Revirar os ossos",
	"antlers": "Pegar a galhada", "nest": "Olhar o ninho", "cairn": "Pôr uma pedra", "cart": "Revistar a carroça",
	"bench": "Sentar e olhar", "bell": "Tocar o sino", "grave": "Ficar um instante", "spring": "Beber da fonte",
	"bath": "Entrar na água quente"}


static func _camp_near(p: Vector3, radius: float) -> bool:
	for camp: Dictionary in Regions.SPOTS.camps.values():
		if Vector2(camp.at.x - p.x, camp.at.z - p.z).length() < radius:
			return true
	return false


static func roll(i: int, j: int) -> Dictionary:
	var random := Data.Random.new((i * 92821 + j * 68917) ^ 5077)
	if random.next() < 0.16:
		return {}
	for _n in 6:
		var p := Vector3((i + 0.1 + random.next() * 0.8) * SIDE, 0, (j + 0.1 + random.next() * 0.8) * SIDE)
		var land := Globe.land_of(p.x, p.z)
		if land.is_empty() or Globe.inland(p.x, p.z) < 40 or Land.wet(p.x, p.z) > 0:
			continue
		if Land.road(p.x, p.z).get("d", INF) < 6 or Data.slope(p.x, p.z, 2) > 1.1:
			continue
		if Data.near_place(p, 58, 8, 0) or _camp_near(p, 14):
			continue
		p.y = Land.floor(p.x, p.z)
		var options: Array = Lands.TERRAS[land].finds
		return {"id": "%d,%d" % [i, j], "land": land, "kind": options[floori(random.next() * options.size())],
			"at": p, "yaw": random.next() * TAU, "random": random}
	return {}


static func lair(i: int, j: int) -> Dictionary:
	var random := Data.Random.new((i * 50021 + j * 31337) ^ 911)
	if random.next() < 0.3:
		return {}
	for _n in 8:
		var p := Vector3((i + 0.15 + random.next() * 0.7) * LAIR, 0, (j + 0.15 + random.next() * 0.7) * LAIR)
		var land := Globe.land_of(p.x, p.z)
		if land.is_empty() or Globe.inland(p.x, p.z) < 60 or Land.wet(p.x, p.z) > 0 or Land.road(p.x, p.z).get("d", INF) < 19:
			continue
		if Data.slope(p.x, p.z, 2) > 0.9 or Data.near_place(p, 95, 45, 0) or _camp_near(p, 60):
			continue
		var options: Array = Lands.TERRAS[land].foes
		var night := random.next() < 0.25
		return {"id": "l%d_%d" % [i, j], "zone": "land", "at": p, "kinds": options[floori(random.next() * options.size())],
			"mul": 1 + random.next() * 0.2, "night": night}
	return {}


static func ready(state: Dictionary, find: Dictionary) -> bool:
	var taken: Dictionary = state.finds
	return not taken.has(find.id) or (find.kind not in ONCE and state.rests - taken[find.id] >= RENEW)


static func take(state: Dictionary, find: Dictionary) -> Dictionary:
	if find.is_empty() or not ready(state, find):
		return {}
	var random: RefCounted = find.random
	var result := {"heal": 0.0, "payout": {}}
	match find.kind:
		"herb":
			result.heal = 0.12
			result.payout = {"souls": 15}
		"shrooms":
			result.heal = -0.08 if random.next() < 0.22 else 0.18
		"orchard":
			result.heal = 0.15
			result.payout = {"souls": 10}
		"hive":
			result.heal = 0.25 if random.next() < 0.4 else 0.3
		"ore", "carcass":
			var material := "steel" if find.kind == "ore" else "bone"
			result.payout = {"mats": {material: 2 if random.next() < 0.4 else 1}}
		"crystal", "amber", "antlers":
			var material: String = {"crystal": "frost", "amber": "amber", "antlers": "horn"}[find.kind]
			result.payout = {"mats": {material: 1}}
		"spring", "bath":
			result.heal = 0.4 if find.kind == "spring" else 1.0
		"cairn":
			result.payout = {"souls": 50}
		"nest":
			result.payout = {"souls": 35}
		"cart":
			result.payout = [{"mats": {"steel": 2}}, {"souls": 130}, {"mats": {"steel": 1, "bone": 1}}][floori(random.next() * 3)]
	Progress.give(state, result.payout)
	state.finds[find.id] = state.rests
	return result
