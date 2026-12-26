class_name CharacterRig
extends RefCounted

const Pose := preload("res://scripts/anim/pose.gd")
const BONES := [
	"hips", "spine", "mid", "chest", "neck", "head",
	"clavL", "upL", "utL", "foL", "fwL", "haL", "thL", "shL", "ftL", "toL",
	"f00L", "f01L", "f02L", "f10L", "f11L", "f12L", "f20L", "f21L", "f22L", "f30L", "f31L", "f32L", "f40L", "f41L", "f42L",
	"clavR", "upR", "utR", "foR", "fwR", "haR", "thR", "shR", "ftR", "toR",
	"f00R", "f01R", "f02R", "f10R", "f11R", "f12R", "f20R", "f21R", "f22R", "f30R", "f31R", "f32R", "f40R", "f41R", "f42R",
]
const JOINT := {"elbow": 146, "knee": 148, "pronation": 82, "wristUp": 22, "wristDown": 42,
	"gripOpen": 40, "gripClose": 12, "gripTurn": 72, "gripBack": 8, "neckYaw": 74, "neckPitch": 48,
	"neckRoll": 34, "footTwist": 38, "footBend": 54, "speed": 2400, "roll": 24,
	"hipFlex": 130, "hipExt": 50, "hipOut": 95, "hipIn": 45}

static var PARENT := _parents()
static var BI := _indices()

var joints: Dictionary
var bones: Dictionary = {}
var weapon := Transform3D.IDENTITY
var model_scale := 1.0
var lift := 0.0
var root := Transform3D.IDENTITY
var _poles: Dictionary = {}


func _init(rest: Dictionary = {}, size: float = 1.0, leg_lift: float = 0.0) -> void:
	joints = rest.duplicate()
	model_scale = size
	lift = leg_lift
	for key in joints:
		if joints[key] is Array:
			joints[key] = Pose.vec(joints[key])


static func _parents() -> Dictionary:
	var parents := {"hips": null, "spine": "hips", "mid": "spine", "chest": "mid", "neck": "chest", "head": "neck"}
	for side in ["L", "R"]:
		var chain := {"clav": "chest", "up": "clav", "ut": "up", "fo": "up", "fw": "fo", "ha": "fo",
			"th": "hips", "sh": "th", "ft": "sh", "to": "ft"}
		for key in chain:
			parents[key + side] = chain[key] if chain[key] in ["hips", "chest"] else chain[key] + side
		for f in range(5):
			for j in range(3):
				parents["f%d%d%s" % [f, j, side]] = "f%d%d%s" % [f, j - 1, side] if j > 0 else "ha" + side
	return parents


static func _indices() -> Dictionary:
	var result := {}
	for i in range(BONES.size()):
		result[BONES[i]] = i
	return result


static func lift_y(y: float, amount: float) -> float:
	return y * (.92 + amount) / .92 if y < .92 else y + amount


static func strain(upper: Vector3, fore: Vector3, side: float) -> float:
	var u := upper.normalized()
	var f := fore.normalized()
	var dot := clampf(u.dot(f), -1, 1)
	var bend := minf(1, sqrt(1.0 - dot * dot) / .5)
	var rest := Quaternion(Vector3.DOWN, u) * Vector3.BACK
	var lateral := u.cross(rest) * -side
	var azimuth := atan2(f.dot(lateral), f.dot(rest))
	var up := clampf((u.y + .9) / .9, 0, 1)
	var free := clampf((u.y - .15) / .45, 0, 1) * 1.6
	return (maxf(0, azimuth - 1.05 - .55 * up - free) + maxf(0, -azimuth - 1.65 - free)) * bend + maxf(0, -u.z - .82) * 2.2 + maxf(0, -u.x * side - .55) * 1.5


static func frame(axis: Vector3, hint: Vector3) -> Basis:
	var y := axis.normalized() if axis.length_squared() > .000001 else Vector3.UP
	var x := y.cross(hint)
	if x.length_squared() < .000001:
		x = y.cross(Vector3.UP if absf(y.y) < .9 else Vector3.RIGHT)
	x = x.normalized()
	return Basis(x, y, x.cross(y))


