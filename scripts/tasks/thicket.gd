extends Task
# Gadreel: from the second phase the forest feeds him through roots, and he cannot fall while one lives.
# Cut them all: the healing stops, his guard goes, and the wood needs a while to grow them back

var roots: Array = []
var dry := 2.5

func begin() -> void:
	label = "REGENERAÇÃO"
	goal = "Corte-o da floresta"
	meter_color = Color(1.0, 0.2, 0.25)

func floor_hp() -> float:
	return boss.max_hp * 0.04 if not roots.is_empty() else 0.0

func run(dt: float) -> void:
	if boss.phase == 0:
		k = -1.0
		note = ""
		return
	if roots.is_empty():
		dry -= dt
		k = clampf(1.0 - dry / 16.0, 0.0, 1.0)
		note = "Cortado da floresta"
		if dry <= 0.0 and boss.st != "phase":
			sprout()
		return
	k = roots.size() / 3.0
	goal = "Corte as raízes: ele se cura enquanto elas vivem"
	note = "Corte %d raízes" % roots.size()
	if not boss.st in ["die", "broken", "phase"]:
		var top: float = boss.max_hp * [1.0, 0.66, 0.33][boss.phase]
		boss.hp = maxf(boss.hp, minf(top, boss.hp + 45.0 * roots.size() * dt))

func sprout() -> void:
	var a0 := rng.randf() * TAU
	for i in 3:
		var o := target(around(a0 + TAU * i / 3.0, 7.0), "root", 4.0, Color(1.0, 0.2, 0.2))
		o.label = "Raiz"
		o.broken.connect(_cut.bind(o))
		roots.append(o)
	Snd.play("splash")
	game.shake = 0.6
	say("A FLORESTA O ALIMENTA: CORTE AS RAÍZES", Color(1.0, 0.55, 0.6), 2.0)

func _cut(o: TaskTarget) -> void:
	roots.erase(o)
	o.shatter()
	wound(boss.max_hp * 0.03)
	if roots.is_empty():
		dry = 16.0
		game.note("roots_cut")
		say("CORTADO DA FLORESTA", GOLD, 1.6)
		stun_boss(100.0)
	else:
		say("FALTAM %d" % roots.size(), GOLD, 1.0)
