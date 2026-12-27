class_name PoseAnimator
extends RefCounted

const P := preload("res://scripts/anim/pose.gd")

var stance: Dictionary
var style: Dictionary
var current: Dictionary
var animation: Dictionary = {}
var phase := 0.0
var time := 0.0
var rate := 1.0
var steps := 0
var weight := false
var mass := 1.0
var heft := 1.0
var tired := 0.0
var natural := false
var size := 1.0
var snap := .16
var _hits: Array
var _still := 0.0
var _breath := 0.0
var _blend := 1.0
var _duration := .1
var _from: Dictionary
var _bite: Dictionary = {}
var _kick := Vector3.ZERO
var _kick_velocity := Vector3.ZERO
var _dip := 0.0
var _dip_time := 0.0
var _backed := false
var _back := 0.0
var _hip_yaw := 0.0
var _moving := false
var _speed := Vector2.ZERO
var _acc := Vector2.ZERO
var _worn := 0.0
var _pant := 0.0
var _lag := Vector3.ZERO
var _has_lag := false


func _init(base: Dictionary = P.NEUTRAL, motion: Dictionary = {}) -> void:
	stance = P.clone_pose(base)
	current = P.clone_pose(stance)
	style = motion


func play(next: Dictionary, options: Dictionary = {}) -> void:
	if next.is_empty():
		return
	var old_hits := _hits
	_hits = options.get("hits", [])
	rate = options.get("rate", 1.0)
	var blend: float = options.get("blend", next.get("blend", .07))
	if weight and not animation.is_empty() and not old_hits.is_empty() and not _hits.is_empty() and not options.has("blend"):
		blend = maxf(blend, minf(.11, _hits[0] / rate * .8))
	_crossfade(blend)
	_bite.clear()
	animation = next
	time = options.get("t", 0.0)


func stop(blend: float = .16) -> void:
	if animation.is_empty():
		return
	_crossfade((.36 if heft > 1 else .28) if weight and not _hits.is_empty() and blend > .1 else blend)
	animation = {}


func _crossfade(blend: float) -> void:
	_from = P.clone_pose(current)
	for key in ["sp", "flip"]:
		_from[key] -= 360.0 * roundf(_from[key] / 360.0)
	_blend = 0.0
	_duration = maxf(.02, blend)


func land(amount: float) -> void:
	_dip = clampf(amount, .25, 1.0)
	_dip_time = 0.0


func bite(window: Array) -> void:
	_bite = {"back": window[0], "duration": window[1], "time": 0.0}


func impulse(pitch: float, yaw: float = 0.0, roll: float = 0.0) -> void:
	_kick_velocity += Vector3(pitch, yaw, roll)


func loco(dt: float, vx: float, vz: float, max_speed: float) -> Dictionary:
	var velocity := Vector2(vx, vz)
	if weight and dt > 0.0:
		var old := _speed
		_speed = old.lerp(velocity, 1.0 - exp(-13.0 * dt))
		_acc = _acc.lerp((_speed - old) / dt, 1.0 - exp(-9.0 * dt))
		velocity = _speed
	var speed := velocity.length()
	var ratio := clampf(speed / maxf(max_speed, .01), 0.0, 1.0)
	_breath += dt * 2.1
	var br := sin(_breath)
	var pose := P.clone_pose(stance)
	pose.h[1] += br * .006 - ratio * .03
	pose.s[0] += br * 1.2
	pose.R[1] += br * .010
	pose.L[1] += br * .012
	if speed > .12:
		var direction := velocity / speed
		var angle := rad_to_deg(atan2(direction.x, direction.y))
		_backed = absf(angle) > (95.0 if _backed else 112.0)
		var yaw := clampf(angle - 180.0 * signf(angle) if _backed else angle, -90, 90)
		var blend := 1.0 - exp(-11.0 * dt) if _moving else 1.0
		_hip_yaw = lerpf(_hip_yaw, yaw, blend)
		_back = lerpf(_back, float(_backed), blend)
		var v := speed / maxf(size, .01)
		var length := P.cycle_of(v, _back)
		var previous := floori(phase / PI)
		phase += dt * v / length * TAU
		if previous != floori(phase / PI) and ratio > .15:
			steps += 1
		var arms := clampf((v - .2) / .7 if natural else (v - 2.6) / 1.4, 0, 1)
		var gait: Dictionary = P.RUNS.get(style.get("gait", ""), {"lean": clampf((style.get("lean", 14) - 14) * .3, -3, 6)})
		P.stride(pose, stance, {"phase": phase, "sp": v, "L": length, "dx": direction.x, "dz": direction.y,
			"m": clampf((v - .12) / .6, 0, 1), "arms": arms, "yaw": _hip_yaw, "back": _back,
			"armed": bool(stance.arm)}, gait)
	_moving = speed > .12
	if weight:
		var lean := (_acc / maxf(max_speed * 6.0, .01)).clamp(Vector2(-1, -1), Vector2.ONE)
		pose.hr[0] += 17.0 * lean.y
		pose.hr[2] -= 14.0 * lean.x
	return pose


