class_name TaskMinion
extends Actor
# a common enemy: the body, the clips and the blows of one of the squads of the web game, with a small mind.
# Only a few attack at a time; a job (a civilian, a tower, a fire) takes one away from the hero until he is struck.

const TOKENS := 2

var foe := ""
var attacks := {}
var atk := {}
var hits_done := {}
var hero: Hero
var goal := Vector3.ZERO
var radius := 0.5
var wait := 1.0
var gone := false
var guard := false            # a shield: light blows from the front bounce
var job := {}                 # {at: Vector3 or Node3D, reach, time, done: Callable, keep: bool}
var job_t := 0.0
var glinted := {}
var stun := 0.0

func build(g: Node, id: String, info: Dictionary, life: float) -> void:
	foe = id
	setup(id, Color(1.0, 0.25, 0.4), g, info)
	for n: String in info.attacks:
		if info.clips.has(n) and not info.attacks[n].get("hits", []).is_empty():
			attacks[n] = info.attacks[n]
	max_hp = life
	hp = life
	wait = randf_range(0.6, 2.0)
	set_state("enter", "walk")

func alive() -> bool:
	return st != "die"

## as the boss: seconds until a blow of his reaches this hero, and whether it can be parried
func threat_to(h: Hero) -> Vector2:
	if st == "attack":
		var list: Array = atk.get("hits", [])
		for i in list.size():
			var x: Dictionary = list[i]
			if not hits_done.has(i) and x.t > t and _reaches(x, h, 0.5):
				return Vector2(x.t - t, 1.0 if x.get("kind", "p") == "p" else 0.0)
	return Vector2(-1, 0)

func _reaches(x: Dictionary, h: Hero, slack: float) -> bool:
	var d := flat(h.position)
	var s: Dictionary = x.get("s", {"type": "arc", "r": 2.7, "a": 65})
	if d.length() > float(s.get("r", 2.7)) + slack:
		return false
	return s.get("type", "arc") == "circle" or rad_to_deg(forward().angle_to(d.normalized())) <= float(s.get("a", 65)) + 5.0

func _attackers() -> int:
	return game.task.minions.filter(func(m): return m.st == "attack").size()

func step(dt: float) -> void:
	t += dt
	if st == "die":
		slide(dt)
		if t > 1.4:
			position.y -= dt * 0.8
		if t > 2.4:
			gone = true
		return
	if stun > 0.0:
		stun -= dt
		slide(dt)
		if stun <= 0.0:
			set_state("idle")
		return
	if hero == null or not hero.alive() or randf() < dt * 0.3:
		hero = game.pick_target()
	var to := flat(hero.position) if hero else flat(Vector3.ZERO)
	match st:
		"enter":
			var d := flat(goal)
			face(d, dt, 8.0)
			position += d.normalized() * minf(3.4 * dt, d.length())
			loop("walk", 1.3)
			if d.length() < 0.2 or t > 5.0:
				st = "idle"
		"idle":
			wait -= dt
			if not job.is_empty():
				st = "job"
				job_t = 0.0
			elif hero:
				face(to, dt, 6.0)
				var keep := 2.2 if wait <= 0.0 else 3.6
				if to.length() > keep:
					position += to.normalized() * (3.0 if wait <= 0.0 else 2.0) * dt
					loop("walk")
				else:
					loop("idle")
					if wait <= 0.0 and _attackers() < TOKENS:
						_attack_start(to)
		"job":
			_job(dt)
		"attack":
			_attack(dt, to)
		"recoil":
			if t > 0.45:
				st = "idle"
	# no two of them in one place
	for m: TaskMinion in game.task.minions:
		if m != self and m.alive():
			var d := flat(m.position)
			if d.length() < 1.0 and d.length() > 0.01:
				position -= d.normalized() * (1.0 - d.length()) * 0.5
	if st != "enter":
		slide(dt)

