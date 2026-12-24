class_name Hero
extends Actor
# one of the three: driven by a pad (yours) or by the computer (allies and the test bot)

const LIGHT := ["l1", "l2", "l3", "l4"]
const AIR := ["air1", "air2", "air3", "air4"]

var id := ""
var stats := {}
var color := Color.WHITE
var driven := false      # true while a person holds the controls
var damage_scale := 1.0
var energy := 0.0
var combo := 0
var struck := false
var buffer := ""
var buffer_t := 0.0
var parry_t := 9.0
var riposte_t := 0.0
var edges: Array = []
var trail: Fx
var pivot: Node3D
var think := 0.0
var lane := 0.0
var kit: Kit             # what he carries and what it changes (scripts/progress)
var wish := Vector3.ZERO

func build(hero_id: String, rim: Color, g: Node, info: Dictionary) -> void:
	id = hero_id
	name = hero_id
	color = rim
	stats = info.stats
	setup(hero_id, rim, g, info)
	pivot = fig.find_child("weapon_pivot", true, false)
	kit = Kit.new(self)
	lane = {"shinkai": 0.0, "mikhail": -1.25, "thomas": 1.25}[hero_id]

func alive() -> bool:
	return st != "down"

func airborne() -> bool:
	return position.y > 0.05

## seconds in which hazards leave this hero alone after one of them landed
var mercy := 0.0
var struggle := 0
var benched := false   # out of this fight (the ring of the tournament)

func seize() -> void:
	struggle = 0
	set_state("held", "hurt", 0.05)

func release() -> void:
	if st == "held":
		set_state("idle")
	mercy = 0.8

func press(a: String) -> void:
	if st == "held" and a == "light":
		struggle += 1
	buffer = a
	buffer_t = 0.28

func step(dt: float) -> void:
	t += dt * (kit.haste() if st in ["attack", "air"] else 1.0)
	kit.step(dt)
	parry_t += dt
	buffer_t -= dt
	riposte_t -= dt
	mercy -= dt
	if st == "held":
		buffer = ""
		if not driven and fmod(t, 0.22) < dt:
			struggle += 1
		return
	if buffer_t <= 0.0:
		buffer = ""
	fig.anim.speed_scale = kit.haste() if st in ["attack", "air"] else 1.0
	if st == "down":
		slide(dt)
		position.y = maxf(0.0, position.y - 9.0 * dt)
		return
	var boss: Boss = game.boss
	var to := flat(boss.position)
	# a big body is reached from further out
	to = to.normalized() * maxf(0.1, to.length() - (boss.radius - 0.5))
	if game.task:
		to = game.task.aim(self, to)
	if not driven:
		_brain(dt, boss, to)
	match st:
		"idle", "move":
			var v := wish
			position += v * 7.0 * kit.run() * dt
			if v.length() > 0.15:
				st = "move"
				loop("run", clampf(v.length(), 0.6, 1.0))
				face(v if to.length() > 5.0 or v.dot(to) > 0.0 else to, dt)
			else:
				st = "idle"
				loop("idle")
				face(to, dt, 10.0)
			_act(boss, to)
		"attack":
			_attack(dt, boss, to)
		"air":
			_air(dt, boss, to)
		"dodge":
			position += vel * dt
			if t > 0.30:
				_act(boss, to)
			if st == "dodge" and t >= length("dodgeF"):
				set_state("idle")
		"parry":
			face(to, dt)
			if t > 0.20:
				_act(boss, to)
			if st in ["parry"] and t >= 0.34:
				set_state("idle")
		"skill":
			kit.act(dt, boss, to)
		"hurt":
			if t >= 0.38:
				set_state("idle")
	if st != "air" and st != "skill":
		position.y = maxf(0.0, position.y - 14.0 * dt)
	if st != "dodge":
		slide(dt)
	else:
		slide(0.0)
	_push_off(boss)
	_trail()

func _push_off(boss: Boss) -> void:
	var d := -flat(boss.position)
	var room := boss.radius + 0.45
	if d.length() < room and absf(position.y - boss.position.y) < 1.2 and st != "dodge":
		position += d.normalized() * (room - d.length())

## the battle may refuse skills, tool or ultimate (and says why)
func _sealed(a: String) -> bool:
	if not game.task or a not in ["skill", "skill2", "skill3", "tool", "ult"]:
		return false
	var why: String = game.task.seal("ult" if a == "ult" else "skill")
	if why == "":
		return false
	game.announce(why, Color(0.85, 0.7, 1.0), 1.2)
	return true

