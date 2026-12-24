extends Task
# Omega on the tower, racing a summoning: the bar runs while he is left alone, and fast while he chants.
# Hitting him pushes it back; a heavy blow breaks the chant

var since := 0.0
var chant_t := 12.0
var chanting := -1.0
var poke := 0.0

func begin() -> void:
	label = "O RITUAL"
	goal = "Não o deixe em paz. Um golpe pesado quebra o cântico"
	meter_color = Color(0.3, 1.0, 0.7)
	k = 0.0

func run(dt: float) -> void:
	since += dt
	var helpless := boss.st in ["broken", "air", "recoil", "phase"]
	if chanting >= 0.0:
		chanting += dt
		if boss.st != "scene":
			chanting = -1.0
		else:
			boss.face(boss.flat(game.heroes[game.active].position), dt, 3.0)
			if chanting > 4.0:
				chanting = -1.0
				boss.rest(0.4)
	else:
		chant_t -= dt
		if chant_t < 0.0 and boss.st == "idle":
			chant_t = 17.0
			chanting = 0.0
			poke = 0.0
			boss.st = "scene"
			if boss.fig.anim.has_animation("chant"):
				boss.fig.anim.play("chant", 0.2)
			say("ELE ESTÁ RECITANDO: ATAQUE!", meter_color, 2.0)
			Snd.play("tell_red", 0.8)
	var rate := 0.0 if helpless else 1.0 / 16.0 if chanting >= 0.0 else 1.0 / 90.0 if since > 2.5 else 1.0 / 150.0
	k = minf(1.0, k + rate * dt)
	note = "Recitando" if chanting >= 0.0 else "Parado" if helpless else "Correndo"
	if k >= 1.0:
		lose("O ritual se completou")

func took(dmg: float, heavy: bool, _clip: String) -> void:
	since = 0.0
	k = maxf(0.0, k - dmg / 26000.0)
	if chanting >= 0.0:
		poke += dmg
		if heavy or poke > 90.0:
			chanting = -1.0
			k = maxf(0.0, k - 0.08)
			game.note("chant_broken")
			say("CÂNTICO QUEBRADO", meter_color, 1.4)
			boss.posture = minf(99.0, boss.posture + 14.0)
			boss.set_state("recoil", "recoil")
