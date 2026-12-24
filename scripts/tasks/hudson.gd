extends "res://scripts/tasks/winter.gd"
# the Wendigo of the Hudson hunts in the dark: with two fires out or more he heals and shrugs off the blows

func begin() -> void:
	super.begin()
	label = "AS FOGUEIRAS"
	goal = "Mantenha duas fogueiras acesas: no escuro ele se cura"
	meter_color = Color(1.0, 0.6, 0.2)

func lit_count() -> int:
	return fires.filter(func(f): return f.lit).size()

func filter(dmg: float, _heavy: bool, _clip: String) -> float:
	return dmg if lit_count() >= 2 else dmg * 0.5

func run(dt: float) -> void:
	tend(dt)
	snuffing(dt, 10.0)
	k = lit_count() / 3.0
	note = "No escuro ele se cura" if lit_count() < 2 else "%d acesas" % lit_count()
	if lit_count() < 2 and boss.st != "die":
		boss.hp = minf(boss.max_hp, boss.hp + 30.0 * dt)

func want(_h: Hero) -> Variant:
	for f: TaskTarget in fires:
		if not f.lit and lit_count() < 2:
			return f.position
	return null
