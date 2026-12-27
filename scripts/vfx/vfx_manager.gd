class_name VfxManager
extends Node3D

const MAX_EFFECTS := 32
const LIMBS := [&"haR", &"haL", &"ftR", &"ftL"]

class Fighter:
	var trail: VfxTrail
	var weapon: Node3D
	var blade: Vector2
	var rig: Skeleton3D
	var joints: Dictionary = {}
	var points: Dictionary = {}
	var speeds: Dictionary = {}
	var limb := &""
	var stroke := &""

var power := VfxPower.new()
var mood: MoodController
var _effect_serial := 0
var _applied_darken := 0.0
var _fighters: Dictionary = {}
var _effects: Array[VfxReal.Effect] = []


func register_fighter(id: StringName, model: Node3D, blade := {}) -> VfxTrail:
	if _fighters.has(id):
		return _fighters[id].trail
	var fighter := Fighter.new()
	fighter.trail = VfxTrail.new()
	fighter.trail.name = "Trail_" + str(id)
	add_child(fighter.trail)
	fighter.weapon = model.find_child("weapon", true, false) as Node3D
	fighter.blade = Vector2(float(blade.get("y0", 0.0)), float(blade.get("y1", 0.0)))
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		fighter.rig = skeletons[0] as Skeleton3D
	if fighter.rig != null:
		for limb in LIMBS:
			var bone := fighter.rig.find_bone(limb)
			if bone >= 0:
				fighter.joints[limb] = bone
	_fighters[id] = fighter
	return fighter.trail


func sample_fighter(id: StringName, stroke: StringName, painted: bool, eye: Vector3, delta: float) -> void:
	var fighter := _fighters.get(id) as Fighter
	if fighter == null or delta <= 0.0:
		return
	var active := not stroke.is_empty()
	var tint := Color("#83d3ff") if id == &"shinkai" else Color("#ff4f86")
	if fighter.weapon != null and fighter.blade.y > fighter.blade.x:
		_set_stroke(fighter, stroke, painted, tint)
		if active:
			fighter.trail.sample(fighter.weapon.to_global(Vector3.UP * fighter.blade.x),
				fighter.weapon.to_global(Vector3.UP * fighter.blade.y))
		return
	if fighter.rig == null or fighter.joints.is_empty():
		return
	var best := &""
	var previous := Vector3.ZERO
	var offset := Vector3.ZERO
	for limb: StringName in fighter.joints:
		var point := fighter.rig.get_bone_global_pose(fighter.joints[limb]).origin
		var old: Vector3 = fighter.points.get(limb, point)
		fighter.points[limb] = point
		fighter.speeds[limb] = float(fighter.speeds.get(limb, 0.0)) * 0.8 + minf(0.6, point.distance_to(old))
		if best.is_empty() or fighter.speeds[limb] > fighter.speeds[best]:
			best = limb
		if limb == fighter.limb:
			previous = fighter.rig.to_global(old)
			offset = fighter.rig.to_global(point) - previous
	if not active or stroke != fighter.stroke:
		fighter.limb = best
		_set_stroke(fighter, stroke, painted, tint)
		return
	if fighter.speeds[best] > fighter.speeds[fighter.limb] * 1.4:
		fighter.trail.end()
		fighter.stroke = &""
		fighter.limb = best
		_set_stroke(fighter, stroke, painted, tint)
		return
	var at := previous + offset
	var side := offset.cross(eye - at)
	if offset.length_squared() > 0.000056 and offset.length_squared() < 2.56 and side.length_squared() > 0.00000001:
		side = side.normalized() * (0.24 if fighter.limb.begins_with("ft") else 0.18)
		fighter.trail.sample(at - side, at + side)


func _set_stroke(fighter: Fighter, stroke: StringName, painted: bool, tint: Color) -> void:
	if fighter.stroke == stroke:
		return
	fighter.stroke = stroke
	if stroke.is_empty():
		fighter.trail.end()
	else:
		fighter.trail.begin(painted, tint, tint.darkened(0.74), tint.lerp(Color.WHITE, 0.81))


func play(kind: StringName, origin: Vector3, target: Vector3, options := {}) -> VfxReal.Effect:
	if not origin.is_finite() or not target.is_finite():
		return null
	var config := options.duplicate()
	config["target"] = target - origin
	config["seed"] = options.get("seed", _effect_serial)
	var effect := power.create(kind, config)
	if effect == null:
		return null
	_effect_serial += 1
	if _effects.size() == MAX_EFFECTS:
		_remove(_effects.pop_front())
	effect.name = "Effect_%s_%d" % [kind, _effect_serial]
	add_child(effect)
	effect.global_position = origin
	_effects.append(effect)
	if kind in [&"gust", &"shockwave", &"blast", &"storm"]:
		power.push_gust(origin, float(options.get("gust", 0.65)))
	_update_darken()
	return effect


func feedback(kind: StringName, origin: Vector3, target: Vector3) -> void:
	if kind in [&"light_hit", &"heavy_hit", &"hurt", &"perfect", &"guard", &"break"]:
		play(kind, origin, target)


func step(delta: float) -> void:
	power.step(delta)
	for fighter: Fighter in _fighters.values():
		fighter.trail.step(delta)
	for i in range(_effects.size() - 1, -1, -1):
		var effect := _effects[i]
		if not effect.step(delta, power.blow(effect.global_position)):
			_effects.remove_at(i)
			_remove(effect)
	_update_darken()


func clear() -> void:
	for fighter: Fighter in _fighters.values():
		fighter.trail.clear()
		fighter.stroke = &""
		fighter.points.clear()
		fighter.speeds.clear()
	for effect in _effects:
		_remove(effect)
	_effects.clear()
	power.gust_strength = 0.0
	_update_darken()


func _update_darken() -> void:
	var amount := 0.0
	for effect in _effects:
		var remaining := 1.0 - effect.age / effect.duration
		amount = maxf(amount, effect.darken * smoothstep(0.0, 0.28, remaining))
	if is_instance_valid(mood) and not is_equal_approx(amount, _applied_darken):
		mood.set_special_darken(amount)
	_applied_darken = amount


func _exit_tree() -> void:
	if is_instance_valid(mood) and not is_zero_approx(_applied_darken):
		mood.set_special_darken(0.0)


func _remove(effect: VfxReal.Effect) -> void:
	remove_child(effect)
	effect.queue_free()
