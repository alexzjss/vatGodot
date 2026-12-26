class_name HeroPoses
extends RefCounted

const P := preload("res://scripts/anim/pose.gd")
const Data := preload("res://scripts/combat/actors/tuning.gd")
const FORMA := {"dourada": {"look": 1.35, "burst": 3.0, "held": 3.85, "end": 5.3},
	"prateada": {"look": 1.6, "burst": 3.2, "held": 4.0, "end": 5.5}}
const HERO := {
	"shinkai": {"moves": "katana", "poses": ["charge", "forma", "finale"]},
	"thomas": {"moves": "hatchet", "poses": ["charge", "finale"]},
	"mikhail": {"moves": "sword", "poses": ["charge", "forma", "finale"]},
	"kaizerluz": {"moves": "katana", "poses": []},
}
const HERO_STYLE := {
	"thomas": {"freq": 2.05, "stride": .42, "lean": 12, "gait": "sprint"},
	"mikhail": {"freq": 2.15, "stride": .46, "lean": 24, "gait": "shinobi"},
	"shinkai": {"freq": 2.3, "stride": .42, "lean": 20, "gait": "dart"},
}
const AT := {"l1": .15, "l2": .14, "l3": .152, "l4": .195, "heavy": .4, "delay": .34,
	"riposte": .14, "skill": .30, "brk": .3, "launch": .26, "sweep": .27, "blast": .42, "retreat": .18}
const REST := {"l1": .37, "l2": .36, "l3": .39, "l4": .45, "heavy": .46, "delay": .5,
	"skill": .6, "brk": .44, "launch": .5, "sweep": .53, "blast": .6, "retreat": .42}

var _heroes: Dictionary
static var _asset_data: Dictionary


static func actor_data() -> Dictionary:
	if _asset_data.is_empty():
		_asset_data = Data.read_data("data/actors.json")
	return _asset_data


func _init(data: Variant = null) -> void:
	var source := actor_data() if data == null else Data.as_dict(data)
	_heroes = source.get("heroes", {})


func _entry(id: StringName, moves: StringName) -> Dictionary:
	var styles: Dictionary = _heroes.get(id, {})
	var hero: Dictionary = HERO.get(id, {})
	return styles.get(moves if moves != &"" else hero.get("moves", ""), {})


func stance(id: StringName, moves: StringName = &"") -> Dictionary:
	return P.clone_pose(_entry(id, moves).get("stance", P.NEUTRAL))


func clips(id: StringName, moves: StringName = &"") -> Dictionary:
	return _entry(id, moves).get("clips", {})


func locomotion_style(id: StringName, moves: StringName = &"") -> Dictionary:
	return _entry(id, moves).get("style", HERO_STYLE.get(id, {}))


func hero_poses(id: StringName, moves: StringName = &"") -> Dictionary:
	if not HERO.has(id):
		return {}
	var base := stance(id, moves)
	var all := clips(id, moves)
	var result := {"hang": hang(base)}
	for name in HERO[id].poses:
		if all.has(name):
			result[name] = all[name]
	return result


func hero_strikes(id: StringName, moves: StringName = &"") -> Dictionary:
	var entry := _entry(id, moves)
	var result := {}
	for key in entry.get("strikes", []):
		if entry.clips.has(key):
			result[key] = entry.clips[key]
	return result


static func hang(pose: Dictionary) -> Dictionary:
	return P.hang(pose)


static func key(t: float, pose: Dictionary, easing: String = "io") -> Dictionary:
	var result := pose.duplicate()
	result["t"] = t
	result["ease"] = easing
	return result


static func turns(pose: Dictionary) -> Dictionary:
	return {"sp": 360.0 * floorf(float(pose.get("sp", 0)) / 360.0 + .5),
		"flip": 360.0 * floorf(float(pose.get("flip", 0)) / 360.0 + .5)}


static func turned(pose: Dictionary, offset: Dictionary) -> Dictionary:
	var result := pose.duplicate()
	for axis in ["sp", "flip"]:
		if result.has(axis):
			result[axis] += offset.get(axis, 0)
	return result


static func strike(base: Dictionary, name: String, f: Dictionary) -> Dictionary:
	if not REST.has(name):
		return {}
	var hit: float = AT[name]
	var rest: float = REST[name]
	var deep := hit - (.09 if hit > .24 else .065)
	var thrust := bool(f.get("thrust", false)) or f.get("limb") != null
	var keys := [key(0, f.load)]
	if name == "heavy":
		keys.append(key(.24, f.load))
	keys.append(key(deep, f.get("deep", f.load)))
	keys.append(key(hit, f.hit, f.get("ease", "out" if thrust else "lin")))
	if f.has("follow"):
		keys.append(key(hit + .05, f.follow, "out"))
	var settle: Dictionary = f.get("settle", {})
	keys.append(key(hit + rest * .46, settle))
	var final := base.duplicate()
	final.merge(turns({"sp": settle.get("sp", f.hit.get("sp", 0)), "flip": settle.get("flip", f.hit.get("flip", 0))}), true)
	keys.append(key(hit + rest, final))
	return P.clip(base, keys, {"trail": [deep, hit + .08], "limb": f.get("limb"), "thrust": thrust, "blend": .06})