static func two_bone(origin: Vector3, target: Vector3, pole: Vector3, a: float, b: float, arm: bool = true, hang: float = 0.0) -> Dictionary:
	if a <= 0.0 or b <= 0.0:
		return {}
	var delta := target - origin
	var normal := delta.normalized() if delta.length_squared() > .0000001 else Vector3.DOWN
	var length := delta.length()
	var limit: float = JOINT.elbow if arm else JOINT.knee
	var soft := (a + b) * (.035 * (1.0 - .94 * hang) if arm else .012)
	var start := a + b - soft
	if length > start:
		length = start + soft * (1.0 - exp(-(length - start) / soft))
	var least := sqrt(a * a + b * b + 2.0 * a * b * cos(deg_to_rad(limit)))
	length = clampf(length, least, (a + b) * .9995)
	var plane := pole - normal * pole.dot(normal)
	if plane.length_squared() < .00001:
		var fallback := Vector3.BACK if absf(normal.z) < .9 else Vector3.RIGHT
		plane = fallback - normal * fallback.dot(normal)
	plane = plane.normalized()
	var ca := clampf((a * a + length * length - b * b) / (2.0 * a * length), -1, 1)
	var middle := origin + normal * (a * ca) + plane * (a * sqrt(1.0 - ca * ca))
	return {"middle": middle, "end": origin + normal * length, "plane": plane}


static func grip(forearm: Vector3, reference: Vector3, weapon_dir: Vector3, edge: Vector3, free_hint: Vector3, hold: float) -> Dictionary:
	var f := forearm.normalized()
	var m := (reference - f * reference.dot(f)).normalized()
	if m.length_squared() < .000001:
		m = frame(f, Vector3.BACK).z
	var x := f.cross(m)
	var w := weapon_dir.normalized()
	var free := atan2(free_hint.dot(x), free_hint.dot(m))
	var max_free := deg_to_rad(JOINT.pronation)
	free = clampf(free, -max_free, max_free) * (1.0 - smoothstep(1.9, 3.0, absf(free)))
	var turn := free
	var pitch := 0.0
	var back := -sin(deg_to_rad(JOINT.gripBack))
	if hold > .01:
		var c := clampf(w.dot(f), -1, 1)
		if c < back:
			var side := w - f * c
			side = side.normalized() if side.length_squared() >= .0001 else m
			w = w.lerp(side * sqrt(1.0 - back * back) + f * back, hold).normalized()
			c = clampf(w.dot(f), -1, 1)
		var around := w - (edge - w * edge.dot(w)) * c * .25
		var most := deg_to_rad(JOINT.gripTurn)
		turn = lerpf(free, clampf(atan2(around.dot(x), around.dot(m)), -most, most), hold)
		pitch = asin(c) * hold
	var open := clampf(pitch * .5, -deg_to_rad(JOINT.gripClose), deg_to_rad(JOINT.gripOpen))
	var bend := clampf(pitch - open, -deg_to_rad(JOINT.wristUp), deg_to_rad(JOINT.wristDown))
	var hand_side := m * cos(turn) + x * sin(turn)
	var hand_y := f * cos(bend) - hand_side * sin(bend)
	var hand_z := hand_side * cos(bend) + f * sin(bend)
	if hold > .01:
		var rolled := hand_side * cos(bend + open) + f * sin(bend + open)
		var angle := rolled.angle_to(w)
		var most := deg_to_rad(JOINT.roll)
		if angle > most:
			rolled = rolled.slerp(w, 1.0 - most / angle)
		w = w.lerp(rolled, hold).normalized()
		if hold >= 1.0 and w.dot(f) < back:
			w = (w - f * w.dot(f)).normalized() * sqrt(1.0 - back * back) + f * back
	return {"basis": frame(hand_y, hand_z), "dir": w, "turn": turn, "bend": bend}


static func _euler(v: Vector3) -> Basis:
	return Basis.from_euler(v * (PI / 180.0), EULER_ORDER_YXZ)


func _offset(key: String, parent: String) -> Vector3:
	return Vector3(joints[key]) - Vector3(joints[parent])


