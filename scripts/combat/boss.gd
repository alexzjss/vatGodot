class_name Boss
extends Actor
# Cronos: picks an attack for the distance, walks into it, and lands each hit at the drawn moment

var attacks := {}
var atk := ""
var target: Hero
var done := {}
var wait := 2.0
var posture := 0.0
var phase := 0
var fired := 0
var air_v := 0.0
var juggle_cd := 6.0   # he will not be thrown up again before this runs out
var air_t := 0.0       # how long this juggle has lasted: after AIR_MAX no blow holds him up
const AIR_MAX := 2.4
var rings: Array = []
var shots: Array = []
var marks: Array = []
var last_atk := ""
var radius := 0.5
## how much taller than a person, for the camera
var tall := 0.0
var title := "CRONOS"
var phase_names: Array = []
var tune := {}
var plan: Array = []      # what the running attack still has to do
var speed := 2.6         # how fast it walks; 0 for one that is rooted
var heavy := false       # too large to be thrown into the air
var signature: Array = [] # moves kept for the turn of a phase
var owed := ""            # one of them, waiting to be started
var hidden := false
var charges := 0
var charge_t := 0.0
var charge_dir := Vector3.ZERO
var charge: Dictionary = {}
var beams: Array = []

func build(g: Node, info: Dictionary, id: String) -> void:
	# keep only what can be acted out: an attack needs its animation and something that reaches someone
	for k: String in info.attacks:
		var a: Dictionary = info.attacks[k]
		var T: Dictionary = info.get("tune", {})
		if info.clips.has(k) and (a.get("hits", []).size() > 0 or a.has("proj") or a.has("fan") or a.has("rings") or not Mechanics.timeline(id, k, a, T).is_empty()):
			attacks[k] = a
			var w: Array = a.get("w", [1])
			if w.max() <= 0.0 and not Mechanics.timeline(id, k, a, T).is_empty() and k not in ["rewind", "answer"]:
				signature.append(k)
	tune = info.get("tune", {})
	setup(id, Color(1.0, 0.22, 0.42), g, info)
	set_meta("id", id)
	title = str(info.name).to_upper()
	phase_names = info.get("phases", [])
	radius = 1.4 if info.get("big", false) else 0.5
	var top := 0.0
	for mi: MeshInstance3D in fig.find_children("*", "MeshInstance3D", true, false):
		var bb := mi.get_aabb()
		top = maxf(top, bb.end.y * mi.global_transform.basis.get_scale().y)
	tall = maxf(0.0, top - 2.4)
	radius = maxf(radius, 0.5 + tall * 0.25)
	speed = float(info.get("speed", 2.6))
	heavy = bool(info.get("heavy", false))
	max_hp = clampf(float(info.get("hp", 7000.0)) * 0.85, 4500.0, 9500.0) * Balance.hp(id)
	hp = max_hp
	set_state("intro", "intro")

func airborne() -> bool:
	return position.y > 0.3

func ready_for_hits() -> bool:
	if hidden:
		return false
	if st == "attack" and attacks[atk].has("inv") and t >= attacks[atk].inv[0] and t < attacks[atk].inv[1]:
		return false
	return st not in ["intro", "phase", "die", "blink"]

## x: seconds until a blow of his reaches this hero (-1: none), y: 1 when it can be parried
func threat_to(h: Hero) -> Vector2:
	if st != "attack":
		return Vector2(-1, 0)
	var list: Array = attacks[atk].get("hits", [])
	for i in list.size():
		var x: Dictionary = list[i]
		if not done.has(i) and x.t > t and _reaches(x, h, 0.5):
			return Vector2(x.t - t, 1.0 if x.get("kind", "p") == "p" else 0.0)
	return Vector2(-1, 0)

