extends Task
# the Wendigo Primordial, the long winter: the cold fills a bar away from the fires, and at the top it bites.
# He puts them out; stand by one to light it again

var fires: Array = []
var frost := 0.0
var snuff := 12.0

func begin() -> void:
	label = "O FRIO"
	goal = "Aqueça-se nas fogueiras e acenda as que ele apagar"
	meter_color = Color(0.55, 0.85, 1.0)
	for i in 3:
		var f := target(around(PI / 3 + TAU * i / 3.0, 7.0), "lamp", 99.0, Color(1.0, 0.55, 0.15))
		f.active = false
		f.priority = false
		f.bar = false
		f.label = "Fogueira"
		fires.append(f)

func tend(dt: float, radius := 3.6) -> bool:
	var me: Hero = game.heroes[game.active]
	var warm := false
	for f: TaskTarget in fires:
		var d := me.position.distance_to(f.position)
		if f.lit and d < radius:
			warm = true
		elif not f.lit and d < 2.0:
			f.shake = 0.1
			f.hp -= dt
			if f.hp <= 97.8:
				f.hp = 99.0
				f.set_lit(true)
				say("FOGUEIRA ACESA", GOLD, 1.0)
	return warm

func snuffing(dt: float, every: float) -> void:
	snuff -= dt
	var lit := fires.filter(func(f): return f.lit)
	if snuff < 0.0 and not lit.is_empty() and boss.st != "die":
		snuff = every
		var f: TaskTarget = lit.pick_random()
		f.set_lit(false)
		var e := fx()
		e.bolt(boss.position + Vector3(0, 2, 0), f.position + Vector3(0, 1.5, 0), Color(0.55, 0.85, 1.0), game.cam.position, 0.04, 0.3, 1)
		e.die(0.3, 0.1)
		say("UMA FOGUEIRA SE APAGA", meter_color, 1.2)

func run(dt: float) -> void:
	var warm := tend(dt)
	snuffing(dt, 11.0)
	frost = clampf(frost + dt * (-0.3 if warm else 0.05), 0.0, 1.0)
	k = frost
	note = "Aquecido" if warm else "Congelando"
	if frost >= 1.0:
		frost = 0.55
		for h: Hero in game.heroes:
			burn(h, 14.0)
		say("O FRIO MORDE", meter_color, 1.2)

func want(_h: Hero) -> Variant:
	for f: TaskTarget in fires:
		if not f.lit:
			return f.position
	if frost > 0.65:
		for f: TaskTarget in fires:
			if f.lit:
				return f.position
	return null