func _follow(key: String, parent: String, rotation: Basis) -> void:
	var from: Transform3D = bones[parent]
	bones[key] = Transform3D(rotation, from * _offset(key, parent))


func _limb(a: String, b: String, c: String, origin: Vector3, target: Vector3, pole: Vector3, arm: bool, hang: float, dt: float) -> void:
	var direction := (target - origin).normalized()
	var was: Vector3 = _poles.get(a, Vector3.ZERO)
	var wanted := (pole - direction * pole.dot(direction)).normalized()
	if wanted == Vector3.ZERO:
		wanted = was
	if was != Vector3.ZERO and dt > 0.0:
		wanted = wanted.lerp(was, exp(-(14.0 if wanted.dot(was) < .2 else 30.0) * dt))
	var ab := _offset(b, a)
	var bc := _offset(c, b)
	var solved := two_bone(origin, target, wanted, ab.length(), bc.length(), arm, hang)
	if solved.is_empty():
		return
	var middle: Vector3 = solved.middle
	var end: Vector3 = solved.end
	var plane: Vector3 = solved.plane
	_poles[a] = plane
	var rest_hint := Vector3.FORWARD if arm else Vector3.BACK
	bones[a] = Transform3D(frame(middle - origin, plane) * frame(ab, rest_hint).inverse(), origin)
	var basis := frame(end - middle, plane) * frame(bc, rest_hint).inverse()
	bones[b] = Transform3D(basis, middle)
	bones[c] = Transform3D(basis, end)


