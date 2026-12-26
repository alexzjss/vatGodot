class_name ProceduralPose
extends RefCounted

const NEUTRAL := {
	"h": [0, .9, 0], "hr": [0, 0, 0], "s": [6, 0, 0], "hd": [0, 0, 0],
	"y": 0, "sp": 0, "flip": 0, "point": 0, "tilt": [0, 0],
	"R": [-.25, 1.05, .25], "L": [.25, 1.05, .25], "Rp": [-.7, -.7, -.35],
	"Lp": [.7, -.7, -.35], "Rg": [.25, 1, .1], "Lg": [-.25, 1, .1],
	"RF": [-.17, 0, -.12, -25, 0], "LF": [.17, 0, .14, 8, 0],
	"w": [0, 1, .2], "e": [0, -.2, 1], "two": 0, "arm": 0, "grip": -.13,
	"fR": 1, "fL": 1, "sheath": 0, "hang": 0, "pole": 0,
	"kn": 0, "am": 0, "carry": 0, "sw": [0, 8, 0, 8],
}
const RUNS := {
	"dart": {"lean": 2, "free": .95}, "sprint": {"lean": -2, "knee": 1.1, "free": 1.1, "blade": 1.1},
	"shinobi": {"lean": 5, "free": .8, "blade": .7},
}
const HERO_GAIT := {"shinkai": "dart", "thomas": "sprint", "mikhail": "shinobi"}
const SHOULDER := {"R": Vector3(-.19, 1.4, 0), "L": Vector3(.19, 1.4, 0)}
const DIRECTIONS := ["w", "e", "Rg", "Lg", "Rp", "Lp"]
const SWING := [[0, 0, 0, 40], [.24, .04, 1, 72], [.5, .48, .72, 34], [.78, 1.06, .36, -4], [1, 1, 0, -10]]


static func vec(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])


