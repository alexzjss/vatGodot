extends TaskWaves
# Castle Machiavelli, the dungeons: two groups of halberdiers, the second one down the stair

func setup_waves() -> void:
	label = "OS GUARDAS"
	goal = "Derrube os alabardeiros. A alabarda alcança longe: apare e avance"
	waves = [
		{"list": many("castle", 3), "at": 3},
		{"list": many("castle", 4), "at": 3, "say": "MAIS DELES, NA ESCADA"},
	]

func wave_run(_dt: float) -> void:
	note = "Restam %d" % left()
	k = float(left()) / total
	if cleared:
		win()
