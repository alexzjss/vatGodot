extends Task
# Module T: lead his charge into the chains. Every chain that brings him down breaks a shackle; while he is bound
# to all four he cannot be finished

var chains: Array = []   # {a, b, mesh, rest}
var bonds := 4
var lure := 9.0

func begin() -> void:
	label = "OS GRILHÕES"
	goal = "Atraia a investida dele para as correntes"
	meter_color = Color(1.0, 0.55, 0.3)
	var r := 5.2
	var pts := [Vector3(-r, 0, -r), Vector3(r, 0, -r), Vector3(r, 0, r), Vector3(-r, 0, r)]
	for i in 4:
		var a: Vector3 = pts[i].lerp(pts[(i + 1) % 4], 0.15)
		var b: Vector3 = pts[i].lerp(pts[(i + 1) % 4], 0.85)
		var mesh := MeshInstance3D.new()
		var m := BoxMesh.new()
		m.size = Vector3(0.12, 0.12, a.distance_to(b))
		mesh.mesh = m
		mesh.material_override = Fx.glow(meter_color, 2.0)
		mesh.position = (a + b) * 0.5 + Vector3(0, 0.55, 0)
		mesh.basis = Basis.looking_at(b - a, Vector3.UP)
		add_child(mesh)
		for p in [a, b]:
			var post := target(p, "pylon", 99.0, meter_color)
			post.active = false
			post.priority = false
			post.bar = false
			post.body.scale = Vector3(0.6, 0.6, 0.6)
			post.ring.scale = Vector3.ZERO
		chains.append({"a": a, "b": b, "mesh": mesh, "rest": 0.0})

func floor_hp() -> float:
	return boss.max_hp * 0.2 if bonds > 0 else 0.0

func filter(dmg: float, _heavy: bool, _clip: String) -> float:
	return dmg if boss.st == "broken" or bonds == 0 else dmg * 0.7

static func _gap(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var u := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return Vector2(p.x - a.x - ab.x * u, p.z - a.z - ab.z * u).length()

func run(dt: float) -> void:
	for c in chains:
		c.rest -= dt
		c.mesh.visible = c.rest <= 0.0
	k = bonds / 4.0
	note = "%d grilhões" % bonds
	lure -= dt
	if lure < 0.0 and boss.st == "idle" and boss.attacks.has("charge"):
		lure = 11.0
		boss.target = game.heroes[game.active]
		boss.start("charge")
		say("ELE VAI INVESTIR: PONHA UMA CORRENTE ENTRE VOCÊS", Color(1.0, 0.7, 0.4), 1.6)
	if boss.charges > 0 and boss.charge_t >= 0.0:
		for c in chains:
			if c.rest <= 0.0 and _gap(boss.position, c.a, c.b) < 0.8:
				_fall(c)
				return

func _fall(c: Dictionary) -> void:
	c.rest = 12.0
	boss.charges = 0
	bonds = maxi(0, bonds - 1)
	game.note("chain_fall")
	var f := fx()
	f.impact(boss.position + Vector3(0, 0.8, 0), meter_color, game.cam.position, 2.0)
	f.die(0.4, 0.1)
	game.shake = 1.0
	say("A CORRENTE O DERRUBA! (%d de 4)" % (4 - bonds), GOLD, 1.6)
	boss.posture = 100.0
	boss.atk = ""
	boss.stagger()

## the computer's heroes get a chain between themselves and him
func want(h: Hero) -> Variant:
	if bonds == 0 or h != game.heroes[game.active] or boss.st == "broken" or boss.hp > floor_hp() + 1.0 and boss.st != "attack":
		return null
	var best: Variant = null
	var far := 1e9
	for c in chains:
		var mid: Vector3 = (c.a + c.b) * 0.5
		var spot := mid + (mid - boss.position).normalized() * 2.0
		if c.rest <= 0.0 and spot.distance_to(h.position) < far:
			far = spot.distance_to(h.position)
			best = inside(spot, 2.0)
	return best

func goal_spot(h: Hero) -> Variant:
	return want(h)
