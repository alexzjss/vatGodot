class_name Task
extends Node3D
# one objective per battle, on top of the fight itself. game.gd only knows the hooks below; each battle is a
# file of this folder that overrides the ones it needs.

## boss id -> file
const FILES := {
	"camp": "camp", "square": "square", "procession": "parade", "akademia": "akademia", "castle": "castle", "muster": "muster",
	"one": "reign", "hooded": "rift",
	"azazel": "reaping", "ritual": "ritual", "guardian": "binding", "alkor": "crypt", "headmaster": "tyranny", "engine": "judgement",
	"gadreel": "thicket", "redgiant": "lance", "agouro": "omen", "claw": "turnkey",
	"eclipse": "pit", "x09": "unbound", "depths": "brink", "shade": "umbra", "reaper": "longtable", "mamonfury": "wildfire",
	"blackring": "summons", "crono": "stardust", "mamon": "contempt", "trovao": "flight", "trent": "crossing", "fallen": "ward",
	"royal": "gate", "sirius": "audience", "marksman": "tower", "trickster": "mischief",
	"colray": "bout", "colkung": "bout", "colallan": "bout", "colconnor": "bout", "colbowie": "bout", "colclint": "bout", "colgracie": "bout", "colazrael": "bout",
	"wendigo": "hudson", "frogman": "swamp", "primordial": "winter",
}

const GOLD := Color(1.0, 0.78, 0.3)
const RED := Color(1.0, 0.12, 0.2)
const BLUE := Color(0.45, 0.72, 1.0)
const GREEN := Color(0.45, 1.0, 0.45)
const VIOLET := Color(0.7, 0.35, 1.0)

var game: Game
var boss: Boss
var info: Dictionary
var id := ""
var label := ""          # the heading in the HUD
var goal := ""           # what has to be done
var note := ""           # how it is going
var k := -1.0            # the meter, 0..1; below zero there is none
var meter_color := GOLD
var solo := false        # no boss: the opponents are the task's own
var complete := false
var failed := false
var defeat_text := ""
var t := 0.0
var targets: Array = []  # TaskTarget: things on the ground that can be struck
var minions: Array = []  # TaskMinion
var civs: Array = []     # TaskCivilian
var done := {}
var attacker: Hero       # who is striking, when a blow is being judged
var rng := RandomNumberGenerator.new()

static func make(foe: String) -> Task:
	if not FILES.has(foe):
		return null
	return load("res://scripts/tasks/%s.gd" % FILES[foe]).new()

func setup_task(g: Game, foe: String) -> void:
	game = g
	boss = g.boss
	id = foe
	info = g.bosses[foe]
	rng.seed = hash(foe)
	begin()
	if solo:
		boss.hidden = true
		boss.fig.visible = false
		boss.radius = 0.5
		boss.tall = 0.0

# ---- what a battle overrides ----
func begin() -> void:
	pass

func run(_dt: float) -> void:
	pass

## damage about to land on the boss (from any source); 0 refuses it
func filter(dmg: float, _heavy: bool, _clip: String) -> float:
	return dmg

## the boss cannot be brought below this while the objective is not done
func floor_hp() -> float:
	return 0.0

func took(_dmg: float, _heavy: bool, _clip: String) -> void:
	pass

func hero_hit(_h: Hero, _x: Dictionary) -> void:
	pass

func parried(_h: Hero, _x: Dictionary) -> void:
	pass

## true when the battle takes a blow on a hero for him (salt, and the like)
func wards(_h: Hero, _x: Dictionary) -> bool:
	return false

## false while something is still to be done after the boss falls
func may_win() -> bool:
	return true

## why the ultimate or a skill is refused now, or nothing
func seal(_what: String) -> String:
	return ""

# ---- once a frame ----
func step(dt: float) -> void:
	t += dt
	for m in minions.duplicate():
		m.step(dt)
		if m.gone:
			minions.erase(m)
			m.queue_free()
	for c in civs:
		c.step(dt)
	for o in targets.duplicate():
		o.step(dt)
		if o.gone:
			targets.erase(o)
			o.queue_free()
	run(dt)
	if solo:
		_place_boss(dt)

## nobody to fight: the hidden boss stands where the camera should look
func _place_boss(dt: float) -> void:
	var me: Hero = game.heroes[game.active]
	var best: Variant = null
	var far := 1e9
	for m: TaskMinion in minions:
		var d := m.position.distance_to(me.position)
		if m.alive() and d < far:
			far = d
			best = m.position
	if best == null:
		best = focus_point()
	boss.position = boss.position.lerp(Vector3(best.x, 0, best.z), 1.0 - exp(-4.0 * dt))

## where the eye goes when there is nobody left standing
func focus_point() -> Vector3:
	return Vector3.ZERO

# ---- the heroes and the things of the battle ----
func live_targets() -> Array:
	var out: Array = targets.filter(func(o): return o.open())
	for m: TaskMinion in minions:
		if m.alive():
			out.append(m)
	return out

## what this hero turns to: the vector given for the boss, or one to something nearer
func aim(h: Hero, to: Vector3) -> Vector3:
	var boss_d := INF if solo or not boss.ready_for_hits() else to.length()
	if boss.st == "broken" and boss_d < 3.0:
		return to
	var best := Vector3.ZERO
	var far := INF
	for o in live_targets():
		var v: Vector3 = h.flat(o.position)
		var d: float = maxf(0.1, v.length() - (o.radius - 0.5))
		var important: bool = o is TaskTarget and o.priority and d < 4.0
		if important:
			d -= 2.0
		if d < far:
			far = d
			best = v.normalized() * maxf(0.1, v.length() - (o.radius - 0.5))
	if far < boss_d - 0.3:
		return best
	if solo:
		return h.flat(boss.position)
	return to