func _reaches(x: Dictionary, h: Hero, slack: float) -> bool:
	var d := flat(h.position)
	var s: Dictionary = x.get("s", {"type": "arc", "r": 3.0, "a": 75})
	if d.length() > float(s.get("r", 3.0)) + slack:
		return false
	if s.get("type", "arc") == "circle":
		return true
	return rad_to_deg(forward().angle_to(d.normalized())) <= float(s.get("a", 75)) + 5.0

func step(dt: float) -> void:
	t += dt
	juggle_cd -= dt
	_hazards(dt)
	if st != "attack" and hidden:
		_appear(false)
	if st != "attack":
		_end_beams()
		charges = 0
	air_t = air_t + dt if st == "air" else 0.0
	if position.y > 0.0 or air_v > 0.0:
		air_v -= (7.0 if st == "air" and air_t < AIR_MAX else 26.0) * dt
		position.y = clampf(position.y + air_v * dt, 0.0, 4.5)
	if target == null or not target.alive():
		target = game.pick_target()
	var to := flat(target.position) if target else Vector3.FORWARD
	fig.anim.speed_scale = 1.0
	match st:
		"intro", "phase", "recoil":
			face(to, dt, 6.0)
			if t >= length(move if move != "" else st):
				if owed != "" and target:
					var k := owed
					owed = ""
					start(k)
				else:
					rest(0.4)
		"idle":
			face(to, dt, 8.0)
			wait -= dt
			if to.length() > 2.7 + radius and speed > 0.0:
				position += to.normalized() * speed * dt
				loop("walk")
			else:
				loop("idle")
			if wait <= 0.0 and game.alive_count() > 0:
				target = game.pick_target()
				_choose()
		"attack":
			_attack(dt, to)
		"air":
			if position.y <= 0.0:
				rest(0.5)
		"broken":
			if t >= (length("broken") if clips.has("broken") else 3.5):
				posture = 0.0
				rest(0.3)
		"die":
			fig.anim.speed_scale = 1.0 if not clips.has("die") or t < length("die") - 0.05 else 0.0
	slide(dt)

func rest(extra := 0.0) -> void:
	st = "idle"
	t = 0.0
	atk = ""
	wait = [0.6, 0.35, 0.15][phase] + extra

func _choose() -> void:
	var d := flat(target.position).length()
	var pool: Array = []
	var total := 0.0
	for k in attacks:
		var a: Dictionary = attacks[k]
		if (k == "rewind" and hp > max_hp * 0.5) or (k == last_atk and attacks.size() > 1):
			continue
		var weights: Array = a.get("w", [1, 1, 1])
		var w: float = weights[mini(phase, weights.size() - 1)]
		var reach: Array = a.get("range", [0, 30])
		if w > 0.0 and d >= reach[0] and d <= reach[1] + radius:
			pool.append([k, w])
			total += w
	if pool.is_empty():
		wait = 0.3
		return
	var r := randf() * total
	for p in pool:
		r -= p[1]
		if r <= 0.0:
			start(p[0])
			return
	start(pool[-1][0])

func start(k: String) -> void:
	atk = k
	last_atk = k
	done = {}
	fired = 0
	face(flat(target.position), 1.0, 60.0)
	set_state("attack", k, 0.12)
	var a: Dictionary = attacks[k]
	plan = Mechanics.timeline(str(get_meta("id")), k, a, tune)
	plan.sort_custom(func(x, y): return x[0] < y[0])
	if a.get("center", 0):
		game.vanish_burst(position)
		position = Vector3.ZERO
		game.vanish_burst(position)
		face(flat(target.position), 1.0, 60.0)
	for i in a.get("hits", []).size():
		var x: Dictionary = a.hits[i]
		if x.get("kind", "p") != "p" and x.get("s", {}).get("type", "") == "circle":
			var centre := position
			if a.has("leap"):
				centre = target.position
			marks.append(game.danger(centre, float(x.s.get("r", 3.0)), x.t))

