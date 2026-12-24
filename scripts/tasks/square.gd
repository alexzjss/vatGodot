extends TaskWaves
# the city square: the guard with their shields, and the people they were counting. A guard who turns from the
# hero is going for one of them: any blow stops him. A guard down frees somebody to run

const DOOR_A := 0.0
var folk: Array = []
var calm := 6.0
var saved := 0
var door := Vector3.ZERO

func setup_waves() -> void:
	label = "OS CIDADÃOS"
	goal = "Derrote a Guarda e não deixe que cheguem aos cidadãos"
	shields = true
	waves = [{"list": many("square", 8), "at": 3}]
	door = around(PI, 30.0)
	var places := [Vector3(-6.0, 0, -2.0), Vector3(6.2, 0, -1.0), Vector3(-4.0, 0, 6.0), Vector3(5.0, 0, 5.0)]
	for i in places.size():
		civilian(inside(places[i], 2.0), i)
	var f := fx()
	f.position = door
	f.disc(1.3, Color(0.3, 1.0, 0.5), 0.5)

func held() -> Array:
	return civs.filter(func(c): return c.held())

func down(m: TaskMinion) -> void:
	super.down(m)
	var free := held()
	if not free.is_empty():
		free.sort_custom(func(a, b): return a.position.distance_to(m.position) < b.position.distance_to(m.position))
		free[0].flee(door)

func wave_run(dt: float) -> void:
	calm -= dt
	var lost := civs.filter(func(c): return c.lost).size()
	saved = civs.filter(func(c): return c.away).size()
	if calm < 0.0 and live() >= 1:
		var free := minions.filter(func(m): return m.alive() and m.st == "idle" and m.job.is_empty())
		var prey := held()
		if not free.is_empty() and not prey.is_empty():
			calm = 8.0
			var m: TaskMinion = free.pick_random()
			var c: TaskCivilian = prey.pick_random()
			c.st = "plead"
			m.job = {"at": c, "reach": 1.5, "time": 2.0, "done": _strike_civ.bind(c), "stopped": _saved.bind(c)}
			say("UM GUARDA VAI ATRÁS DE UM CIDADÃO", Color(1.0, 0.55, 0.6), 1.4)
	note = "%d a salvo, %d perdidos, %d na praça   —   guardas: %d" % [saved, lost, civs.size() - saved - lost, left()]
	k = float(civs.size() - lost) / civs.size()
	meter_color = Color(0.4, 1.0, 0.6)
	if lost == civs.size():
		lose("Não sobrou ninguém para salvar")
	if cleared:
		for c in held():
			c.flee(door)
		if civs.all(func(c): return c.away or c.lost):
			win()

func _strike_civ(_m: TaskMinion, c: TaskCivilian) -> void:
	if c.held():
		c.fall()
		say("CIDADÃO PERDIDO", RED, 1.4)

func _saved(_m: TaskMinion, c: TaskCivilian) -> void:
	if c.held():
		say("CIDADÃO SALVO", GOLD, 1.2)
		c.flee(door)

## the computer's heroes go to whoever is after the people
func want(h: Hero) -> Variant:
	for m: TaskMinion in minions:
		if m.alive() and not m.job.is_empty():
			return m.position
	return super.want(h)