## a blow of a hero: everything of the task in front of the blade is struck. True when the boss is not also reached
func strike(h: Hero, dmg: float, heavy: bool, clip: String) -> bool:
	var round_ := clip in ["skill", "slam"]
	var any := false
	for o in live_targets():
		var v: Vector3 = h.flat(o.position)
		var reach: float = o.radius - 0.5 + (4.0 if round_ else 2.9)
		if v.length() > reach or (not round_ and v.length() > 0.8 and h.forward().dot(v.normalized()) < 0.25):
			continue
		if o.hit(h, dmg, heavy, clip):
			any = true
			_feedback(h, o.position + Vector3(0, 1.1, 0), heavy)
	if solo:
		return true
	if not any:
		return false
	var d: Vector3 = h.flat(boss.position)
	return d.length() - (boss.radius - 0.5) > 2.7 or h.forward().dot(d.normalized()) < 0.25

func _feedback(h: Hero, at: Vector3, heavy: bool) -> void:
	Snd.play("hit_heavy" if heavy else "hit")
	game.combo += 1
	game.combo_t = 2.0
	h.energy = minf(100.0, h.energy + (4.0 if heavy else 2.0))
	game._burst(at, h.color, 0.55 if heavy else 0.32)
	game.shake = maxf(game.shake, 0.4 if heavy else 0.18)
	game.hold = maxi(game.hold, 5 if heavy else 2)

## the supreme takes everything standing
func ult(h: Hero) -> void:
	for o in live_targets():
		o.hit(h, 520.0, true, "ult")

func threat(h: Hero, base: Vector2) -> Vector2:
	if base.x >= 0.0:
		return base
	for m: TaskMinion in minions:
		var x := m.threat_to(h)
		if x.x >= 0.0:
			return x
	return base

## where a hero run by the computer should be, or null
func goal_spot(h: Hero) -> Variant:
	var o: Variant = want(h)
	if o != null:
		var p: Vector3 = o
		var from := h.position - p
		from.y = 0.0
		return p + from.normalized() * 1.0
	if solo:
		var best: Variant = null
		var far := 1e9
		for m: TaskMinion in minions:
			var d := m.position.distance_to(h.position)
			if m.alive() and d < far:
				far = d
				best = m.position + (h.position - m.position).normalized() * 1.3
		return best
	return null

## the thing to go to, if the objective has one now
func want(h: Hero) -> Variant:
	var best: Variant = null
	var far := 1e9
	for o in targets:
		if o.open() and o.priority:
			var d: float = o.position.distance_to(h.position)
			if d < far:
				far = d
				best = o.position
	return best

# ---- helpers for the battles ----
func once(key: String, at: float) -> bool:
	if t >= at and not done.has(key):
		done[key] = true
		return true
	return false

func say(text: String, color := GOLD, time := 1.6) -> void:
	game.announce(text, color, time)

func fx() -> Fx:
	var f := Fx.new()
	game.add_child(f)
	return f

func target(at: Vector3, kind: String, hp: float, color := GOLD) -> TaskTarget:
	var o := TaskTarget.new()
	add_child(o)
	o.build(game, kind, hp, color)
	o.position = inside(at)
	targets.append(o)
	return o

func minion(foe: String, at: Vector3, hp := 170.0, walk_to: Variant = null) -> TaskMinion:
	var m := TaskMinion.new()
	add_child(m)
	m.build(game, foe, game.bosses[foe], hp)
	m.position = at
	m.goal = walk_to if walk_to != null else at
	minions.append(m)
	return m

func civilian(at: Vector3, look := 0) -> TaskCivilian:
	var c := TaskCivilian.new()
	add_child(c)
	c.build(game, look)
	c.position = at
	civs.append(c)
	return c

func inside(p: Vector3, margin := 1.6) -> Vector3:
	var f := Vector2(p.x, p.z)
	if f.length() > game.arena.radius - margin:
		f = f.normalized() * (game.arena.radius - margin)
	return Vector3(f.x, 0, f.y)

func around(a: float, r: float) -> Vector3:
	return Vector3(sin(a), 0, cos(a)) * minf(r, game.arena.radius - 1.6)

func random_spot(min_r := 2.0, max_r := 9.0) -> Vector3:
	return around(rng.randf() * TAU, rng.randf_range(min_r, max_r))

## blows of the task itself on a hero: parryable 'p' or only dodged 'r'. dmg as the web game counts it
func hurt(h: Hero, dmg: float, from: Vector3, kind := "r") -> bool:
	if not h.alive():
		return false
	return game.boss_hits(h, {"kind": kind, "dmg": dmg / 1.5, "from": from})

## damage that bites through without knocking about (cold, flames): never the last of the life
func burn(h: Hero, dmg: float) -> void:
	if h.alive():
		h.hp = maxf(1.0, h.hp - dmg)

## the boss reels
func stun_boss(posture := 100.0) -> void:
	if boss.st in ["intro", "phase", "die", "broken", "air"]:
		return
	boss.posture = minf(100.0, boss.posture + posture)
	if boss.posture >= 100.0:
		boss.atk = ""
		boss.stagger()
	else:
		boss.atk = ""
		boss.set_state("recoil", "recoil")

## damage of the objective on the boss, past whatever guards him
func wound(dmg: float) -> void:
	if boss.st == "die":
		return
	boss.hp = maxf(maxf(1.0, floor_hp()), boss.hp - dmg)

func win() -> void:
	complete = true

func lose(text: String) -> void:
	failed = true
	defeat_text = text

func finish() -> void:
	for m in minions:
		m.queue_free()
	minions.clear()