func _attack(dt: float, to: Vector3) -> void:
	var a: Dictionary = attacks[atk]
	var list: Array = a.get("hits", [])
	var next_t := 99.0
	for i in list.size():
		if not done.has(i):
			next_t = list[i].t
			break
	if t < next_t - 0.14:
		face(to, dt, 7.0)
	# drawn steps towards the target: [from, to, stop distance, speed]
	for m in a.get("moves", []):
		if m.size() >= 4 and t >= m[0] and t <= m[1] and to.length() > m[2]:
			position += to.normalized() * minf(float(m[3]) * dt, to.length() - m[2])
	if a.has("leap") and t >= a.leap[0] and t <= a.leap[1]:
		var u: float = (t - a.leap[0]) / (a.leap[1] - a.leap[0])
		position.y = sin(u * PI) * 3.6
		var mark: Vector3 = marks[-1].position if marks and is_instance_valid(marks[-1]) else target.position
		position.x = lerpf(position.x, mark.x, 1.0 - exp(-7.0 * dt))
		position.z = lerpf(position.z, mark.z, 1.0 - exp(-7.0 * dt))
	if a.has("blink") and t >= a.blink and fired == 0:
		fired = 1
		game.vanish_burst(position)
		position = target.position - target.forward() * 1.9
		position.y = 0.0
		face(flat(target.position), 1.0, 60.0)
		game.vanish_burst(position)
	for i in list.size():
		var x: Dictionary = list[i]
		if done.has(i):
			continue
		if x.get("kind", "p") == "p" and not done.has("g%d" % i) and t >= x.t - 0.30:
			done["g%d" % i] = true
			game.glint(self, x.get("foot", 0) == 1, x.get("hand", "R"))
		if t >= x.t:
			done[i] = true
			game.boss_swing(self, x)
			for h: Hero in game.heroes:
				if h.alive() and _reaches(x, h, 0.0) and h.position.y < 2.0:
					game.boss_hits(h, x)
					if st != "attack":
						return
	for i in a.get("rings", []).size():
		var r: Dictionary = a.rings[i]
		if not done.has("r%d" % i) and t >= r.get("t", 1.0) and (not r.get("p3", 0) or phase == 2):
			done["r%d" % i] = true
			rings.append({"node": game.shockwave(position), "r": 0.5, "v": float(r.get("v", 10.0)), "max": float(r.get("max", 18.0)), "hit": {}})
	var proj: Array = a.get("proj", [])
	for i in proj.size():
		if not done.has("p%d" % i) and t >= proj[i].get("t", 0.8):
			done["p%d" % i] = true
			_shoot(to.normalized(), 1.8 if proj[i].get("big", 0) else 1.0)
	if a.has("fan") and not done.has("fan") and t >= a.fan.get("t", 0.8):
		done["fan"] = true
		var n: int = maxi(2, a.fan.get("n", 5))
		for i in n:
			_shoot(to.normalized().rotated(Vector3.UP, lerpf(-a.fan.get("spread", 1.0) * 0.5, a.fan.get("spread", 1.0) * 0.5, i / float(n - 1))), 0.8)
	while not plan.is_empty() and t >= plan[0][0]:
		var p: Array = plan.pop_front()
		_do(p[1], p[2])
		if st != "attack":
			return
	_charge_step(dt)
	_beam_step(dt)
	if t >= length(atk) and plan.is_empty() and charges <= 0 and beams.is_empty():
		_appear(false)
		rest()

## the floor point an option asks for
func _spot(o: Dictionary) -> Vector3:
	var h: Hero = target
	var p := h.position
	match o.get("at", "foe"):
		"self":
			p = position
		"front":
			p = position + forward() * float(o.get("reach", 3.0))
		"behind":
			p = h.position - h.forward() * 1.2
		"foe":
			p = h.position + h.wish * 7.0 * float(o.get("lead", 0.0)) * float(o.get("delay", 0.8))
	var spread: float = o.get("spread", 0.0)
	return Vector3(p.x, 0, p.z) + Vector3(randf_range(-spread, spread), 0, randf_range(-spread, spread))

