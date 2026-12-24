extends TaskWaves
# Breach of the Eclipse, the camp: hold until the Moon reaches the Sun. Soldiers peel off to cut down the tower or
# kick out the fires; the cold fills a bar away from a burning fire, and at the top it bites

const TOTAL := 90.0
var tower: TaskTarget
var tower_hp := 1.0
var fires: Array = []
var frost := 0.0
var calm := 9.0
var clock := 0.0

func setup_waves() -> void:
	label = "O ECLIPSE"
	goal = "Aguente até o eclipse: defenda a torre e as fogueiras"
	waves = [{"list": many("camp", 60), "at": 3}]
	# the places of the scenery (the web camp): the foot of the watchtower and the three fires
	tower = target(Vector3(6.6, 0, -10.6), "mark", 99.0, Color(1.0, 0.8, 0.5))
	tower.active = false
	tower.priority = false
	tower.label = "Torre"
	for at in [Vector3(-5.86, 0, 4.19), Vector3(5.86, 0, 4.19), Vector3(0, 0, -6.0)]:
		var f := target(at, "fire", 99.0, Color(1.0, 0.55, 0.15))
		f.active = false
		f.priority = false
		f.bar = false
		fires.append(f)

func send() -> TaskMinion:
	var from := around([PI, PI * 0.62, PI * 1.38][rng.randi() % 3], game.arena.radius - 1.6)
	return spawn(queue.pop_front(), from)

func wave_run(dt: float) -> void:
	var phase := mini(2, int(clock / TOTAL * 3.0))
	clock += dt * (3.0 if live() == 0 and t > 3.0 else 1.0)
	waves[0].at = 3 + (phase if phase < 2 else 1)
	if phase > 0 and once("w%d" % phase, 0.0):
		say(["", "A LUZ ESTÁ INDO EMBORA", "É QUASE NOITE"][phase], Color(0.55, 0.9, 1.0), 2.2)
	game.dark = 0.0
	k = clampf(clock / TOTAL, 0.0, 1.0)
	meter_color = Color(0.55, 0.85, 1.0)
	calm -= dt
	if calm < 0.0:
		var free := minions.filter(func(m): return m.alive() and m.st == "idle" and m.job.is_empty())
		if free.size() > 1:
			calm = 9.0 - phase
			var m: TaskMinion = free.pick_random()
			var burning := fires.filter(func(f): return f.lit)
			if burning.size() > 1 and randf() < 0.4:
				var f: TaskTarget = burning.pick_random()
				m.job = {"at": f, "reach": 1.4, "time": 2.4, "done": _douse.bind(f)}
				say("UM DELES VAI APAGAR UMA FOGUEIRA", Color(1.0, 0.55, 0.6), 1.3)
			else:
				m.job = {"at": tower, "reach": 1.9, "time": 1.3, "keep": true, "done": _chop}
				say("UM DELES ESTÁ CORTANDO A TORRE", Color(1.0, 0.55, 0.6), 1.3)
	# the cold, and the warmth of a fire
	var me: Hero = game.heroes[game.active]
	var warm := false
	for f: TaskTarget in fires:
		if me.position.distance_to(f.position) < 3.6:
			if f.lit:
				warm = true
			elif me.position.distance_to(f.position) < 2.0:
				f.shake = 0.1
				f.hp -= dt
				if f.hp <= 97.5:
					f.hp = 99.0
					f.set_lit(true)
					say("FOGUEIRA ACESA", GOLD, 1.0)
	frost = clampf(frost + dt * (-0.3 if warm else 0.028 + phase * 0.012), 0.0, 1.0)
	if frost >= 1.0:
		frost = 0.55
		for h: Hero in game.heroes:
			burn(h, 14.0)
		say("O FRIO MORDE: VÁ PARA O FOGO", Color(0.55, 0.9, 1.0), 1.4)
	note = "Torre %d%%   Frio %d%%" % [int(tower_hp * 100), int(frost * 100)]
	queue = queue if queue.size() > 3 else many("camp", 30)
	if clock >= TOTAL:
		say("TOTALIDADE", Color(0.55, 0.9, 1.0), 2.0)
		win()

func _douse(_m: TaskMinion, f: TaskTarget) -> void:
	f.set_lit(false)

func _chop(_m: TaskMinion) -> void:
	tower_hp = maxf(0.0, tower_hp - 0.07)
	tower.shake = 0.3
	game.shake = maxf(game.shake, 0.2)
	Snd.play("boom", 0.4)
	if tower_hp <= 0.0:
		lose("A torre caiu")

func want(h: Hero) -> Variant:
	for m: TaskMinion in minions:
		if m.alive() and not m.job.is_empty():
			return m.position
	if frost > 0.6:
		for f: TaskTarget in fires:
			if f.lit:
				return f.position
	for f: TaskTarget in fires:
		if not f.lit:
			return f.position
	return super.want(h)

func focus_point() -> Vector3:
	return Vector3(0, 0, -5)
