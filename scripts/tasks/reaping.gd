extends Task
# Azazel on the tower. He listens: moving while he does brings the roots under your feet. Three bells come down
# while the choir sings: a blow rings one and draws the blood to it, a heavy blow tears it loose and sends it at him.
# Beaten, he brings the tower down: run for the way out

var loud := 0.0
var bells: Array = []
var bell_t := 16.0
var muffled := 0.0
var exit_at := Vector3.ZERO
var escape := -1.0
var fall_t := 0.0

const LISTEN := ["hunt", "choke", "choir", "roots"]

func begin() -> void:
	label = "SILÊNCIO"
	goal = "Quando ele escutar, pare. Um golpe pesado joga os sinos nele"
	meter_color = Color(1.0, 0.65, 0.6)

func listening() -> bool:
	return boss.st == "attack" and boss.atk in LISTEN

func noise(dt: float) -> void:
	var me: Hero = game.heroes[game.active]
	var noisy := me.st in ["attack", "air", "skill", "dodge"] or (me.st == "move" and me.wish.length() > 0.3)
	loud = clampf(loud + dt * (1.6 if noisy else -2.5), 0.0, 1.0)
	muffled -= dt
	note = "Ele está escutando" if listening() else "Quieto" if loud < 0.3 else "Ouvido"
	k = loud
	if listening() and loud >= 1.0 and muffled <= 0.0:
		muffled = 1.1
		loud = 0.5
		game.hazards.zone(me.position, {"r": 1.4, "delay": 0.66, "dmg": 14.0, "col": "blood"})

func hang_bells() -> void:
	var a0 := rng.randf() * TAU
	for i in 3:
		var o := target(around(a0 + TAU * i / 3.0, 5.5), "bell", 9.0, GOLD)
		o.bar = false
		o.label = "Sino"
		o.struck.connect(_ring.bind(o))
		bells.append(o)
	say("OS SINOS DESCERAM: UM GOLPE PESADO OS JOGA NELE", GOLD, 2.0)
	Snd.play("parry", 0.6)

func _ring(_h: Hero, heavy: bool, o: TaskTarget) -> void:
	o.hp = o.max_hp
	Snd.play("parry", 0.8)
	var f := fx()
	f.ring(o.position, 2.0, GOLD)
	f.die(0.5)
	if not heavy:
		muffled = 2.2
		return
	var b := fx()
	b.bolt(o.position + Vector3(0, 1.5, 0), boss.position + Vector3(0, 1.4, 0), GOLD, game.cam.position, 0.08, 0.1, 2)
	b.die(0.35, 0.1)
	bells.erase(o)
	o.shatter()
	game.note("bell_thrown")
	wound(boss.max_hp * 0.03)
	stun_boss(34.0)

func run(dt: float) -> void:
	if boss.st == "die":
		_flee(dt)
		return
	noise(dt)
	if bells.is_empty():
		bell_t -= dt * (3.0 if boss.st == "attack" and boss.atk == "choir" else 1.0)
		if bell_t <= 0.0:
			bell_t = 24.0
			hang_bells()

func may_win() -> bool:
	return complete

func _flee(dt: float) -> void:
	if escape < 0.0:
		escape = 14.0
		for o in bells:
			o.shatter()
		bells.clear()
		var me: Hero = game.heroes[game.active]
		var away := -me.position.normalized() if me.position.length() > 1.0 else Vector3.BACK
		exit_at = around(atan2(away.x, away.z), game.arena.radius - 2.0)
		var o := target(exit_at, "thread", 1.0, Color(0.5, 1.0, 0.9))
		o.active = false
		o.priority = false
		o.bar = false
		o.label = "SAÍDA"
		label = "FUJA!"
		goal = "A torre está desabando: corra até a saída"
		meter_color = RED
		say("NINGUÉM SAI DESTA TORRE!", RED, 2.0)
		Snd.play("roar")
	if complete:
		return
	escape -= dt
	fall_t -= dt
	k = escape / 14.0
	note = "%d s" % ceili(escape)
	game.shake = maxf(game.shake, 0.2)
	if fall_t <= 0.0:
		fall_t = 0.55
		var me: Hero = game.heroes[game.active]
		game.hazards.zone(me.position + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3)), {"r": 1.5, "delay": 0.8, "dmg": 10.0, "col": "rock"})
	for h: Hero in game.heroes:
		if h.alive() and h.position.distance_to(exit_at) < 1.6 and h == game.heroes[game.active]:
			say("FORA DA TORRE", GOLD, 1.5)
			win()
	if escape <= 0.0:
		lose("A torre desabou")

func want(_h: Hero) -> Variant:
	if escape > 0.0:
		return exit_at
	return null

## the way out is walked on, not stood beside
func goal_spot(h: Hero) -> Variant:
	if escape > 0.0:
		return exit_at
	return super.goal_spot(h)