func solve(input: Dictionary, position: Vector3 = Vector3.ZERO, yaw: float = 0.0, dt: float = 0.0) -> Dictionary:
	bones.clear()
	for key in BONES:
		if not joints.has(key):
			return {}
	for side in ["L", "R"]:
		for pair: Array in [["th", "sh"], ["sh", "ft"], ["up", "fo"], ["fo", "ha"]]:
			if _offset(pair[1] + side, pair[0] + side).length_squared() <= .0000001:
				return {}
	var p := Pose.clone_pose(input)
	var h := Pose.vec(p.h)
	var raise := lift * clampf(h.y / .8, 0, 1)
	h.y += raise
	bones.hips = Transform3D(_euler(Pose.vec(p.hr)), h)
	var spine := _euler(Pose.vec(p.s) / 3.0)
	for key in ["spine", "mid", "chest"]:
		var parent: String = PARENT[key]
		_follow(key, parent, bones[parent].basis * spine)
	var chest: Basis = bones.chest.basis
	var head := chest.get_rotation_quaternion().slerp(_euler(Pose.vec(p.hd)).get_rotation_quaternion(), .85)
	var local := (chest.inverse() * Basis(head)).get_euler(EULER_ORDER_YXZ)
	var limits := Vector3(JOINT.neckPitch, JOINT.neckYaw, JOINT.neckRoll) * (PI / 180.0)
	head = (chest * Basis.from_euler(local.clamp(-limits, limits), EULER_ORDER_YXZ)).get_rotation_quaternion()
	_follow("neck", "chest", Basis(chest.get_rotation_quaternion().slerp(head, .5)))
	_follow("head", "neck", Basis(head))
	var hang := clampf(p.hang, 0, 1)
	var wd := Pose.vec(p.w).normalized()
	if hang > 0.0:
		var relaxed := Vector3(-.07, .99, .10) if p.pole > .5 else Vector3(-.16, -.8, .56)
		wd = wd.lerp(relaxed.normalized(), hang).normalized()
	for side in ["R", "L"]:
		var sg := 1.0 if side == "L" else -1.0
		var foot: Array = p[side + "F"]
		var foot_yaw: float = foot[3] if foot.size() > 3 else 0.0
		var tip: float = foot[4] if foot.size() > 4 else 0.0
		var foot_basis := _euler(Vector3(tip, foot_yaw, 0))
		var ankle := Pose.vec(foot) + foot_basis * Vector3(0, joints["ft" + side].y, -.055)
		ankle.y = maxf(ankle.y, .06)
		var knee := Vector3(sin(deg_to_rad(foot_yaw)) + sg * .12 * (1.0 - float(p.kn)), .12, cos(deg_to_rad(foot_yaw)))
		var hip: Vector3 = bones.hips * _offset("th" + side, "hips")
		_limb("th" + side, "sh" + side, "ft" + side, hip, ankle, knee, false, 0, dt)
		var foot_xform: Transform3D = bones["ft" + side]
		var lleg := _offset("sh" + side, "th" + side).normalized()
		foot_xform.basis *= _cone((foot_xform.basis.inverse() * foot_basis).get_rotation_quaternion(), lleg, JOINT.footTwist, JOINT.footBend)
		bones["ft" + side] = foot_xform
		if foot[1] >= .06 or p.y > .02:
			_hip_limit(side, sg)
		_follow("to" + side, "ft" + side, bones["ft" + side].basis * _euler(Vector3(-46.0 * clampf(tip / 60.0, 0, 1), 0, 0)))
		_follow("clav" + side, "chest", chest)
		var shoulder: Vector3 = bones.chest * _offset("up" + side, "chest")
		var target := Pose.vec(p[side]) + Vector3.UP * raise
		var pole := Pose.vec(p[side + "p"])
		var upper := _offset("fo" + side, "up" + side).length()
		var lower := _offset("ha" + side, "fo" + side).length()
		var am := clampf(p.am, 0, 1) if p.two < .5 else 0.0
		if am > 0.0:
			var i := 0 if side == "L" else 2
			var a := deg_to_rad(p.sw[i])
			var b := a + deg_to_rad(p.sw[i + 1])
			target = target.lerp(shoulder + Vector3(sg * .13, -cos(a), sin(a)).normalized() * upper + Vector3(sg * .08, -cos(b), sin(b)).normalized() * lower, am)
			pole = pole.lerp(Vector3(sg * .1, -.3, -1).normalized(), am)
			if side == "R" and p.carry > 0.0:
				var along := Vector3(0, -cos(b), sin(b))
				var across := Vector3(0, sin(b), cos(b))
				var carry := Vector3(-.12, .9, .42) if p.pole > .5 else along * cos(deg_to_rad(40)) + across * sin(deg_to_rad(40)) + Vector3(-.24, 0, 0)
				wd = wd.lerp(carry.normalized(), am * clampf(p.carry, 0, 1)).normalized()
		if hang > 0.0:
			target = target.lerp(shoulder + Vector3(sg * .17, -1, .03).normalized() * (upper + lower) * .999, hang)
			pole = pole.lerp(Vector3(sg * .35, -.1, -1), hang)
		if side == "L" and p.two > .01:
			var hand: Vector3 = bones.haR.origin
			target = target.lerp(hand + wd * float(p.grip), clampf(p.two, 0, 1))
		_limb("up" + side, "fo" + side, "ha" + side, shoulder, target, pole, true, hang, dt)
		var fore: Transform3D = bones["fo" + side]
		var hand: Transform3D = bones["ha" + side]
		var axis := (hand.origin - fore.origin).normalized()
		var result := grip(axis, fore.basis.z, wd, Pose.vec(p.e), Pose.vec(p[side + "g"]), clampf(p.arm if side == "R" else p.two, 0, 1))
		hand.basis = result.basis * frame(_offset("ha" + side, "fo" + side), Vector3.BACK).inverse()
		bones["ha" + side] = hand
		if side == "R":
			wd = result.dir
		_follow("ut" + side, "up" + side, bones["up" + side].basis)
		_follow("fw" + side, "fo" + side, Basis(fore.basis.get_rotation_quaternion().slerp(hand.basis.get_rotation_quaternion(), .5)))
		_fingers(p, side, sg)
	var tilt: Array = p.tilt
	var rotation := Basis.from_euler(Vector3(deg_to_rad(tilt[0]), yaw + deg_to_rad(p.sp), deg_to_rad(tilt[1])), EULER_ORDER_YXZ)
	root = Transform3D(rotation.scaled(Vector3.ONE * model_scale), position + Vector3.UP * float(p.y))
	if p.flip:
		var center := Vector3.UP * .9
		var flip := Basis(Vector3.RIGHT, deg_to_rad(p.flip))
		root *= Transform3D(flip, center - flip * center)
	var palm: Transform3D = bones.haR
	var knuckles := _offset("f20R", "haR").lerp(_offset("f30R", "haR"), .5)
	knuckles += Vector3(minf(.0245 * .8, _offset("f21R", "f20R").length() * .62), -.0285, 0)
	weapon = root * Transform3D(frame(wd, Pose.vec(p.e)), palm * knuckles)
	return bones


