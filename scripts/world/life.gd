extends RefCounted

const Land = preload("res://scripts/world/land.gd")
const Globe = preload("res://scripts/world/globe.gd")
const Ambience = preload("res://scripts/world/ambience.gd")
const Data = preload("res://scripts/world/data.gd")
const WHO = Ambience.WHO
const SIDE = 96.0

var herds := {}
var _cell := Vector2i.MAX
var _night := false
var time := 0.0


static func roll(i: int, j: int, night: bool) -> Dictionary:
	var random := Data.Random.new(i * 73856 ^ j * 19349 ^ (977 if night else 0) ^ 31)
	if random.next() > (0.5 if night else 0.74):
		return {}
	var outside := Globe.outside(i * SIDE, j * SIDE)
	for _n in 5:
		var p := Vector3((i + 0.1 + random.next() * 0.8) * SIDE, 0, (j + 0.1 + random.next() * 0.8) * SIDE)
		var land := Globe.land_of(p.x, p.z)
		var options: Array = WHO.get(land, Ambience.FAR_ if outside else Ambience.OLD)[1 if night else 0]
		var k: String = options[floori(random.next() * options.size())]
		var info: Dictionary = Data.ANIMALS[k]
		var high: bool = bool(info.get("high", false))
		var swimmer: bool = bool(info.get("swim", false))
		if high and random.next() < 0.55:
			continue
		if Globe.inland(p.x, p.z) < (-30 if high else 12) or (not high and swimmer != (Land.wet(p.x, p.z) > 0)):
			continue
		if not high and not swimmer and Data.slope(p.x, p.z, 3) > 2.4:
			continue
		if not high and (Land.road(p.x, p.z).get("d", INF) < 9 or Data.near_place(p, 34, 0, 0)):
			continue
		var count: int = info.n_[0] + floori(random.next() * (info.n_[1] - info.n_[0] + 1))
		var height := 16 + random.next() * 22
		var circle := 14 + random.next() * 22 if high else 0.0
		var herd := {"kind": k, "at": p, "height": height, "circle": circle, "members": []}
		for _it in count:
			var yaw := random.next() * TAU
			var r: float = 1.5 + sqrt(random.next()) * (5 if info.get("bird", false) else 3 + info.l * 7)
			var pos := p + Vector3(sin(yaw), 0, cos(yaw)) * r
			herd.members.append({"at": pos, "yaw": random.next() * TAU, "stride": random.next() * 9,
				"pace": 0.8 + random.next() * 0.3, "wait": random.next() * 5,
				"down": random.next() < 0.6, "phase": random.next() * TAU})
		return herd
	return {}


func step(p: Vector3, night: bool, dt: float, mounted: bool, battle: bool) -> bool:
	time += dt
	var now := Vector2i(floori(p.x / SIDE), floori(p.z / SIDE))
	var changed := now != _cell or night != _night
	if changed:
		var current := {}
		for z in range(-1, 2):
			for x in range(-1, 2):
				var cell := now + Vector2i(x, z)
				var key := Vector3i(cell.x, cell.y, int(night))
				current[key] = herds[key] if herds.has(key) else roll(cell.x, cell.y, night)
		herds = current
		_cell = now
		_night = night
	for herd: Dictionary in herds.values():
		if herd.is_empty():
			continue
		var info: Dictionary = Data.ANIMALS[herd.kind]
		for animal: Dictionary in herd.members:
			var at: Vector3 = animal.at
			var d := Vector2(p.x - at.x, p.z - at.z).length()
			if info.get("high", false):
				var angle: float = animal.phase + time * 0.28
				at = herd.at + Vector3(cos(angle) * herd.circle, 0, sin(angle) * herd.circle)
				animal.yaw = -angle
			elif d < info.get("shy", 12) * (1.2 if mounted else 1.0) or (battle and d < 30):
				var direction := Vector3(at.x - p.x, 0, at.z - p.z).normalized()
				var next: Vector3 = at + direction * info.get("run", 4.0) * animal.pace * dt
				if (Land.wet(next.x, next.z) > 0) == bool(info.get("swim", false)):
					at = next
					animal.yaw = atan2(direction.x, direction.z)
			at.y = Land.WATER if info.get("swim", false) else Land.floor(at.x, at.z)
			if info.get("high", false):
				at.y += herd.height
			animal.at = at
	return changed
