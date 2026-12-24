extends Task
# the gate of the castle: the Royal Guard and the Executioner, together. Both have to fall

var axe: TaskMinion

func begin() -> void:
	label = "O PORTÃO"
	goal = "Dois o guardam: derrube o Guarda e o Carrasco"
	boss.max_hp *= 0.75
	boss.hp = boss.max_hp
	axe = minion("headsman", Vector3(3.5, 0, -6.0), 2600.0, Vector3(3.2, 0, -4.0))
	axe.wait = 3.0

func may_win() -> bool:
	return not axe_alive()

func axe_alive() -> bool:
	return is_instance_valid(axe) and axe.alive()

func run(_dt: float) -> void:
	k = axe.hp / axe.max_hp if axe_alive() else 0.0
	note = "Carrasco" if axe_alive() else "Resta um"
	if boss.st == "die" and axe_alive():
		goal = "Falta o Carrasco"
