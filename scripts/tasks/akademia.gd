extends TaskWaves
# the courtyard of the school: its own pupils in three waves, the last one out of the four statues

func setup_waves() -> void:
	label = "O PÁTIO"
	goal = "Sobreviva às três ondas de alunos possuídos"
	waves = [
		{"list": many("akademia", 3), "at": 3},
		{"list": ["lancer", "akademia", "lancer", "akademia"], "at": 3, "say": "O ARSENAL ESTÁ ABERTO: LANÇAS"},
		{"list": ["cultist", "lancer", "cultist", "akademia", "cultist"], "at": 3, "say": "AS SERPENTES DE PEDRA ACORDAM"},
	]

func send() -> TaskMinion:
	if queue[0] != "cultist":
		return super.send()
	var a := PI / 4 + PI / 2 * rng.randi_range(0, 3)
	var at := around(a, game.arena.radius - 2.0)
	var m := spawn(queue.pop_front(), at, at * 0.7)
	var f := fx()
	f.position = at
	f.pillar(1.0, GREEN)
	f.die(0.4, 0.3)
	return m

func wave_run(_dt: float) -> void:
	note = "Onda %d de 3  —  restam %d" % [wave + 1, left()]
	k = float(left()) / total
	if cleared:
		win()
