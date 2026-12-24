extends Task
# the marksman does not want this. When he can fight no longer the hand that holds him shows: tear it out

var hand: TaskTarget

func begin() -> void:
	label = "A MENTE DELE"
	goal = "Liberte-o: ele não quer lutar"
	meter_color = Color(0.75, 0.45, 1.0)

func floor_hp() -> float:
	return boss.max_hp * 0.22

func filter(dmg: float, _heavy: bool, _clip: String) -> float:
	return 0.0 if hand else dmg

func run(_dt: float) -> void:
	if hand == null:
		k = clampf((boss.hp - floor_hp()) / (boss.max_hp - floor_hp()), 0.0, 1.0)
		note = "Presa"
		if boss.hp <= floor_hp() + 1.0 and not boss.st in ["phase", "die"]:
			hand = target(boss.position, "soul", 10.0, meter_color)
			hand.label = "A mão"
			hand.radius = 1.0
			hand.broken.connect(_free)
			boss.atk = ""
			boss.st = "scene"
			boss.loop("idle", 0.4)
			goal = "Arranque a mão que o segura"
			say("A MÃO APARECE NAS COSTAS DELE", meter_color, 2.4)
		return
	if boss.st == "die":
		return
	boss.st = "scene"
	hand.position = boss.position - boss.forward() * 0.9
	k = hand.hp / hand.max_hp

func _free() -> void:
	hand.shatter()
	say("LIVRE", GOLD, 2.6)
	win()
	boss.hp = 0.0
	boss.set_state("die", "die", 0.2)