func _hip_limit(side: String, sign_: float) -> void:
	var thigh: Transform3D = bones["th" + side]
	var knee: Transform3D = bones["sh" + side]
	var hip_axis: Basis = bones.hips.basis
	var u := hip_axis.inverse() * (knee.origin - thigh.origin).normalized()
	var flat := Vector2(u.x, u.z).length()
	if flat < .0001:
		return
	var f := u.z / flat
	var o := u.x * sign_ / flat
	var hip_range := Vector2(f / (JOINT.hipFlex if f > 0 else JOINT.hipExt), o / (JOINT.hipOut if o > 0 else JOINT.hipIn))
	var most := deg_to_rad(1.0 / hip_range.length())
	if acos(clampf(-u.y, -1, 1)) <= most:
		return
	var k := sin(most) / flat
	var change := Basis(Quaternion(hip_axis * u, hip_axis * Vector3(u.x * k, -cos(most), u.z * k)))
	for key in ["th", "sh", "ft"]:
		var t: Transform3D = bones[key + side]
		bones[key + side] = Transform3D(change * t.basis, thigh.origin + change * (t.origin - thigh.origin))


func _fingers(p: Dictionary, side: String, sign_: float) -> void:
	var grip_amount := clampf(p["f" + side], 0, 1)
	for finger in range(5):
		for part in range(3):
			var key := "f%d%d%s" % [finger, part, side]
			var parent: String = PARENT[key]
			var curl := (38.0 if finger == 0 else [62.0, 79.0, 50.0][part] as float) * grip_amount
			_follow(key, parent, bones[parent].basis * _euler(Vector3(0, 0, -sign_ * curl)))


static func _cone(q: Quaternion, axis: Vector3, twist: float, tilt: float) -> Basis:
	var dot := Vector3(q.x, q.y, q.z).dot(axis)
	var a := wrapf(2.0 * atan2(dot, q.w), -PI, PI)
	var swing := q * Quaternion(axis, -a)
	var w := 2.0 * acos(clampf(absf(swing.w), 0, 1))
	var max_tilt := deg_to_rad(tilt)
	var max_twist := deg_to_rad(twist)
	if w > max_tilt:
		swing = swing.slerp(Quaternion.IDENTITY, 1.0 - max_tilt / w)
	return Basis(swing * Quaternion(axis, clampf(a, -max_twist, max_twist)))


func world(bone: String) -> Transform3D:
	return root * Transform3D(bones.get(bone, Transform3D.IDENTITY))


func apply_pose(skeleton: Skeleton3D, p: Dictionary, position: Vector3 = Vector3.ZERO, yaw: float = 0.0, dt: float = 0.0) -> bool:
	if skeleton == null or solve(p, position, yaw, dt).is_empty():
		return false
	var placements := {}
	var base := skeleton.global_transform.affine_inverse()
	for i in range(skeleton.get_bone_count()):
		var name := skeleton.get_bone_name(i)
		if bones.has(name):
			placements[i] = base * world(name)
	for i in placements:
		var parent := skeleton.get_bone_parent(i)
		var target: Transform3D = placements[i]
		if parent >= 0:
			var from: Transform3D = placements.get(parent, skeleton.get_bone_global_pose(parent))
			target = from.affine_inverse() * target
		skeleton.set_bone_pose(i, target)
	return not placements.is_empty()


static func skeleton_rest(skeleton: Skeleton3D) -> Dictionary:
	var rest := {}
	for i in range(skeleton.get_bone_count()):
		var name := skeleton.get_bone_name(i)
		if name in BONES:
			rest[name] = skeleton.get_bone_global_rest(i).origin
	return rest
