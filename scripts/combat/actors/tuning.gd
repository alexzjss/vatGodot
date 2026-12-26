class_name CombatTuning
extends RefCounted

const FAR := 28.0
const ASSETS := "res://assets/generated/"

var TUNE: Dictionary
var DIFF: Dictionary
var MOVES: Dictionary
var ATTRS: Dictionary
var TRAITS: Dictionary
var STATS: Dictionary
var _fighters: Dictionary


func _init(tuning_data: Variant = null, roster_data: Variant = null) -> void:
	var tuning := read_data("data/tuning.json") if tuning_data == null else as_dict(tuning_data)
	var roster := read_data("data/roster.json") if roster_data == null else as_dict(roster_data)
	TUNE = as_dict(tuning.get("tune"))
	DIFF = as_dict(tuning.get("diff"))
	MOVES = as_dict(tuning.get("moves"))
	ATTRS = as_dict(roster.get("attrs"))
	TRAITS = as_dict(roster.get("traits"))
	STATS = as_dict(roster.get("stats"))
	_fighters = as_dict(roster.get("fighters"))


static func as_dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}


static func read_data(path: String) -> Dictionary:
	var file := FileAccess.open(ASSETS + path, FileAccess.READ)
	return as_dict(JSON.parse_string(file.get_as_text())) if file != null else {}


static func _delta(points: Dictionary, key: String) -> float:
	var value: Variant = points.get(key)
	return float(value) - 3.0 if value != null else 0.0


static func attr_of(points: Variant = null) -> Dictionary:
	var p := as_dict(points)
	var strength := _delta(p, "strength")
	var agility := _delta(p, "agility")
	var reach := _delta(p, "range")
	var control := _delta(p, "control")
	return {
		"power": 1.0 + 0.08 * strength, "post": 1.0 + 0.08 * strength,
		"vigor": 1.0 + 0.1 * _delta(p, "vigor"), "speed": 1.0 + 0.05 * agility,
		"run": 1.0 + 0.06 * agility, "dodge": 1.0 - 0.08 * agility,
		"window": 1.0 + 0.05 * agility, "ranged": 1.0 + 0.12 * reach,
		"reach": 1.0 + 0.04 * reach, "hold": 1.0 + 0.15 * control,
		"aura": 1.0 + 0.07 * control, "reload": 1.0 - 0.1 * control,
	}


static func _sum(values: Array) -> float:
	var total := 0.0
	for value in values:
		total += float(value)
	return total


func weapon_stats(id: StringName, weapon: Dictionary, forge: int = 0) -> Dictionary:
	var style := as_dict(MOVES.get(weapon.get("moves", ""))).duplicate()
	style.merge(as_dict(as_dict(_fighters.get(id)).get("tune")), true)
	style.merge(as_dict(weapon.get("tune")), true)
	var light: Array = style.get("light", [])
	var cancel: Array = style.get("cancel", [])
	var heavy: Array = style.get("heavy", [])
	var cancel_time := _sum(cancel)
	if light.is_empty() or heavy.is_empty() or cancel_time <= 0.0 or not style.has_all(["rate", "range"]):
		return {}
	var hard := 1.0 + 0.08 * forge
	var raw := {
		"damage": _sum(light) / light.size() * hard,
		"speed": light.size() / cancel_time * float(style.rate),
		"reach": style.range, "guard": float(style.get("post", 1.0)),
		"charged": float(heavy[0]) * hard,
	}
	if raw.guard == 0.0:
		raw.guard = 1.0
	var bars := {}
	for key in STATS:
		var limits: Array = STATS[key]
		var low := float(limits[1])
		var high := float(limits[2])
		bars[key] = roundi(clampf(100.0 * (float(raw[key]) - low) / (high - low), 5.0, 100.0))
	return bars


