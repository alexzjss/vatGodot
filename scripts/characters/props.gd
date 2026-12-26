class_name CharacterProps
extends RefCounted

const Rig := preload("res://scripts/characters/rig.gd")
const Data := preload("res://scripts/combat/actors/tuning.gd")
const Hero := preload("res://scripts/anim/hero_poses.gd")
const SASH := Vector3(.212, .075, .045)
static var REST := Vector3(.13, -.46, -.88).normalized()

var catalog: Dictionary
var equipped: Array[StringName] = [&"", &""]
var wielding := 0
var sheath := Transform3D.IDENTITY
var fit := 0.0
var _tip := Vector3.ZERO
var _previous := Vector3.ZERO
var _sheathed := false
var _dir := REST
var _push := Vector3.ZERO


func _init(data: Variant = null) -> void:
	var source := Hero.actor_data() if data == null else Data.as_dict(data)
	catalog = source.get("props", {})


func prop(id: StringName) -> Dictionary:
	return catalog.get(id, {})


func equip(main: StringName, off: StringName = &"") -> bool:
	if (main != &"" and not catalog.has(main)) or (off != &"" and not catalog.has(off)):
		return false
	equipped = [main, off]
	wielding = 0
	return true


func wield(slot: int) -> bool:
	if slot < 0 or slot >= equipped.size() or (slot == 1 and equipped[slot] == &"") or slot == wielding:
		return false
	wielding = slot
	return true


func attachments(rig: Rig, chest_capsule: Dictionary = {}) -> Dictionary:
	if rig.bones.is_empty():
		return {}
	var active := prop(equipped[wielding])
	var result := {"hand": {"id": equipped[wielding], "transform": _in_hand(rig.weapon, active, rig.root.basis.z)}}
	var id := equipped[1 - wielding]
	var other := prop(id)
	if (id == &"" and wielding == 0) or other.get("bare", false) or (wielding == 0 and not other.get("gun", false)):
		return result
	if other.get("hip", false):
		result.hip = {"id": id, "transform": rig.world("thR") * Transform3D(Basis(Vector3.RIGHT, PI), Vector3(-.115, -.13, .01))}
	else:
		var firearm := wielding == 0
		var hold: Dictionary = other.get("hold", {})
		var mid: float = (hold.get("lo", 0.0) + hold.get("hi", 0.0)) * .5
		var rotation := Basis(Vector3.BACK, -.62 if firearm else PI - .62) * Basis(Vector3.UP, PI if firearm else PI / 2.0)
		var chest: Vector3 = rig.joints.chest
		var at: Vector3 = chest_capsule.get("a", chest)
		at = Vector3(0, at.y - .06, at.z - float(chest_capsule.get("r", 0.0)) - (.088 if firearm else .062)) - chest
		result.back = {"id": id, "transform": rig.world("chest") * Transform3D(rotation, at - rotation.y * mid)}
	return result


static func _in_hand(hand: Transform3D, item: Dictionary, forward: Vector3) -> Transform3D:
	if not item.get("gun", false):
		return hand
	var y := hand.basis.y.normalized()
	var z := (Vector3.DOWN + y * y.y).normalized()
	if item.get("hip", false):
		z = -y
		y = (forward - z * forward.dot(z)).normalized()
	if z.length_squared() < .0001 or y.length_squared() < .0001:
		return hand
	return Transform3D(Basis(y.cross(z), y, z) * Basis.from_scale(hand.basis.get_scale()), hand.origin)


func accessory(rig: Rig, id: StringName, side: String = "L") -> Dictionary:
	if rig.bones.is_empty() or not catalog.has(id) or side not in ["L", "R"]:
		return {}
	var hip := rig.world("hips").origin
	var forward := rig.root.basis.z.normalized()
	match id:
		&"spool":
			var lateral := rig.world("thL").origin - hip
			lateral.y = 0
			var x := (lateral.normalized() * .75 + forward).normalized()
			return {"transform": Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), hip + x * .175 - Vector3.UP * .01)}
		&"shield", &"buckler":
			if wielding == 1:
				return {}
			var arm := rig.world("foL").origin
			var hand := rig.world("haL").origin
			var axis := (hand - arm).normalized()
			var mid := arm.lerp(hand, .55)
			var out := mid - rig.world("chest").origin
			out.y = 0.0
			out = out.normalized() + forward * .9
			out = (out - axis * out.dot(axis)).normalized()
			if out == Vector3.ZERO:
				return {}
			return {"transform": Transform3D(Basis(Quaternion(Vector3.BACK, out)), mid + out * .085)}
		&"ironshaft", &"ironfoot":
			var ankle := rig.world("ft" + side).origin
			var toes := rig.world("to" + side).origin - ankle
			var up := (rig.world("sh" + side).origin - ankle).normalized()
			if id == &"ironfoot":
				var ahead := Vector3(toes.x, 0, toes.z)
				var pitch := atan2(toes.y, ahead.length()) + .5
				ahead = ahead.normalized() if ahead != Vector3.ZERO else forward
				toes = ahead * cos(pitch) + Vector3.UP * sin(pitch)
				up = (Vector3.UP - toes * toes.y).normalized()
			return {"transform": Transform3D(Rig.frame(up, toes if toes != Vector3.ZERO else forward), ankle)}
	return {}


