extends Task
# Trent breathes through the helmet, and the breath is the clock of the fight: a heavy blow while he fills his
# lungs chokes it; left alone, what follows is far worse

var breath_t := 9.0
var breathing := -1.0

func begin() -> void:
	label = "A RESPIRAÇÃO"
	goal = "Um golpe pesado enquanto ele respira o sufoca"
	meter_color = Color(1.0, 0.35, 0.4)

func run(dt: float) -> void:
	if breathing >= 0.0:
		breathing += dt
		k = breathing / 1.8
		note = "Inspirando..."
		if boss.st != "scene":
			breathing = -1.0
		elif breathing >= 1.8:
			breathing = -1.0
			boss.rest(0.0)
			say("O CORTE PESADO!", RED, 1.0)
			game.hazards.ring(boss.position, {"v": 11.0, "max": 14.0, "dmg": 16.0, "col": "blood"})
			game.hazards.cone(boss.position, boss.yaw, {"r": 6.0, "a": 75.0, "delay": 0.7, "dmg": 24.0, "col": "blood"})
		return
	k = clampf(1.0 - breath_t / 11.0, 0.0, 1.0)
	note = ""
	breath_t -= dt
	if breath_t < 0.0 and boss.st == "idle":
		breath_t = 11.0
		breathing = 0.0
		boss.st = "scene"
		boss.loop("idle", 0.4)
		Snd.play("tell_red", 0.8)
		say("ELE ENCHE OS PULMÕES: GOLPE PESADO!", meter_color, 1.6)

func took(_dmg: float, heavy: bool, _clip: String) -> void:
	if breathing >= 0.0 and heavy:
		breathing = -1.0
		game.note("choked")
		say("SUFOCADO", GOLD, 1.4)
		boss.posture = 100.0
		boss.stagger()