func _do(what: String, o: Dictionary) -> void:
	game.note("m_" + what)
	var H: Hazards = game.hazards
	var h: Hero = target
	if h == null:
		return
	var to := flat(h.position)
	var yaw_to := atan2(to.x, to.z)
	match what:
		"zone":
			for i in int(o.get("n", 1)):
				var q := o.duplicate()
				if i > 0:
					q["spread"] = maxf(float(o.get("spread", 0.0)), 2.4)
				H.zone(_spot(q), q)
		"scatter":
			for i in int(o.get("n", 4)):
				var a := randf() * TAU
				var d: float = sqrt(randf()) * (4.5 if o.get("near", false) else game.arena.radius - 1.0)
				var c := h.position if o.get("near", false) else Vector3.ZERO
				H.zone(c + Vector3(cos(a), 0, sin(a)) * d, o)
		"circle":
			for i in int(o.n):
				var a: float = TAU * i / o.n
				H.zone(h.position + Vector3(cos(a), 0, sin(a)) * float(o.around), o)
		"spiral":
			for i in int(o.get("n", 6)):
				var q := o.duplicate()
				q["delay"] = float(o.get("delay", 0.8)) + i * float(o.get("step", 0.08))
				var d := 0.0 if i == 0 else 1.6 + i * 0.62
				H.zone(h.position + Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * d, q)
		"trail":
			for off in (o.get("angles", [0.0]) if phase > 0 else [0.0]):
				var dir := Vector3(sin(yaw_to + off), 0, cos(yaw_to + off))
				for i in int(o.get("n", 9)):
					var q := o.duplicate()
					q["delay"] = float(o.get("delay", 0.7)) + i * float(o.get("step", 0.06))
					H.zone(position + dir * (radius + 1.4 + i * float(o.get("gap", 1.4))), q)
		"lines":
			for off in o.get("angles", [0.0]):
				var yaw: float = (rotation.y if o.get("forward", false) else yaw_to) + off
				var centre := h.position
				if o.get("forward", false):
					centre = position + Vector3(sin(yaw), 0, cos(yaw)) * float(o.get("len", 10.0)) * 0.5
				elif o.get("from_boss", false):
					yaw = atan2(to.x, to.z) + off
					centre = position + Vector3(sin(yaw), 0, cos(yaw)) * 16.0
				H.line(centre, yaw, o)
			if o.get("blink", false):
				_blink(h.position - h.forward().rotated(Vector3.UP, randf_range(-1.2, 1.2)) * (2.4 + radius))
		"shots":
			var from := position + Vector3(0, 0.45 if o.get("low", false) else 1.25, 0)
			var aim := Vector3(to.x, 0, to.z).normalized()
			if o.has("around"):
				for i in int(o.around):
					var a: float = TAU * i / o.around + randf()
					var p: Vector3 = h.position + Vector3(cos(a), 0, sin(a)) * 6.0 + Vector3(0, 1.1, 0)
					H.shot(p, h.position + Vector3(0, 1.1, 0) - p, o)
			else:
				for off in o.get("yaws", [0.0]):
					var dir := Vector3(sin(off), 0, cos(off)) if o.get("world", false) else aim.rotated(Vector3.UP, off)
					var q := o.duplicate()
					if o.has("turn") and o.get("yaws", []).size() > 1 and not o.has("low"):
						q["turn"] = float(o.turn)
					H.shot(from + dir * (radius + 0.4), dir, q)
		"ring":
			H.ring(position, o)
		"sweep":
			H.sweep(yaw_to, o)
		"cone":
			H.cone(position, yaw_to, o)
		"echo":
			if phase > 0:
				H.cone(position, rotation.y, {"r": 3.6, "a": 72.0, "delay": o.get("delay", 0.62), "dmg": o.get("dmg", 9.0), "col": "blood"})
		"pool":
			H.pool(h.position, o)
		"grab":
			H.grab(o, self)
		"pull":
			H.pull(self, o)
		"dark":
			game.dark = float(o.get("time", 2.0))
		"vanish":
			hidden = true
			fig.visible = false
			game.vanish_burst(position)
		"appear":
			_appear(o.get("behind", false))
		"away":
			var away := -to.normalized()
			_blink(h.position + away.rotated(Vector3.UP, randf_range(-0.6, 0.6)) * 8.0)
		"heal":
			hp = minf(max_hp, hp + max_hp * float(o.get("part", 0.03)))
			game.announce("ELE SE RECUPERA", Color(0.6, 1.0, 0.6), 1.2)
		"charge":
			charges = int(o.get("times", 1))
			charge = o
			_aim_charge()
		"beams":
			_end_beams()
			for i in int(o.n):
				var f := Fx.new()
				game.add_child(f)
				f.position = position
				f.strip(0.8, o.len[i], Color(1.0, 0.2, 0.3), 0.85)
				f.get_child(0).position.z = o.len[i] * 0.5
				for c: Node3D in f.get_children():
					c.position.z = o.len[i] * 0.5
				beams.append({"node": f, "yaw": yaw_to + (1.5 if i == 0 else -1.2), "v": o.speed[i], "len": o.len[i], "t": 0.0, "life": o.time})