func _act(boss: Boss, to: Vector3) -> void:
	if buffer == "":
		return
	var a := buffer
	buffer = ""
	if _sealed(a):
		return
	match a:
		"light":
			if boss.st == "broken" and to.length() < 3.0 * kit.reach():
				_strike("exec", 0, to)
			elif riposte_t > 0.0 and to.length() < 4.0:
				riposte_t = 0.0
				_strike("riposte", 0, to)
			else:
				_strike("l1", 0, to)
		"heavy":
			if boss.airborne() and boss.st == "air" and to.length() < 7.0:
				kit.chase()
			else:
				_strike("heavy", 0, to)
		"dodge":
			dodge(wish)
		"parry":
			parry_t = 0.0
			set_state("parry", "parry", 0.03)
		"skill", "skill2", "skill3":
			kit.use(["skill", "skill2", "skill3"].find(a))
		"tool":
			kit.tool_()
		"awaken":
			kit.awaken()
		"ult":
			if energy >= 100.0:
				energy = 0.0
				game.ultimate(self)

func dodge(dir: Vector3) -> void:
	var d := dir.normalized() if dir.length() > 0.15 else -forward()
	var rel := d.rotated(Vector3.UP, -yaw)
	var clip := "dodgeF" if rel.z > 0.6 else "dodgeB" if rel.z < -0.6 else "dodgeL" if rel.x > 0.0 else "dodgeR"
	vel = d * 17.0
	set_state("dodge", clip, 0.04)
	game.afterimage(self)
	kit.dodging()

func _strike(clip: String, n: int, to: Vector3) -> void:
	Snd.play("swing_heavy" if clip in ["heavy", "launch", "airSlam", "exec"] else "swing", 0.8 if driven else 0.35, 0.12)
	combo = n
	struck = false
	face(to, 1.0, 60.0)
	set_state("attack", clip, 0.05)

func _hit_time(clip: String) -> float:
	var i := LIGHT.find(clip)
	if i >= 0:
		return stats.hits[i]
	match clip:
		"heavy": return stats.heavy[1]
		"launch": return 0.24
		"riposte": return 0.14
		"exec": return 0.19
	return 0.2

func _attack(_dt: float, boss: Boss, to: Vector3) -> void:
	var clip := move
	var hit := _hit_time(clip)
	if t < hit and to.length() > 1.35 * kit.reach() and to.length() < 5.0:
		vel = to.normalized() * clampf((to.length() - 1.25 * kit.reach()) / maxf(hit - t, 0.05), 0.0, 16.0)
	if not struck and t >= hit:
		struck = true
		if to.length() < 2.7 * kit.reach() and forward().dot(to.normalized()) > 0.25:
			var i := LIGHT.find(clip)
			var dmg := float(stats.light[maxi(i, 0)])
			var heavy := clip in ["heavy", "riposte", "exec", "l4"]
			match clip:
				"heavy": dmg = stats.heavy[0]
				"launch": dmg = 30.0
				"riposte": dmg = 70.0
				"exec": dmg = 320.0
			game.strike(self, dmg * damage_scale, heavy, clip)
	# cancels: any blow flows into dodge or parry; light into light; heavy after two lights launches
	if buffer == "dodge" and (t < 0.06 or t >= hit):
		buffer = ""
		dodge(wish)
		return
	if buffer == "parry" and t >= hit:
		_act(boss, to)
		return
	# a blow that connected cancels straight into a skill, the tool or the ultimate
	if struck and t >= hit and buffer in ["skill", "skill2", "skill3", "tool", "ult"]:
		var b := buffer
		buffer = ""
		if _sealed(b):
			return
		if b == "tool":
			kit.tool_()
		elif b == "ult":
			buffer = b
			_act(boss, to)
		else:
			kit.use(["skill", "skill2", "skill3"].find(b), true)
		return
	var i := LIGHT.find(clip)
	var cancel: float = stats.cancel[i] if i >= 0 else hit + 0.28
	if t >= cancel and buffer != "":
		if buffer == "light" and i >= 0 and i < 3:
			buffer = ""
			_strike(LIGHT[i + 1], i + 1, to)
			return
		if buffer == "heavy" and i >= 1:
			buffer = ""
			_strike("launch", 0, to)
			return
		_act(boss, to)
		return
	if clip == "launch" and struck and t >= hit + 0.1 and boss.airborne():
		set_state("air", "air1")
		struck = false
		combo = 0
		return
	if t >= length(clip):
		set_state("idle")

