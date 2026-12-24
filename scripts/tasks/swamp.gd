extends Task
# Frogman in the flooded hollow: when the water hums, get onto a deck

var decks: Array = []
var hum_t := 11.0
var humming := -1.0

func begin() -> void:
	label = "A ÁGUA"
	goal = "Quando a água zumbir, suba num deque"
	meter_color = Color(0.7, 0.55, 1.0)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.3, 0.19, 0.11)
	wood.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	for p in [Vector3(-5.5, 0, 0), Vector3(5.5, 0, 0), Vector3(0, 0, 6.0)]:
		var d := MeshInstance3D.new()
		var m := CylinderMesh.new()
		m.top_radius = 2.2
		m.bottom_radius = 2.3
		m.height = 0.08
		d.mesh = m
		d.material_override = wood
		d.position = inside(p, 2.6) + Vector3(0, 0.03, 0)
		add_child(d)
		decks.append(d)

func on_deck(h: Hero) -> bool:
	return decks.any(func(d): return Vector2(h.position.x - d.position.x, h.position.z - d.position.z).length() < 2.3)

func run(dt: float) -> void:
	if humming < 0.0:
		hum_t -= dt
		k = clampf(1.0 - hum_t / 11.0, 0.0, 1.0)
		note = ""
		if hum_t < 0.0 and boss.st != "die":
			humming = 0.0
			say("A ÁGUA ZUMBE: SUBA NUM DEQUE!", meter_color, 2.0)
			Snd.play("tell_red")
		return
	humming += dt
	k = humming / 2.4
	note = "Zumbindo"
	if randf() < dt * 25.0:
		var f := fx()
		var p := random_spot(1.0, 12.0)
		f.bolt(p + Vector3(0, 0.05, 0), p + Vector3(rng.randf_range(-2, 2), 0.3, rng.randf_range(-2, 2)), meter_color, game.cam.position, 0.02, 0.2, 1)
		f.die(0.15, 0.05)
	if humming >= 2.4:
		humming = -1.0
		hum_t = rng.randf_range(11.0, 15.0)
		Snd.play("thunder")
		game.shake = 0.7
		for h: Hero in game.heroes:
			if not on_deck(h):
				hurt(h, 22.0, h.position + Vector3(0.1, 0, 0))

func want(h: Hero) -> Variant:
	if humming < 0.0 or on_deck(h):
		return null
	var best: Vector3 = decks[0].position
	for d in decks:
		if h.position.distance_to(d.position) < h.position.distance_to(best):
			best = d.position
	return Vector3(best.x, 0, best.z)