func update(dt: float, vx: float = 0.0, vz: float = 0.0, max_speed: float = 5.0) -> Dictionary:
	var pose: Dictionary
	if animation.is_empty():
		pose = loco(dt, vx, vz, max_speed)
	else:
		time += dt * rate
		var now := time
		if not _bite.is_empty():
			_bite.time += dt
			if _bite.time >= _bite.duration:
				_bite.clear()
			else:
				now = maxf(0, now - _bite.back * sin(PI * pow(_bite.time / _bite.duration, .6)))
		pose = P.sample(animation, P.snap_time(now, _hits, snap))
		if weight and not _hits.is_empty():
			pose = _blow(pose, now)
		if animation.get("additiveBreath", true):
			_breath += dt
	var idle: bool = (animation.is_empty() or (animation.get("rest", false) and done())) and Vector2(vx, vz).length() < max_speed * .04 and stance.h[1] >= .62
	_still = _still + dt if idle else 0.0
	var relaxed := clampf((_still - (.9 if animation.is_empty() else 0.0)) / .6, 0, 1)
	if relaxed > 0:
		pose = P.hang(pose, relaxed)
	if _blend < 1.0:
		_blend = minf(1.0, _blend + dt / _duration)
		pose = P.mix(_from, pose, lerpf(P.easing("io", _blend), P.easing("out", _blend), .5))
	current = P.clone_pose(pose)
	pose = P.clone_pose(pose)
	_worn = lerpf(_worn, tired, 1.0 - exp(-3.0 * dt))
	if animation.is_empty() and _worn > .02:
		_pant += dt * (3.0 + _worn * 4.0)
		var br := sin(_pant)
		var up := (br + 1.0) / 2.0
		pose.h[1] -= (.06 - up * .02) * _worn
		pose.hr[0] += 6.0 * _worn
		pose.s[0] += (14.0 - up * 9.0) * _worn
		pose.hd[0] += (8.0 + br * 5.0) * _worn
		pose.R[1] -= (.11 - up * .03) * _worn
		pose.L[1] -= (.11 - up * .03) * _worn
		pose.w[1] -= .3 * _worn
	if _dip > 0.0:
		_dip_time += dt
		var u := _dip_time / (.36 + .26 * _dip)
		if u >= 1.0:
			_dip = 0.0
		else:
			var e := sin(PI * pow(u, .6)) * _dip
			pose.h[1] = maxf(.46, pose.h[1] - .34 * e)
			pose.hr[0] += 14.0 * e
			pose.s[0] += 18.0 * e
			pose.R[1] -= .16 * e
			pose.L[1] -= .16 * e
	var hips := Vector3(pose.hr[1], pose.hr[0], pose.hr[1])
	if not _has_lag:
		_lag = hips
		_has_lag = true
	_lag += (hips - _lag) * Vector3(1 - exp(-20.0 * dt), 1 - exp(-16.0 * dt), 1 - exp(-11.0 * dt))
	var limit := Vector3(40, 30, 50)
	var delta := (hips - _lag).clamp(-limit, limit)
	if absf(delta.x) + absf(delta.y) + absf(delta.z) > .1:
		pose.s[0] -= delta.y * .4
		pose.s[1] -= delta.x * .38
		pose.s[2] += delta.x * .06
		pose.hd[0] -= delta.y * .3
		pose.hd[1] -= delta.z * .16
		if pose.two <= .5 and pose.am == 0:
			pose.L[0] -= delta.z * .0022
			pose.L[1] -= absf(delta.y) * .001
	_kick_velocity += (-_kick * 420.0 - _kick_velocity * 22.0) * dt
	_kick += _kick_velocity * dt
	pose.s = P.components(P.vec(pose.s) + _kick)
	pose.hd = P.components(P.vec(pose.hd) + _kick * Vector3(.8, .6, 0))
	return pose


