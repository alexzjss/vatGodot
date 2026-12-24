extends Task
# the Red Giant: his armour has no weak place, and the last of his life does not come off. There, breaking his
# stance puts him on one knee long enough to reach the lance at the edge of the sand and send it at his face

var lance: TaskTarget
var floored := false

func begin() -> void:
	label = "A ARMADURA"
	goal = "Não há ponto fraco na armadura"
	meter_color = Color(1.0, 0.5, 0.15)
	lance = target(around(PI / 2, game.arena.radius - 3.0), "lance", 1.0, Color(1.0, 0.5, 0.1))
	lance.active = false
	lance.priority = false
	lance.bar = false
	lance.label = "Lança"
	lance.broken.connect(_throw)

func floor_hp() -> float:
	return boss.max_hp * 0.2

func filter(dmg: float, _heavy: bool, _clip: String) -> float:
	if not floored:
		return dmg
	if boss.st != "broken":
		boss.posture = minf(100.0, boss.posture + dmg * 0.14)
		if boss.posture >= 100.0:
			boss.stagger()
	return 0.0

func run(_dt: float) -> void:
	if complete:
		return
	if not floored:
		k = clampf((boss.hp - floor_hp()) / (boss.max_hp - floor_hp()), 0.0, 1.0)
		note = "Antes da lança"
		if boss.hp <= floor_hp() + 1.0 and not boss.st in ["phase", "die"]:
			floored = true
			goal = "Quebre a guarda, corra até a lança e golpeie para arremessar"
			say("NADA ATRAVESSA A ARMADURA: A LANÇA!", meter_color, 2.6)
			Snd.play("roar")
			boss.posture = 100.0
			boss.stagger()
		return
	k = boss.posture / 100.0
	var on := boss.st == "broken"
	note = "CORRA ATÉ A LANÇA!" if on else "Guarda dele (quebre com golpes e aparadas)"
	if on != lance.active:
		lance.active = on
		lance.priority = on
		if not on and boss.st != "die":
			boss.posture = 0.0
			say("ELE SE LEVANTOU: QUEBRE A GUARDA OUTRA VEZ", Color(1.0, 0.6, 0.55), 1.4)

func _throw() -> void:
	var head := boss.position + Vector3(0, 2.2 + boss.tall, 0)
	var f := fx()
	f.bolt(lance.position + Vector3(0, 3, 0), head, meter_color, game.cam.position, 0.12, 0.1, 3)
	f.impact(head, meter_color, game.cam.position, 2.5)
	f.die(0.6, 0.3)
	lance.shatter()
	Snd.play("boom")
	game.shake = 1.0
	game.lines = 1.0
	game.slow = 0.8
	say("A LANÇA ATRAVESSA O ROSTO", GOLD, 2.5)
	win()
	boss.hp = 0.0
	boss.atk = ""
	boss.set_state("die", "die", 0.1)

func want(_h: Hero) -> Variant:
	return lance.position if is_instance_valid(lance) and lance.active else null