## both fighters hang in the air while the string goes on
func _air(dt: float, boss: Boss, to: Vector3) -> void:
	var clip := move
	face(to, dt, 30.0)
	if clip == "plunge" or clip == "airSlam":
		position.y = maxf(0.0, position.y - 16.0 * dt)
		if not struck and position.y <= 0.1:
			struck = true
			if to.length() < 3.2:
				game.strike(self, 80.0 * damage_scale, true, "slam")
				kit.slammed()
		if t > 0.55:
			set_state("idle")
		return
	position.y = lerpf(position.y, boss.position.y + 0.05, 1.0 - exp(-14.0 * dt))
	if to.length() > 1.3:
		position += to.normalized() * minf((to.length() - 1.3) * 8.0, 9.0) * dt
	if buffer in ["skill", "skill2", "skill3", "tool"] and (struck or t >= 0.12):
		_act(boss, to)
		return
	if not struck and t >= 0.12:
		struck = true
		if to.length() < 2.8 * kit.reach() and boss.airborne():
			game.strike(self, float(stats.light[combo % 4]) * damage_scale, false, "air")
	if buffer == "dodge":
		buffer = ""
		if not kit.air_dash():
			dodge(wish)
		return
	if t >= 0.22 and buffer != "":
		var b := buffer
		buffer = ""
		if b == "heavy" or (b == "light" and combo >= kit.air_hits()):
			struck = false
			set_state("air", "airSlam" if clips.get("airSlam") else "plunge")
			boss.slam()
		elif b == "light":
			combo += 1
			struck = false
			set_state("air", AIR[combo % 4])
		return
	if t >= length(clip) + 0.18:
		set_state("idle")

## a ribbon behind the blade while it is swinging
func _trail() -> void:
	var swinging := (st in ["attack", "air", "skill"]) and t < 0.42
	if swinging and pivot:
		var x := pivot.global_transform
		var y := x.basis.y.normalized()
		edges.push_front([x.origin + y * 0.18, x.origin + y * (0.95 if id != "thomas" else 0.65)])
		if edges.size() > 8:
			edges.pop_back()
	elif not edges.is_empty():
		edges.pop_back()
	if trail:
		trail.queue_free()
		trail = null
	if edges.size() > 2:
		trail = Fx.new()
		game.add_child(trail)
		trail.arc(edges, kit.trail_color(), 2.0)

func hurt(dmg: float, from: Vector3) -> void:
	hp = maxf(0.0, hp - dmg)
	if hp <= 0.0 and kit.stand():
		return
	if hp > 0.0 and kit.steady():
		return
	vel = flat(from).normalized() * -9.0
	combo = 0
	if hp <= 0.0:
		set_state("down", "die" if clips.get("die") else "hurt", 0.1)
		if clips.get("die") == null:
			fig.rotation.x = -1.4
	else:
		set_state("hurt", "hurt", 0.03)

func _brain(dt: float, boss: Boss, to: Vector3) -> void:
	think -= dt
	# get off ground that is about to burst
	var away: Vector3 = game.hazards.danger_from(self)
	if away != Vector3.ZERO and st in ["idle", "move", "attack"] and think <= 0.0:
		think = 0.3
		if randf() < 0.75:
			dodge(away)
			return
	# answer the blow that is coming
	var threat := boss.threat_to(self)
	if game.task:
		threat = game.task.threat(self, threat)
	if threat.x >= 0.0 and threat.x < 0.16 and st in ["idle", "move", "attack"] and think <= 0.0:
		think = 0.35
		var r: float = randf()
		if threat.y > 0.5 and r < 0.45:
			press("parry")
			_act(boss, to)
		elif r < 0.8:
			dodge(-to.rotated(Vector3.UP, randf_range(-1.4, 1.4)))
		return
	var lead: Hero = game.heroes[game.active]
	var out := -to.normalized() if lead == self else boss.flat(lead.position).normalized().rotated(Vector3.UP, lane * 1.5 if lane != 0.0 else 2.4)
	var spot := boss.position + out * (boss.radius + 1.0)
	var errand: Variant = game.task.goal_spot(self) if game.task else null
	if errand != null:
		spot = errand
	var go := flat(spot)
	wish = go.normalized() * (0.85 if go.length() > 0.35 else 0.0)
	if st == "air" and t > 0.2:
		press("light")
	elif to.length() < 2.4 and boss.st != "die" and (errand == null or go.length() < 2.0):
		wish = Vector3.ZERO
		if st == "attack" and t > 0.18 and buffer == "":
			if combo >= 1 and combo < 3 and randf() < 0.02:
				press("heavy")
			elif randf() < 0.2:
				press("light")
		elif st in ["idle", "move"] and think <= 0.0:
			think = randf_range(0.2, 0.7)
			var pick := kit.think(to)
			press(pick if pick == "awaken" else "ult" if energy >= 100.0 else pick if pick != "" else "light")
