extends Task
# the Trickster plays with you: moves you, shrinks you, puts the lights out, drops things

var next := 7.0
var small := 0.0
var shrunk: Hero

func begin() -> void:
	label = "TRAVESSURAS"
	goal = "Nada aqui é sério. Aguente"
	meter_color = Color(0.5, 1.0, 0.85)

func filter(dmg: float, _heavy: bool, _clip: String) -> float:
	return dmg * 0.6 if small > 0.0 else dmg

func run(dt: float) -> void:
	small -= dt
	if small <= 0.0 and shrunk:
		shrunk.fig.scale = Vector3.ONE
		shrunk = null
	next -= dt
	k = clampf(1.0 - next / 8.0, 0.0, 1.0)
	if next > 0.0 or boss.st in ["die", "intro", "phase"]:
		return
	next = rng.randf_range(6.0, 9.0)
	var me: Hero = game.heroes[game.active]
	var trick := rng.randi() % 4
	note = ["TROCA DE LUGAR!", "ENCOLHEU!", "QUEM APAGOU A LUZ?", "CUIDADO COM A CABEÇA!"][trick]
	say(note, meter_color, 1.6)
	Snd.play("vanish")
	match trick:
		0:
			var p := me.position
			me.position = Vector3(boss.position.x, 0, boss.position.z)
			boss._blink(p)
		1:
			shrunk = me
			me.fig.scale = Vector3.ONE * 0.55
			small = 6.0
		2:
			game.dark = 2.5
		3:
			for i in 6:
				game.hazards.zone(me.position + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3)) * float(i > 0), {"r": 1.3, "delay": 0.9 + i * 0.12, "dmg": 9.0, "col": "gold"})