func _blink(to: Vector3) -> void:
	game.vanish_burst(position)
	position = Vector3(to.x, 0, to.z)
	slide(0.0)
	face(flat(target.position), 1.0, 60.0)
	game.vanish_burst(position)

func _appear(behind: bool) -> void:
	if behind and target:
		_blink(target.position - target.forward() * (2.2 + radius))
	if hidden:
		hidden = false
		fig.visible = true
		game.vanish_burst(position)

func _aim_charge() -> void:
	var to := flat(target.position)
	charge_dir = to.normalized()
	charge_t = -float(charge.get("lock", 0.34)) - 0.55
	face(charge_dir, 1.0, 60.0)
	game.hazards.line(position + charge_dir * 12.0, atan2(charge_dir.x, charge_dir.z), {"w": charge.get("w", 2.2), "len": 24.0, "delay": -charge_t, "dmg": 0.0, "col": "blood"})

func _charge_step(dt: float) -> void:
	if charges <= 0:
		return
	var before := charge_t
	charge_t += dt
	if charge_t < 0.0:
		return
	if before < 0.0:
		done["ram"] = []
	position += charge_dir * float(charge.get("v", 17.0)) * dt
	for h: Hero in game.heroes:
		if h.alive() and not done.ram.has(h) and Vector2(h.position.x - position.x, h.position.z - position.z).length() < radius + 0.9:
			done.ram.append(h)
			game.boss_hits(h, {"kind": "r", "dmg": float(charge.get("dmg", 18.0)) / 1.5})
	if charge_t > 0.55 or Vector2(position.x, position.z).length() > game.arena.radius - 1.3:
		charges -= 1
		game.shake = 0.8
		if charges > 0:
			_aim_charge()

func _beam_step(dt: float) -> void:
	for b in beams.duplicate():
		b.t += dt
		b.node.position = position
		if b.t > 0.85:
			b.yaw += b.v * dt
		b.node.rotation.y = b.yaw
		var dir := Vector3(sin(b.yaw), 0, cos(b.yaw))
		if b.t > 0.85:
			for h: Hero in game.heroes:
				var d: Vector3 = h.position - position
				var u := dir.dot(d)
				if h.alive() and h.mercy <= 0.0 and u > 0.5 and u < b.len and (d - dir * u).length() < 0.5 and h.position.y < 1.0:
					if game.boss_hits(h, {"kind": "r", "dmg": 8.0}):
						h.mercy = 0.8
		if b.t > b.life:
			b.node.queue_free()
			beams.erase(b)