static func combo(base: Dictionary, list: Array, rest: float, options: Dictionary = {}) -> Dictionary:
	if list.is_empty():
		return {}
	var keys := []
	var limbs := []
	var end := -1.0
	var last := {}
	var thrust := true
	for row: Array in list:
		var f: Dictionary = row[0]
		var t: float = row[1]
		var wind: float = row[2] if row.size() > 2 else .2
		var over: Dictionary = row[3] if row.size() > 3 else {}
		var by := turns(last)
		var load := turned(f.load, by)
		var hit := turned(f.hit, by)
		var follow := turned(f.follow, by) if f.has("follow") else hit
		for axis in ["sp", "flip"]:
			last[axis] = follow.get(axis, hit.get(axis, load.get(axis, last.get(axis, 0))))
		var a := maxf(end + .02, t - wind)
		var d := maxf(a + .02, t - .06)
		keys.append(key(a, load.merged(over, true)))
		if d < t - .02:
			keys.append(key(d, (turned(f.deep, by) if f.has("deep") else load).merged(over, true)))
		keys.append(key(t, hit.merged(over, true), "lin"))
		end = t + .05
		keys.append(key(end, follow.merged(over, true), "out"))
		limbs.append([t + .07, f.get("limb")])
		thrust = thrust and (bool(f.get("thrust", false)) or f.get("limb") != null)
	var hit_time: float = list.back()[1]
	if list[0][1] > .01 and keys[0].t > 0:
		keys.push_front(key(0, list[0][0].load))
	keys.append(key(hit_time + rest * .5, {}))
	keys.append(key(hit_time + rest, base.merged(turns(last), true)))
	return P.clip(base, keys, {"trail": [maxf(0, list[0][1] - .07), hit_time + .1], "limb": limbs, "thrust": thrust}.merged(options, true))


static func riposte(base: Dictionary, a: Dictionary, b: Dictionary) -> Dictionary:
	return combo(base, [[a, .14, .14], [b, .44, .2]], .41)


static func execution(base: Dictionary, a: Dictionary, b: Dictionary, last: Dictionary) -> Dictionary:
	var up := {"y": .5, "LF": [.14, .16, .1, 0, 30], "RF": [-.14, .1, -.2, 0, 50], "h": [0, .92, 0]}
	var result := combo(base, [[a, .185, .185], [b, .345, .1]], .2)
	var pose: Dictionary = last.hit.merged(last.get("follow", {}), true)
	var tail := P.clip(base, [
		key(.52, last.load.merged(up, true)), key(.735, last.get("deep", last.load).merged(up, true).merged({"y": .62}, true)),
		key(.8, pose.merged({"h": [0, .6, .2], "y": 0, "LF": [.18, 0, -.36, 20, 40], "RF": [-.18, 0, .48, -8, 0]}, true), "snap"),
		key(1.15, {}), key(1.4, base.merged(turns(pose), true)),
	], {"thrust": result.thrust})
	result.K = result.K.filter(func(k: Dictionary) -> bool: return k.t < .41) + tail.K
	return result.merged({"dur": 1.4, "trail": [.1, .95], "limb": [[.26, a.get("limb")], [.42, b.get("limb")], [9, last.get("limb")]]}, true)


static func build(base: Dictionary, drawings: Dictionary) -> Dictionary:
	var result := {"drawings": drawings}
	for name in ["l1", "l2", "l3", "l4", "heavy", "brk", "launch", "sweep", "blast", "retreat", "skill"]:
		if drawings.has(name):
			result[name] = strike(base, name, drawings[name])
	if drawings.has("riposte"):
		result.riposte = riposte(base, drawings.riposte[0], drawings.riposte[1])
	if drawings.has("exec"):
		result.exec = execution(base, drawings.exec[0], drawings.exec[1], drawings.exec[2])
	if drawings.has("parry"):
		var p: Array = drawings.parry
		var limb: Variant = p[3] if p.size() > 3 else null
		result.parry = P.clip(base, [key(0, p[0]), key(.05, p[1], "out"), key(.2, {}), key(.34, base)], {"blend": .03, "limb": limb})
		result.parryHit = P.clip(base, [key(0, p[1]), key(.06, p[2], "snap"), key(.18, {}), key(.36, base)], {"blend": .02, "trail": [0, .12], "limb": limb})
	return result


static func keys(list: Array, from: float = 0.0) -> Array:
	var result := []
	var end := from
	for row: Array in list:
		var f: Dictionary = row[0]
		var t: float = row[1]
		var a := maxf(end + .02, t - (row[2] if row.size() > 2 else .34))
		var b := maxf(a + .015, t - .085)
		if b - a > .03:
			result.append(key(a + (b - a) * .62, f.load))
		result.append(key(b, f.get("deep", f.load)))
		result.append(key(t, f.hit, f.get("ease", "lin")))
		if f.has("follow"):
			result.append(key(t + .055, f.follow, "out"))
			end = t + .075
		else:
			result.append(key(t + .07, f.hit))
			end = t + .07
	return result


static func string(base: Dictionary, list: Array, rest: float = .8, options: Dictionary = {}) -> Dictionary:
	if list.is_empty():
		return {}
	var f: Dictionary = list.back()[0]
	var t: float = list.back()[1]
	var last: Dictionary = f.get("rest", f.get("follow", f.hit))
	var tail := []
	if options.has("close"):
		for row: Array in options.close:
			tail.append(key(t + row[0], row[1], row[2] if row.size() > 2 else "io"))
	else:
		tail.append(key(t + rest * .45, last))
	var settings := {"blend": .09}.merged(options, true)
	settings.erase("close")
	return P.clip(base, [key(0, {})] + keys(list) + [key(t + .16, last)] + tail + [key(t + rest, base)], settings)