static func components(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


static func clone_pose(p: Dictionary = NEUTRAL) -> Dictionary:
	var result := NEUTRAL.duplicate(true)
	result.merge(p.duplicate(true), true)
	return result


static func mix(a: Dictionary, b: Dictionary, t: float, out: Dictionary = {}) -> Dictionary:
	for key in NEUTRAL:
		var x: Variant = a.get(key, NEUTRAL[key])
		var y: Variant = b.get(key, NEUTRAL[key])
		if t <= 0.0 or x == y:
			out[key] = x
		elif t >= 1.0:
			out[key] = y
		elif not x is Array:
			out[key] = lerpf(x, y, t)
		elif SHOULDER.has(key) or key in DIRECTIONS:
			var center: Vector3 = SHOULDER.get(key, Vector3.ZERO)
			var u := vec(x) - center
			var v := vec(y) - center
			var direction := u.normalized().lerp(v.normalized(), t)
			out[key] = components(vec(x).lerp(vec(y), t) if direction.length() < .15 else center + direction.normalized() * lerpf(u.length(), v.length(), t))
		else:
			var values := []
			for i in range(maxi(x.size(), y.size())):
				values.append(lerpf(x[i] if i < x.size() else 0.0, y[i] if i < y.size() else 0.0, t))
			out[key] = values
	return out


static func easing(kind: String, t: float) -> float:
	match kind:
		"lin": return t
		"in": return t * t * t
		"out": return 1.0 - pow(1.0 - t, 3)
		"snap": return 1.0 - pow(1.0 - t, 5)
		"back": return 1.0 + 2.9 * pow(t - 1.0, 3) + 1.9 * pow(t - 1.0, 2)
	return t * t * (3.0 - 2.0 * t)


static func clip(base: Dictionary, keys: Array, options: Dictionary = {}) -> Dictionary:
	if keys.is_empty():
		return {}
	var built := []
	var pose := clone_pose(base)
	for key: Dictionary in keys:
		var next := pose.duplicate()
		for name in NEUTRAL:
			if key.has(name):
				next[name] = key[name]
		if not key.has("am") and (key.has("L") or key.has("R") or key.has("hang")):
			next.am = 0
		pose = next
		built.append({"t": key.t, "ease": key.get("ease", "io"), "p": pose, "edge": key.has("e")})
	if base.get("arm", 0) and not options.get("thrust", false):
		_edges(built)
	var result := {"K": built, "dur": built.back().t, "blend": .07, "loop": false}
	result.merge(options, true)
	return result


static func _edges(keys: Array) -> void:
	var tips: Array[Vector3] = []
	for key: Dictionary in keys:
		tips.append(vec(key.p.R) + vec(key.p.w).normalized() * .8)
	var edge: Array = keys[0].p.e
	for i in range(keys.size() - 1):
		var key: Dictionary = keys[i]
		if key.edge:
			edge = key.p.e
			continue
		var ahead := tips[i + 1] - tips[i]
		var behind := tips[i] - tips[i - 1] if i > 0 else Vector3.ZERO
		var change := Vector3.ZERO
		if ahead.length() > .45:
			change += ahead.normalized()
		if behind.length() > .45:
			change += behind.normalized()
		var axis := vec(key.p.w).normalized()
		change -= axis * change.dot(axis)
		if change.length() > .2:
			edge = components(change.normalized())
		key.p.e = edge


static func sample(animation: Dictionary, t: float, out: Dictionary = {}) -> Dictionary:
	if animation.is_empty():
		return mix(NEUTRAL, NEUTRAL, 0.0, out)
	var keys: Array = animation.K
	if animation.get("loop", false) and animation.dur > 0.0:
		t = fposmod(t, animation.dur)
	if t <= keys[0].t:
		return mix(keys[0].p, keys[0].p, 0.0, out)
	for i in range(1, keys.size()):
		var b: Dictionary = keys[i]
		if t >= b.t:
			continue
		var a: Dictionary = keys[i - 1]
		var u := clampf((t - float(a.t)) / maxf(b.t - a.t, .000001), 0.0, 1.0)
		mix(a.p, b.p, easing(b.get("ease", "io"), u), out)
		if b.get("ease", "io") == "io" and u > 0.0 and u < 1.0:
			_flow(keys, i, u, out)
		return out
	return mix(keys.back().p, keys.back().p, 0.0, out)


static func _slope(a: float, b: float, c: float, ta: float, tb: float) -> float:
	var p := (b - a) / ta
	var q := (c - b) / tb
	return 0.0 if p * q <= 0.0 else 2.0 * p * q / (p + q)


static func _flow(keys: Array, i: int, u: float, out: Dictionary) -> void:
	var a: Dictionary = keys[i - 1]
	var b: Dictionary = keys[i]
	var z: Dictionary = keys[i - 2] if i > 1 else {}
	var y: Dictionary = keys[i + 1] if i + 1 < keys.size() else {}
	var s0: bool = not z.is_empty() and a.get("ease", "io") == "io" and z.t < a.t
	var s1: bool = not y.is_empty() and y.get("ease", "io") == "io" and y.t > b.t
	if not s0 and not s1:
		return
	var duration: float = b.t - a.t
	var u2 := u * u
	var u3 := u2 * u
	var h2 := 3.0 * u2 - 2.0 * u3
	for key in NEUTRAL:
		if not NEUTRAL[key] is Array or key in DIRECTIONS:
			continue
		var first: Array = a.p[key]
		var last: Array = b.p[key]
		var values := []
		for j in range(maxi(first.size(), last.size())):
			var x: float = first[j] if j < first.size() else 0.0
			var w: float = last[j] if j < last.size() else 0.0
			var m0 := _slope(z.p[key][j] if j < z.p[key].size() else 0.0, x, w, a.t - z.t, duration) if s0 else 0.0
			var m1 := _slope(x, w, y.p[key][j] if j < y.p[key].size() else 0.0, duration, y.t - b.t) if s1 else 0.0
			values.append(lerpf(x, w, h2) + (u3 - 2.0 * u2 + u) * duration * m0 + (u3 - u2) * duration * m1)
		if SHOULDER.has(key):
			var center: Vector3 = SHOULDER[key]
			var direction := vec(values) - center
			if direction.length() > .15:
				values = components(center + direction.normalized() * lerpf(vec(first).distance_to(center), vec(last).distance_to(center), h2))
		out[key] = values


static func snap_time(t: float, hits: Array, width: float) -> float:
	for i in range(hits.size()):
		var h: float = hits[i]
		var a := minf(width, (h - (float(hits[i - 1]) if i > 0 else 0.0)) * .45)
		var b := minf(width, (float(hits[i + 1]) - h) * .45) if i + 1 < hits.size() else width
		if t > h - a and t <= h:
			return h - a * pow((h - t) / a, .62)
		if t > h and t < h + b:
			return h + b * pow((t - h) / b, 1.9)
	return t


static func _run_share(speed: float) -> float:
	return clampf((speed - 2.4) / 1.4, 0.0, 1.0)


static func cycle_of(speed: float, back: float) -> float:
	return lerpf(lerpf(clampf(.85 + .32 * speed, .9, 1.65), lerpf(1.9, 3.3, clampf((speed - 3.0) / 5.0, 0.0, 1.0)), _run_share(speed)), clampf(.6 + .22 * speed, .8, 1.8), back)


static func _duty(speed: float, length: float, back: float) -> float:
	return lerpf(minf(.62, .85 / length), minf(lerpf(.62, .42, _run_share(speed)), .8 / length), back)


static func _spline(u: float, k: int) -> float:
	var i := 1
	while i < SWING.size() - 1 and u > SWING[i][0]:
		i += 1
	var a: Array = SWING[i - 1]
	var b: Array = SWING[i]
	var p: Array = SWING[maxi(0, i - 2)]
	var n: Array = SWING[mini(SWING.size() - 1, i + 1)]
	var width: float = b[0] - a[0]
	var t := (u - float(a[0])) / width
	var t2 := t * t
	var t3 := t2 * t
	var m0: float = (b[k] - p[k]) / (b[0] - p[0]) * width
	var m1: float = (n[k] - a[k]) / (n[0] - a[0]) * width
	return (2 * t3 - 3 * t2 + 1) * a[k] + (t3 - 2 * t2 + t) * m0 + (3 * t2 - 2 * t3) * b[k] + (t3 - t2) * m1


static func _foot(u: float, speed: float, length: float, back: float, knee: float) -> Vector3:
	var duty := _duty(speed, length, back)
	var span := duty * length
	var run := _run_share(speed)
	var front := span * lerpf(.5, .42, run)
	if u < duty:
		var t := u / duty
		var heel := -12.0 * (1.0 - t / .18) if t < .18 else (36.0 * (t - .62) / .38 if t > .62 else 0.0)
		return Vector3(front - span * t, 0.0, lerpf(heel, 14.0, back))
	var t := (u - duty) / (1.0 - duty)
	var e := easing("io", t)
	var rear := front - span
	var walk := Vector3(rear + span * e, sin(PI * pow(t, .8)) * .09, lerpf(36, -12, e))
	var fast := clampf((speed - 5.0) / 3.5, 0.0, 1.0)
	var jog := Vector3(rear + span * _spline(t, 1), maxf(0, _spline(t, 2)) * lerpf(.32, .50, fast) * knee, _spline(t, 3))
	return walk.lerp(jog, run).lerp(Vector3(walk.x, sin(PI * t) * (.08 + .08 * run), lerpf(36, 14, e)), back)


static func stride(p: Dictionary, stance: Dictionary, gait: Dictionary, style: Dictionary = {}) -> Dictionary:
	var speed: float = gait.sp
	var length: float = gait.L
	var yaw: float = gait.yaw
	var back: float = gait.back
	var arms: float = gait.arms
	var amount: float = gait.m
	var cycle := fposmod(float(gait.phase) / TAU, 1.0)
	var run := _run_share(speed)
	var fast := clampf((speed - 5.0) / 3.5, 0.0, 1.0)
	var sx := cos(deg_to_rad(yaw))
	var sz := -sin(deg_to_rad(yaw))
	var dx: float = gait.dx
	var dz: float = gait.dz
	var width := lerpf(.085, .075, run) + absf(dx * sx + dz * sz) * .16
	for i in range(2):
		var sign_ := 1.0 - 2.0 * i
		var foot := _foot(fposmod(cycle + .5 * i, 1.0), speed, length, back, style.get("knee", 1.0))
		_blend(p, "LF" if i == 0 else "RF", [sign_ * width * sx + dx * foot.x, foot.y, sign_ * width * sz + dz * foot.x, yaw + sign_ * 4.0, foot.z], amount)
	var over := cos((cycle - _duty(speed, length, back) / 2.0) * TAU * 2.0)
	var high := lerpf(.905 + over * .016, .885 - over * lerpf(.022, .032, fast), run) - back * .025
	if stance.h[1] >= .62:
		_blend(p, "h", [0.0, lerpf(high, minf(high, stance.h[1] + .06), (1.0 - arms) * .5), .01], amount)
	var turn := sin(cycle * TAU)
	var bend := lerpf(lerpf(3, lerpf(11, 17, fast) + float(style.get("lean", 0)), run), 5, back)
	var chest := lerpf(stance.hr[1] + stance.s[1], yaw * .35, arms)
	var most := 46.0 - lerpf(7, 12, run)
	_blend(p, "hr", [bend * .6, yaw - turn * lerpf(4, 7, run), 0], amount)
	_blend(p, "s", [lerpf(stance.s[0], bend * .4, arms), clampf(chest - yaw, -most, most) + turn * lerpf(7, 12, run), 0], amount)
	_blend(p, "hd", [lerpf(stance.hd[0], -bend * .5, arms), lerpf(stance.hd[1], 0, maxf(arms, .6)), 0], amount)
	var swing := cos(cycle * TAU - .25)
	p.sw = _arm(-swing, false, run, fast, style) + _arm(swing, gait.armed, run, fast, style)
	p.am = arms
	p.carry = arms
	p.kn = amount
	p.Lg = [0, .6, .8]
	p.Rg = [0, .6, .8]
	if arms > .5:
		p.two = 0
		p.fL = .45
		if not gait.armed:
			p.fR = .45
	return p


static func _blend(p: Dictionary, key: String, values: Array, amount: float) -> void:
	for i in range(values.size()):
		values[i] = lerpf(p[key][i] if i < p[key].size() else 0.0, values[i], amount)
	p[key] = values


static func _arm(a: float, carries: bool, run: float, fast: float, style: Dictionary) -> Array:
	var f := maxf(0, a)
	var blade: float = style.get("blade", 1.0)
	var free: float = style.get("free", 1.0)
	var walk := Vector2(a * 9 * blade, 12 + 5 * f) if carries else Vector2(a * 24 * free, 12 + 16 * f)
	var jog := Vector2(-16 + a * 10 * blade, 24 + 6 * f) if carries else Vector2(-6 + a * lerpf(32, 44, fast) * free, 82 + 12 * a)
	var result := walk.lerp(jog, run)
	return [result.x, result.y]


static func plant(who: Dictionary, p: Dictionary, position: Vector3, yaw: float, size: float, dt: float, on: bool, most: float = .26) -> Dictionary:
	if size <= 0.0:
		return p
	if not who.has("feet"):
		who.feet = {"LF": {"off": Vector3.ZERO}, "RF": {"off": Vector3.ZERO}}
	var result := p.duplicate()
	var root := Basis(Vector3.UP, yaw)
	for key in ["LF", "RF"]:
		var foot: Array = p[key]
		var state: Dictionary = who.feet[key]
		var off: Vector3 = state.off
		var nominal := Vector3(foot[0], 0, foot[2])
		var held := false
		if on and foot[1] < .02:
			if state.has("at"):
				var local := root.inverse() * (Vector3(state.at) - position) / size
				local.y = 0.0
				if (local - nominal).length() <= most:
					off = local - nominal
					held = true
				else:
					state.erase("at")
			else:
				state.at = position + root * ((nominal + off) * size)
				held = true
		else:
			state.erase("at")
		if not held:
			off *= exp(-16 * dt)
		state.off = off
		if absf(off.x) + absf(off.z) > .002:
			result[key] = foot.duplicate()
			result[key][0] += off.x
			result[key][2] += off.z
	return result


static func hang(p: Dictionary, amount: float = 1.0) -> Dictionary:
	var rest := p.duplicate()
	rest.merge({"two": 0, "hang": 1, "am": 0, "h": [0, .93, 0], "hr": [0, 0, 0],
		"s": [p.s[0] * .15, 0, 0], "hd": [2, 0, 0], "RF": [-.12, 0, -.01, -10, 0], "LF": [.12, 0, .02, 10, 0]}, true)
	return mix(p, rest, easing("io", amount))