func _end_beams() -> void:
	for b in beams:
		b.node.queue_free()
	beams.clear()

func _shoot(dir: Vector3, size: float) -> void:
	var p := position + Vector3(0, 1.2, 0) + dir * 0.8
	shots.append({"node": game.orb(p, size), "dir": dir, "size": size, "life": 2.2})

func _hazards(dt: float) -> void:
	for r in rings.duplicate():
		r.r += r.v * dt
		var ring: TorusMesh = r.node.get_child(0).mesh
		ring.inner_radius = maxf(0.05, r.r - 0.06)
		ring.outer_radius = r.r + 0.06
		for h: Hero in game.heroes:
			if h.alive() and not r.hit.has(h) and absf(Vector2(h.position.x - r.node.position.x, h.position.z - r.node.position.z).length() - r.r) < 0.35 and h.position.y < 0.6:
				r.hit[h] = true
				game.boss_hits(h, {"kind": "r", "dmg": 10})
		if r.r > r.max:
			r.node.queue_free()
			rings.erase(r)
	for s in shots.duplicate():
		s.life -= dt
		s.node.position += s.dir * 13.0 * dt
		var gone: bool = s.life <= 0.0
		for h: Hero in game.heroes:
			var d: Vector3 = h.position + Vector3(0, 1.1, 0) - s.node.position
			if h.alive() and not gone and d.length() < 0.45 + 0.2 * s.size:
				gone = game.boss_hits(h, {"kind": "p", "dmg": 9.0 * s.size})
		if gone:
			s.node.queue_free()
			shots.erase(s)
	marks = marks.filter(func(m): return is_instance_valid(m))

## a hit from the heroes; returns the damage actually taken
func take(dmg: float, heavy: bool, clip: String) -> float:
	if not ready_for_hits():
		return 0.0
	var low := 0.0
	if game.task:
		dmg = game.task.filter(dmg, heavy, clip)
		if dmg <= 0.0:
			return 0.0
		low = minf(hp, game.task.floor_hp())
		game.task.took(dmg, heavy, clip)
		if st == "die" or (st == "recoil" and t == 0.0):
			return dmg
	if st == "broken":
		dmg *= 1.5
		if clip == "exec":
			posture = 0.0
			set_state("recoil", "execHit" if clips.get("execHit") else "recoil")
	elif st != "air":
		posture += dmg * (0.12 if heavy else 0.05)
	hp = maxf(low, hp - dmg)
	if clip == "launch" and st in ["idle", "broken"] and juggle_cd <= 0.0 and not self.heavy:
		juggle_cd = 11.0
		atk = ""
		air_v = 7.6
		set_state("air", "recoil")
	elif st == "air":
		# a ceiling and a time limit: without them blow after blow in the air carried him off for good
		air_v = 2.0 if air_t < AIR_MAX and position.y < 2.6 else minf(air_v, 0.0)
		set_state("air", "recoil", 0.03)
	if hp <= 0.0:
		atk = ""
		set_state("die", "die", 0.1)
		return dmg
	var want := 2 if hp < max_hp * 0.33 else 1 if hp < max_hp * 0.66 else 0
	if want > phase and st != "air":
		phase = want
		atk = ""
		set_state("phase", "phase", 0.15)
		if not signature.is_empty():
			owed = signature[(phase - 1) % signature.size()]
		game.phase_burst(self)
	elif posture >= 100.0 and st not in ["broken", "air"]:
		stagger()
	return dmg

func stagger() -> void:
	posture = 100.0
	atk = ""
	Snd.play("break")
	set_state("broken", "broken", 0.1)
	game.announce("GUARDA QUEBRADA", Color(1.0, 0.8, 0.3))

func slam() -> void:
	if st == "air":
		air_v = -18.0