func _job(dt: float) -> void:
	if job.is_empty():
		st = "idle"
		return
	var at: Vector3 = job.at.position if job.at is Node3D else job.at
	var d := flat(at)
	face(d, dt, 9.0)
	if d.length() > float(job.get("reach", 1.6)):
		position += d.normalized() * 3.3 * dt
		job_t = 0.0
		loop("walk", 1.3)
		return
	if job_t == 0.0 and not attacks.is_empty():
		var n: String = attacks.keys()[0]
		if fig.anim.has_animation(n):
			fig.anim.stop(true)
			fig.anim.play(n, 0.1)
		var f := Fx.new()
		game.add_child(f)
		f.position = Vector3(at.x, 0, at.z)
		f.disc(1.1, Color(1.0, 0.1, 0.15), float(job.time))
		f.die(0.2, float(job.time))
		Snd.play("tell", 0.5)
	job_t += dt
	if job_t >= float(job.time):
		job.done.call(self)
		job_t = 0.0
		if not job.get("keep", false):
			job = {}
			st = "idle"

func _attack_start(to: Vector3) -> void:
	var pool: Array = []
	for n: String in attacks:
		var r: Array = attacks[n].get("range", [0, 9])
		if to.length() >= r[0] and to.length() <= r[1]:
			pool.append(n)
	if pool.is_empty():
		wait = 0.5
		return
	var n: String = pool.pick_random()
	atk = attacks[n]
	hits_done = {}
	glinted = {}
	face(to, 1.0, 60.0)
	set_state("attack", n, 0.1)

func _attack(dt: float, to: Vector3) -> void:
	var list: Array = atk.get("hits", [])
	var next_t := 99.0
	for i in list.size():
		if not hits_done.has(i):
			next_t = list[i].t
			break
	if t < next_t - 0.2:
		face(to, dt, 7.0)
	for m in atk.get("moves", []):
		if m.size() >= 4 and t >= m[0] and t <= m[1] and to.length() > m[2]:
			position += to.normalized() * minf(float(m[3]) * dt, to.length() - m[2])
	for i in list.size():
		var x: Dictionary = list[i]
		if hits_done.has(i):
			continue
		var parry: bool = x.get("kind", "p") == "p"
		if not glinted.has(i) and t >= x.t - (0.32 if parry else 0.6):
			glinted[i] = true
			if parry:
				game.glint(self, x.get("foot", 0) == 1, x.get("hand", "R"))
			else:
				var at := position
				var d: Node3D = game.danger(at, float(x.get("s", {}).get("r", 2.5)), maxf(0.05, x.t - t))
				d.name = "warn"
		if t >= x.t:
			hits_done[i] = true
			Snd.play("swing_heavy", 0.4)
			for h: Hero in game.heroes:
				if h.alive() and st == "attack" and _reaches(x, h, 0.0) and h.position.y < 2.0:
					var used: bool = game.boss_hits(h, {"kind": x.get("kind", "p"), "dmg": float(x.dmg) * 0.7, "from": position})
					if used and h.st == "parry":
						game.note("parried_minion")
						stagger(1.3)
	if st == "attack" and t >= length(move):
		st = "idle"
		wait = randf_range(1.4, 3.0)

func stagger(time: float) -> void:
	stun = time
	set_state("recoil", "recoil")

func hit(h: Hero, dmg: float, heavy: bool, clip: String) -> bool:
	if not alive():
		return false
	var away := -flat(h.position).normalized()
	if guard and not heavy and clip != "ult" and stun <= 0.0 and forward().dot(-away) > 0.4:
		Snd.play("parry", 0.5)
		game.announce("ESCUDO ERGUIDO: GOLPE PESADO OU APARE", Color(0.6, 0.8, 1.0), 1.0)
		hp -= dmg * 0.15
	else:
		hp -= dmg
	if not job.is_empty() and job.get("interrupt", true):
		var j := job
		job = {}
		if j.has("stopped"):
			j.stopped.call(self)
	vel = away * (7.0 if heavy else 3.0)
	if hp <= 0.0:
		set_state("die", "die", 0.08)
		game.note("minion_down")
		if game.task.has_method("down"):
			game.task.down(self)
	elif heavy or st != "attack":
		set_state("recoil", "recoil", 0.04)
	return true
