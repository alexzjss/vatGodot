extends TaskWaves
# Appel-Kai, the parade: walk beside the open car down the avenue. A marksman fires from the roofs (stand on the
# gold mark and parry as the ring closes), and men with black eyes come out of the crowd

const ROUTE := 70.0
var car: Node3D
var regent: TaskCivilian
var car_hp := 1.0
var dist := 0.0
var raids := [[14.0, 3], [34.0, 4], [54.0, 5]]
var shot_t := 7.0
var shot := {}
var calm := 4.0
var from_z := 0.0
var to_z := 0.0

func setup_waves() -> void:
	label = "A PARADA"
	goal = "Escolte a regente até a prefeitura"
	waves = [{"list": [], "at": 3}]
	from_z = game.arena.radius * 0.55
	to_z = -game.arena.radius * 0.55
	car = Node3D.new()
	add_child(car)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.1, 0.03, 0.06)
	paint.metallic = 0.6
	paint.roughness = 0.3
	for p in [[Vector3(1.7, 0.6, 3.2), Vector3(0, 0.65, 0)], [Vector3(1.6, 0.35, 0.9), Vector3(0, 1.1, 1.1)]]:
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = p[0]
		mi.mesh = b
		mi.material_override = paint
		mi.position = p[1]
		car.add_child(mi)
	for i in 4:
		var w := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.42
		cm.bottom_radius = 0.42
		cm.height = 0.3
		w.mesh = cm
		w.rotation.z = PI / 2
		w.position = Vector3(-0.9 if i % 2 else 0.9, 0.42, 1.05 if i < 2 else -1.05)
		var tyre := StandardMaterial3D.new()
		tyre.albedo_color = Color(0.02, 0.02, 0.025)
		w.material_override = tyre
		car.add_child(w)
	regent = TaskCivilian.new()
	car.add_child(regent)
	regent.build(game, 3)
	regent.position.y = 0.7
	regent.ring.visible = false
	regent.st = "stand"
	car.position = Vector3(2.8, 0, from_z)
	for h: Hero in game.heroes:
		h.position.x -= 0.5

func progress() -> float:
	return clampf(dist / ROUTE, 0.0, 1.0)

func wave_run(dt: float) -> void:
	regent.step(dt)
	regent.ring.visible = false
	var fighting := live() > 0 or not queue.is_empty()
	if not fighting:
		dist += dt * 1.35
	car.position.z = lerpf(from_z, to_z, progress())
	if not raids.is_empty() and dist >= raids[0][0]:
		var r: Array = raids.pop_front()
		queue = many("procession", r[1])
		gap = 0.0
		say("PARE O CARRO!" if raids.size() == 2 else "MAIS DELES NA MULTIDÃO", Color(1.0, 0.85, 0.55), 2.0)
	_shots(dt)
	calm -= dt
	if calm < 0.0 and live() > 1:
		var free := minions.filter(func(m): return m.alive() and m.st == "idle" and m.job.is_empty())
		if not free.is_empty():
			calm = 7.0
			var m: TaskMinion = free.pick_random()
			m.job = {"at": car, "reach": 2.2, "time": 1.8, "done": _club}
			say("UM DELES VAI PARA O CARRO", Color(1.0, 0.55, 0.6), 1.3)
	k = car_hp
	meter_color = Color(1.0, 0.45, 0.55)
	note = "Regente %d%%   Caminho %d%%" % [int(car_hp * 100), int(progress() * 100)]
	cleared = false
	if car_hp <= 0.0:
		lose("A regente caiu")
	elif progress() >= 1.0 and not fighting:
		win()

func _shots(dt: float) -> void:
	if shot.is_empty():
		shot_t -= dt
		if shot_t < 0.0:
			var at := inside(car.position + Vector3(-2.6, 0, rng.randf_range(-1.5, 1.5)), 2.0)
			shot = {"at": at, "t": 0.0, "time": 2.0 if once("first_shot", 0.0) else 1.5}
			var f := fx()
			f.position = at
			f.disc(0.9, GOLD, shot.time)
			f.die(0.2, shot.time)
			Snd.play("tell_red", 0.6)
			say("TIRO NO TELHADO: FIQUE NA MARCA E APARE", GOLD, 1.5)
		return
	shot.t += dt
	if shot.t < shot.time:
		return
	var roof := Vector3(-game.arena.radius, 7.0, shot.at.z - 3.0)
	var turned := false
	for h: Hero in game.heroes:
		var near: bool = h.alive() and h.position.distance_to(shot.at) < 1.3
		if near and (h.parry_t <= 0.4 or (not h.driven and randf() < 0.85)):
			turned = true
			h.set_state("parry", "parryHit", 0.02)
			break
	var f := fx()
	var end: Vector3 = shot.at + Vector3(0, 1.2, 0) if turned else car.position + Vector3(0, 1.4, 0)
	f.bolt(roof, end, GOLD, game.cam.position, 0.03, 0.02, 0)
	f.die(0.2, 0.08)
	if turned:
		Snd.play("parry")
		game.note("shot_turned")
		say("DESVIADO!", GOLD, 0.8)
	else:
		Snd.play("boom", 0.6)
		car_hp = maxf(0.0, car_hp - 0.12)
		say("A REGENTE FOI ATINGIDA", RED, 1.2)
	shot = {}
	shot_t = rng.randf_range(6.0, 9.0)

func _club(_m: TaskMinion) -> void:
	car_hp = maxf(0.0, car_hp - 0.14)
	game.shake = maxf(game.shake, 0.4)
	Snd.play("hurt")
	say("A REGENTE FOI GOLPEADA", RED, 1.2)

func send() -> TaskMinion:
	var s := -1.0 if rng.randf() < 0.5 else 1.0
	var z := car.position.z + rng.randf_range(-5.0, 5.0)
	var from := inside(Vector3(s * (game.arena.radius - 1.6), 0, z))
	return spawn(queue.pop_front(), from, from * 0.7)

func want(h: Hero) -> Variant:
	if not shot.is_empty() and h == game.heroes[game.active]:
		return shot.at
	for m: TaskMinion in minions:
		if m.alive() and not m.job.is_empty():
			return m.position
	return super.want(h)

func focus_point() -> Vector3:
	return car.position + Vector3(0, 0, -4)
