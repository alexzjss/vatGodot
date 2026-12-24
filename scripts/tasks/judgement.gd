extends Task
# Cronos in the stadium, three dangers at once: the gate charges (strike a lightning rod to bleed it), three caged
# towers (break the locks and the pupils strike back), and him

var rods: Array = []
var rod_t: Array = [0.0, 0.0]
var locks: Array = []
var freed := 0
var aid_t := 12.0

func begin() -> void:
	label = "O JUÍZO FINAL"
	goal = "Pare os três: os para-raios, as gaiolas e Cronos"
	meter_color = Color(0.75, 0.4, 1.0)
	k = 0.0
	for x in [-8.0, 8.0]:
		var o := target(Vector3(x, 0, 2.0), "rod", 2.0, BLUE)
		o.label = "Para-raio"
		o.bar = false
		o.priority = false
		o.broken.connect(_bleed.bind(rods.size()))
		rods.append(o)
	for i in 3:
		var o := target(around([PI, PI * 0.55, PI * 1.45][i], game.arena.radius - 2.5), "cage", 8.0, GOLD)
		o.label = "Gaiola"
		o.broken.connect(_free.bind(o))
		locks.append(o)

func floor_hp() -> float:
	return boss.max_hp * 0.15 if freed < 3 else 0.0

func _bleed(i: int) -> void:
	var o: TaskTarget = rods[i]
	o.active = false
	o.set_lit(false)
	rod_t[i] = 10.0
	k = maxf(0.0, k - 0.4)
	game.note("rod")
	var f := fx()
	f.bolt(o.position + Vector3(0, 12, 0), o.position + Vector3(0, 3, 0), BLUE, game.cam.position, 0.05, 0.4, 3)
	f.die(0.4, 0.1)
	Snd.play("thunder", 0.7)
	say("O PORTÃO SANGRA", BLUE, 1.0)

func _free(o: TaskTarget) -> void:
	freed += 1
	o.shatter()
	say("LIVRES! ELES REVIDAM (%d DE 3)" % freed, GOLD, 2.0)
	_volley()

func _volley() -> void:
	var f := fx()
	for i in 4:
		f.bolt(around(rng.randf() * TAU, 30.0) + Vector3(0, 8, 0), boss.position + Vector3(0, 1.8, 0), GOLD, game.cam.position, 0.03, 0.2, 0)
	f.die(0.35, 0.1)
	Snd.play("wave", 0.8)
	wound(boss.max_hp * 0.04)

func run(dt: float) -> void:
	for i in 2:
		if rod_t[i] > 0.0:
			rod_t[i] -= dt
			if rod_t[i] <= 0.0:
				rods[i].active = true
				rods[i].hp = rods[i].max_hp
				rods[i].set_lit(true)
	k = minf(1.0, k + dt / 32.0)
	note = "Gaiolas abertas: %d de 3" % freed
	if freed > 0:
		aid_t -= dt
		if aid_t < 0.0:
			aid_t = 16.0 - freed * 2.0
			_volley()
	if k >= 1.0:
		k = 0.0
		say("O PORTÃO JULGA", RED, 2.0)
		game.dark = 1.4
		for i in 14:
			game.hazards.zone(random_spot(0.0, 12.0), {"r": 2.0, "delay": 1.2 + i * 0.05, "dmg": 16.0, "col": "bolt"})
		boss.hp = minf(boss.max_hp, boss.hp + boss.max_hp * 0.06)

func want(h: Hero) -> Variant:
	if k > 0.6:
		for o: TaskTarget in rods:
			if o.open():
				return o.position
	if h.driven or h == game.heroes[game.active] or h.lane < 0.0:
		return super.want(h)
	return null
