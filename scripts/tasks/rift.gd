extends Task
# the Hooded One: no honour. He hides behind somebody from the camp. Whoever strikes him then loses them; hold,
# count the three ticks, and parry the knife that comes for your back

var calm := 14.0
var hostage: TaskCivilian
var clock := 0.0
var ticks := 0
var lost := 0

func begin() -> void:
	label = "OS RELÓGIOS"
	goal = "Escute os relógios. Com um refém, não ataque: apare a facada nas costas"
	for i in 4:
		civilian(around(PI / 4 + PI / 2 * i, 9.5), i)

func run(dt: float) -> void:
	for c in civs:
		c.ring.visible = not c.lost
	if hostage == null:
		calm -= dt
		var free := civs.filter(func(c): return not c.lost)
		k = clampf(1.0 - calm / 14.0, 0.0, 1.0)
		note = "Gente do acampamento: %d de %d" % [free.size(), civs.size()]
		if calm < 0.0 and boss.st == "idle" and not free.is_empty():
			hostage = free.pick_random()
			var away := -boss.flat(game.heroes[game.active].position).normalized()
			boss._blink(inside(game.heroes[game.active].position + away * 6.0, 2.5))
			hostage.position = boss.position + boss.forward() * 0.9
			hostage.st = "plead"
			boss.st = "scene"
			boss.loop("idle")
			clock = 0.0
			ticks = 0
			say("ELE TEM UM REFÉM: NÃO ATAQUE", Color(1.0, 0.55, 0.6), 2.0)
		return
	if boss.st != "scene":
		_release()
		return
	clock += dt
	boss.face(boss.flat(game.heroes[game.active].position), dt, 8.0)
	hostage.position = boss.position + boss.forward() * 0.9
	k = clampf(clock / 3.2, 0.0, 1.0)
	note = "TIQUE " + "| ".repeat(ticks)
	if ticks < 3 and clock > 0.8 + ticks * 0.8:
		ticks += 1
		Snd.play("tell", 0.9, 0.0)
	if clock < 3.2:
		return
	var h: Hero = game.heroes[game.active]
	boss._blink(h.position - h.forward() * 1.6)
	_release()
	boss.set_state("recoil", "recoil")
	var used := hurt(h, 24.0, boss.position, "p")
	if used and h.st == "parry":
		say("ELE NÃO ESPERAVA POR ISSO", GOLD, 1.4)
		wound(boss.max_hp * 0.07)
		boss.posture = 100.0
		boss.stagger()

func _release() -> void:
	if hostage == null:
		return
	if not hostage.lost:
		hostage.position = around(rng.randf() * TAU, 9.5)
		hostage.st = "cower"
	hostage = null
	calm = rng.randf_range(14.0, 18.0)
	if boss.st == "scene":
		boss.rest(0.5)

func took(_dmg: float, _heavy: bool, _clip: String) -> void:
	if hostage and clock > 0.6:
		hostage.fall()
		lost += 1
		say("O REFÉM SE FOI", RED, 1.4)
		_release()
		if civs.all(func(c): return c.lost):
			lose("Não sobrou ninguém no acampamento")

## the computer's heroes keep their blades down
func want(h: Hero) -> Variant:
	if hostage == null:
		return null
	return h.position + (h.position - boss.position).normalized() * 3.0

func aim(h: Hero, to: Vector3) -> Vector3:
	if hostage and not h.driven and h != game.heroes[game.active]:
		return to.normalized() * 6.0
	return to