func handle(rig: Rig, config: Dictionary) -> Vector3:
	var hips: Transform3D = rig.bones.get("hips", Transform3D.IDENTITY)
	var at := hips * SASH + hips.basis * _dir * (float(config.get("y0", 0.0)) + .075 - float(config.get("belt", 0.0))) + _push
	return rig.root * at


func solve_sheath(rig: Rig, config: Dictionary, dt: float, armed: bool, capsules: Array = []) -> Transform3D:
	if rig.bones.is_empty() or not config.has_all(["y0", "y1", "belt"]):
		return sheath
	var hips: Transform3D = rig.bones.hips
	var belt: float = config.belt
	var length: float = config.y1 - belt
	var direction := hips.basis * REST
	direction.y = lerpf(direction.y, REST.y, .55)
	direction = direction.normalized()
	var live := dt > 0.0 and _sheathed
	_push *= exp(-12.0 * dt) if live else 0.0
	var sash := hips * SASH + _push
	var target := rig.root * (sash + direction * length)
	if not live or target.distance_to(_tip) > 1.6 * rig.model_scale:
		_tip = target
		_previous = target
	else:
		var speed := ((_tip - _previous) * exp(-7.0 * dt)).limit_length(.14)
		_previous = _tip
		_tip += speed + (target - _tip) * minf(.6, 190.0 * dt * dt)
	var d := (rig.root.affine_inverse() * _tip - sash).normalized()
	var angle := direction.angle_to(d)
	if angle > .95:
		d = direction.slerp(d, .95 / angle)
	var local := rig.root.affine_inverse() * rig.weapon
	var blade := local.basis.y.normalized()
	var mouth := sash + direction * (float(config.y0) - belt)
	var weapon_mouth := local.origin + blade * float(config.y0)
	var desired := smoothstep(0, 1, (.30 - weapon_mouth.distance_to(mouth)) / .10) * clampf((blade.dot(direction) - .35) / .25, 0, 1) if armed else 0.0
	fit = fit + clampf(desired - fit, -24.0 * dt, 9.0 * dt) if live else desired
	if fit > .001:
		sash = sash.lerp(local.origin + blade * belt, fit)
		d = d.lerp(blade, fit).normalized()
	for i in range(7):
		var changed := false
		if fit < .85:
			for c: Dictionary in capsules:
				var near := _closest(sash + d * (float(config.y0) - belt), sash + d * length, c.a, c.b)
				var penetration := float(config.get("r", 0.0)) + float(c.r) + .004 - float(near.distance)
				if penetration > .001:
					var lever := lerpf(config.y0, config.y1, near.t) - belt
					var response := _shove(sash, d, near.normal, penetration, lever)
					sash = response.sash
					d = response.dir
					changed = true
		var bottom := sash + d * length
		if bottom.y < .05 and d.y < 0.0:
			var response := _shove(sash, d, Vector3.UP, .05 - bottom.y, length)
			sash = response.sash
			d = response.dir
			changed = true
		if not changed:
			break
	_tip = rig.root * (sash + d * length)
	if not live:
		_previous = _tip
	_sheathed = true
	_dir = hips.basis.inverse() * d
	var edge := (Vector3.UP - d * d.y).normalized().lerp(local.basis.z.normalized(), fit)
	sheath = rig.root * Transform3D(Rig.frame(d, edge), sash - d * belt)
	return sheath


func _shove(sash: Vector3, direction: Vector3, normal: Vector3, deep: float, lever: float) -> Dictionary:
	var k := 1.0 + lever * lever * 14.0
	if _push.length() < .07:
		var offset := normal * deep / k
		_push += offset
		sash += offset
	if absf(lever) > .05:
		direction = (direction + (normal - direction * normal.dot(direction)) * clampf(deep * lever * 14.0 / k, -.5, .5)).normalized()
	return {"sash": sash, "dir": direction}


static func _closest(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> Dictionary:
	var u := b - a
	var v := d - c
	var r := a - c
	var uu := u.length_squared()
	var vv := v.length_squared()
	var uv := u.dot(v)
	var denom := uu * vv - uv * uv
	var s := clampf((uv * v.dot(r) - u.dot(r) * vv) / denom, 0, 1) if denom > .000001 else 0.0
	var t := (uv * s + v.dot(r)) / vv if vv > .000001 else 0.0
	t = clampf(t, 0, 1)
	if uu > .000001:
		s = clampf((uv * t - u.dot(r)) / uu, 0, 1)
	var between := a + u * s - (c + v * t)
	return {"distance": between.length(), "normal": between.normalized() if between != Vector3.ZERO else Vector3.UP, "t": s}
