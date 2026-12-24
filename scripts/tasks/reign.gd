extends Task
# The One: the square is full of people, and his eyes keep finding them. Stand beside the one inside the red circle:
# the beam comes to you, and a parry sends it back at him. Staying beside somebody lets them run

var door := Vector3.ZERO
var calm := 8.0
var prey: TaskCivilian
var aim_t := 0.0
var lead := {}

func begin() -> void:
	label = "OS CIDADÃOS"
	goal = "Proteja o povo: entre na frente do olhar e apare o raio de volta"
	meter_color = Color(0.4, 1.0, 0.6)
	door = around(PI, 30.0)
	var places := [Vector3(-7, 0, -1), Vector3(7, 0, -2), Vector3(-5, 0, 6), Vector3(6, 0, 5)]
	for i in places.size():
		civilian(inside(places[i], 2.0), i)

func run(dt: float) -> void:
	var lost := civs.filter(func(c): return c.lost).size()
	k = float(civs.size() - lost) / civs.size()
	note = "%d a salvo, %d perdidos" % [civs.filter(func(c): return c.away).size(), lost]
	# somebody kept company long enough runs for the door
	for c: TaskCivilian in civs:
		if c.held() and c != prey:
			var near := game.heroes.any(func(h): return h.alive() and h.position.distance_to(c.position) < 2.0)
			lead[c] = lead.get(c, 0.0) + dt if near else 0.0
			if lead[c] > 2.2:
				c.flee(door)
				say("CIDADÃO SALVO", GOLD, 1.0)
	if prey == null:
		calm -= dt
		var held := civs.filter(func(c): return c.held())
		if calm < 0.0 and not held.is_empty() and boss.st in ["idle", "attack"]:
			prey = held.pick_random()
			prey.st = "plead"
			aim_t = 2.6
			var f := fx()
			f.position = prey.position
			f.disc(1.8, RED, aim_t)
			f.die(0.2, aim_t)
			Snd.play("tell_red", 0.7)
			say("OS OLHOS DELE: FIQUE AO LADO E APARE", Color(1.0, 0.5, 0.55), 2.0)
		return
	aim_t -= dt
	if aim_t > 0.0:
		return
	var eyes := boss.position + Vector3(0, 1.75, 0)
	var shield: Hero = null
	for h: Hero in game.heroes:
		if h.alive() and h.position.distance_to(prey.position) < 1.8 and (shield == null or h.driven):
			shield = h
	var end := prey.position + Vector3(0, 1.1, 0) if shield == null else shield.position + Vector3(0, 1.2, 0)
	var f := fx()
	f.bolt(eyes, end, RED, game.cam.position, 0.05, 0.03, 0)
	f.die(0.3, 0.1)
	Snd.play("thunder", 0.6)
	if shield == null:
		prey.fall()
		say("CIDADÃO PERDIDO", RED, 1.4)
		if civs.all(func(c): return c.lost):
			lose("Não sobrou ninguém para salvar")
	elif shield.parry_t <= 0.45 or (not shield.driven and randf() < 0.6):
		shield.set_state("parry", "parryHit", 0.02)
		var back := fx()
		back.bolt(end, eyes, GOLD, game.cam.position, 0.06, 0.05, 1)
		back.die(0.3, 0.1)
		Snd.play("parry")
		game.note("beam_back")
		say("DE VOLTA PARA ELE!", GOLD, 1.0)
		wound(boss.max_hp * 0.04)
		stun_boss(45.0)
		prey.st = "cower"
	else:
		hurt(shield, 14.0, boss.position)
		prey.st = "cower"
	prey = null
	calm = rng.randf_range(8.0, 12.0)

func want(_h: Hero) -> Variant:
	return prey.position if prey else null