func trait_blow(player: Dictionary, boss: Dictionary, blow: Dictionary) -> Dictionary:
	var key: String = as_dict(player.get("H")).get("trait", "")
	var stats := as_dict(TRAITS.get(key))
	var result := {"dmg": 1.0, "post": 1.0}
	if stats.is_empty():
		return result
	match key:
		"katana":
			if float(player.get("time", 0.0)) - float(player.get("openedAt", -99.0)) <= stats.window:
				result.dmg = stats.dmg
				player.openedAt = -99
		"drill":
			var combo := as_dict(as_dict(player.get("g")).get("combo"))
			result.post += minf(stats.max, float(combo.get("n", 0)) * stats.step)
		"hatchet", "noite":
			var target := boss if key == "hatchet" else player
			if float(target.get("hp", 0.0)) < float(target.get("maxHp", 0.0)) * stats.below:
				result.dmg = stats.dmg
		"rapier":
			if float(blow.get("d", 0.0)) > float(blow.get("range", 0.0)) * stats.from:
				result.dmg = stats.dmg
		"brawl":
			if boss.get("st") == "broken":
				result.dmg = stats.dmg
		"rubra":
			if player.get("st") == "heavy":
				result.dmg += stats.step * float(player.get("lvl", 0))
		"maul":
			if player.get("st") == "heavy" and float(player.get("lvl", 0)) > 0.0:
				result.post = stats.post
		"retalhadora":
			if float(player.get("time", 0.0)) - float(player.get("dodgedAt", -99.0)) <= stats.window:
				result.dmg = stats.dmg
		"starcutter":
			if float(player.get("energy", 0.0)) >= stats.from:
				result.dmg = stats.dmg
		"chifre":
			if boss.get("st") == "attack":
				result.post = stats.post
	return result


func trait_landed(player: Dictionary, boss: Dictionary, blow: Dictionary) -> void:
	var key: String = as_dict(player.get("H")).get("trait", "")
	var stats := as_dict(TRAITS.get(key))
	if stats.is_empty():
		return
	var heavy := bool(blow.get("heavy", false))
	if key == "karate":
		var aura := as_dict(TUNE.get("aura"))
		_gain(player, float(aura.get("heavy" if heavy else "light", 0.0)) * (stats.aura - 1.0))
	elif key == "osso":
		var max_hp := float(player.get("maxHp", 0.0))
		player.hp = minf(max_hp, float(player.get("hp", 0.0)) + max_hp * stats.heal)
	elif heavy:
		match key:
			"saqueadora":
				_gain(player, stats.aura)
			"geada":
				var chill: Callable = boss.get("chill", Callable())
				if chill.is_valid():
					chill.call(stats.time)
			"cacadora":
				_start_bleed(player, boss, stats)


func _gain(player: Dictionary, amount: float) -> void:
	var gain: Callable = player.get("gain", Callable())
	if gain.is_valid():
		gain.call(amount)
	else:
		var attr := as_dict(as_dict(player.get("H")).get("attr"))
		player.energy = minf(100.0, float(player.get("energy", 0.0)) + amount * float(attr.get("aura", 1.0)))


func _start_bleed(player: Dictionary, boss: Dictionary, stats: Dictionary) -> void:
	var game := as_dict(player.get("g"))
	var add_hazard: Callable = game.get("addHaz", Callable())
	if boss.get("bleeding", false) or not add_hazard.is_valid():
		return
	boss.bleeding = true
	var clock := {"t": 0.0, "n": 0}
	var end := func() -> void: boss.bleeding = false
	var step := func(dt: float) -> bool:
		clock.t += dt
		if clock.t < (clock.n + 1) * stats.time / stats.ticks:
			return true
		clock.n += 1
		if is_same(game.get("boss"), boss) and boss.get("hittable", false) and not game.get("over", false):
			var damage: Callable = boss.get("damage", Callable())
			if damage.is_valid():
				damage.call(stats.dmg / stats.ticks, 0, {"quiet": 1})
			var hit_point: Callable = boss.get("hitPoint", Callable())
			var sparks: Callable = as_dict(game.get("fx")).get("sparks", Callable())
			if hit_point.is_valid() and sparks.is_valid():
				sparks.call(hit_point.call(player.get("pos")), "#c0402a", 5, 4)
		if clock.n < stats.ticks:
			return true
		end.call()
		return false
	add_hazard.call({"friendly": 1, "step": step, "end": end})