static func _bump(t: float, start: float, end: float) -> float:
	return pow(sin((t - start) / (end - start) * PI), 2.0) if t > start and t < end else 0.0


func _blow(pose: Dictionary, time_: float) -> Dictionary:
	pose = P.clone_pose(pose)
	var t := P.snap_time(time_, _hits, snap)
	var last_hit := -1.0
	if pose.y <= .02 and pose.LF[1] <= .08 and pose.RF[1] <= .08:
		var load := 0.0
		var drive := 0.0
		var reach := 0.0
		var lift := 0.0
		for hit: float in _hits:
			var u := t - hit
			load = maxf(load, _bump(u, -.24, -.02))
			drive = maxf(drive, _bump(u, -.07, .2))
			reach = maxf(reach, smoothstep(-.14, 0, u) * (1 - smoothstep(.14, .36, u)))
			lift = maxf(lift, _bump(u, -.14, 0.0))
		var ahead := P.sample(animation, P.snap_time(t + .07, _hits, snap))
		var twist := clampf((ahead.hr[1] + ahead.s[1] - pose.hr[1] - pose.s[1]) * .65, -34, 34)
		if load > 0 or drive > 0 or reach > 0 or absf(twist) >= .5:
			var h := P.vec(pose.h)
			pose.hr[0] += drive * 11.0 * mass
			pose.hr[1] += twist
			pose.s[1] -= twist
			pose.h[1] = maxf(minf(h.y, .58), h.y - (load * .085 + drive * .095) * mass)
			pose.h[2] += (drive * .16 - load * .1) * mass
			var offset := P.vec(pose.h) - h
			for side in ["R", "L"]:
				pose[side] = P.components(P.vec(pose[side]) + offset)
			var rear := "LF" if pose.LF[2] < pose.RF[2] else "RF"
			var front := "LF" if rear == "RF" else "RF"
			if pose[rear].size() == 4:
				pose[rear].append(0.0)
			pose[rear][4] += drive * 38.0
			pose[rear][3] += twist * .4
			pose[front][1] += lift * .09 * mass
			pose[front][2] += reach * .17 * mass
	for hit: float in _hits:
		if time_ > hit and time_ < hit + .42:
			last_hit = hit
	if last_hit < 0:
		return pose
	var u := (time_ - last_hit) / .42
	var e := sin(PI * pow(u, .6)) * (1 - u * .5) * heft * mass
	var a := P.sample(animation, last_hit - .05)
	var b := P.sample(animation, last_hit)
	var delta := P.vec(b.R) - P.vec(a.R)
	var offset := (delta * .72 * e).limit_length(.2 * heft * mass)
	pose.R = P.components(P.vec(pose.R) + offset)
	if pose.two > .5:
		pose.L = P.components(P.vec(pose.L) + offset)
	var limit := Vector3.ONE * .45
	pose.w = P.components(P.vec(pose.w) + ((P.vec(b.w) - P.vec(a.w)) * .65 * e).clamp(-limit, limit))
	pose.s[1] += clampf((b.s[1] - a.s[1]) * .35 * e, -14, 14)
	pose.h[0] += offset.x * .3
	pose.h[1] -= absf(e) * .025
	pose.h[2] += offset.z * .3
	return pose


func done() -> bool:
	return animation.is_empty() or (not animation.loop and time >= animation.dur)
