extends TaskWaves
# the hall of the dome: two hundred outside, coming in a few at a time through the two gates

var side := 0

func setup_waves() -> void:
	label = "OS SOLDADOS"
	goal = "Segure o salão: eles só entram poucos de cada vez"
	waves = [{"list": many("muster", 12), "at": 4}]

func send() -> TaskMinion:
	side += 1
	var from := around(PI / 2 if side % 2 else -PI / 2, game.arena.radius - 1.6)
	return spawn(queue.pop_front(), from + Vector3(0, 0, rng.randf_range(-1.5, 1.5)))

func wave_run(_dt: float) -> void:
	note = "Restam %d" % left()
	k = float(left()) / total
	if once("tip", 1.5):
		say("DUZENTOS LÁ FORA. SÓ ENTRAM POUCOS DE CADA VEZ", Color(0.85, 0.85, 1.0), 2.4)
	if cleared:
		win()
