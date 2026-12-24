extends "res://scripts/tasks/reaping.gd"
# the long table: salt rings keep the blood out, three times each; the lantern goes out and he strikes from the dark

var salts: Array = []  # {p, hp, node}
var dark_t := 18.0

func begin() -> void:
	label = "BARULHO"
	goal = "Fique parado quando ele escutar. O sal segura o sangue três vezes"
	meter_color = Color(1.0, 0.65, 0.6)
	for i in 3:
		var p := around(PI / 3 + TAU * i / 3.0, 6.0)
		var f := fx()
		f.position = p
		f.disc(1.6, Color(0.85, 0.9, 1.0), 0.5)
		salts.append({"p": p, "hp": 3, "node": f})

func wards(h: Hero, x: Dictionary) -> bool:
	if x.kind != "r":
		return false
	for s in salts:
		if s.hp > 0 and Vector2(h.position.x - s.p.x, h.position.z - s.p.z).length() < 1.6:
			s.hp -= 1
			game.note("salt")
			h.mercy = 0.8
			Snd.play("parry", 0.4)
			say("O SAL SEGUROU" if s.hp > 0 else "O SAL ACABOU", Color(0.9, 0.92, 1.0), 0.9)
			if s.hp == 0:
				s.node.die(0.4)
			return true
	return false

func run(dt: float) -> void:
	noise(dt)
	dark_t -= dt
	if dark_t < 0.0 and boss.st == "idle":
		dark_t = rng.randf_range(20.0, 28.0)
		game.dark = 3.0
		say("A LANTERNA APAGOU: OUÇA OS PASSOS", Color(0.8, 0.7, 1.0), 1.6)
		var me: Hero = game.heroes[game.active]
		boss._blink(inside(me.position - me.forward() * 2.6, 2.0))
		boss.wait = boss.t + 1.6

func may_win() -> bool:
	return true
