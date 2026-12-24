extends Task
# the chained guardian of the Styx: four chains. Break his stance, then strike the lit post to haul on it.
# Each chain pulled leaves its word in your blows; the fourth tears his arms off

var posts: Array = []
var chains: Array = []
var pulled := 0
var window := 0.0

func begin() -> void:
	label = "AS QUATRO CORRENTES"
	goal = "Quebre a guarda dele e golpeie o poste aceso para puxar a corrente"
	meter_color = Color(1.0, 0.6, 0.25)
	for i in 4:
		var o := target(around(PI / 4 + PI / 2 * i, game.arena.radius - 3.0), "post", 6.0, Color(1.0, 0.45, 0.12))
		o.active = false
		o.set_lit(false)
		o.label = "Corrente"
		o.broken.connect(_pull.bind(o))
		posts.append(o)
		var c := MeshInstance3D.new()
		var m := CylinderMesh.new()
		m.top_radius = 0.07
		m.bottom_radius = 0.07
		m.height = 1.0
		m.radial_segments = 6
		c.mesh = m
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.2, 0.18, 0.22)
		mat.metallic = 0.9
		mat.roughness = 0.4
		mat.emission_enabled = true
		mat.emission = Color(0.4, 0.12, 0.03)
		c.material_override = mat
		add_child(c)
		chains.append(c)

func floor_hp() -> float:
	return boss.max_hp * 0.12 if pulled < 4 else 0.0

func filter(dmg: float, _heavy: bool, _clip: String) -> float:
	return dmg * (1.0 + pulled * 0.08)

func run(dt: float) -> void:
	window -= dt
	if boss.st == "broken":
		window = 6.0
	for i in 4:
		var c: MeshInstance3D = chains[i]
		if c == null:
			continue
		var a: Vector3 = posts[i].position + Vector3(0, 2.0, 0)
		var b := boss.position + Vector3(0, 1.5 + boss.tall * 0.5, 0)
		var y := (b - a).normalized()
		var x := y.cross(Vector3.UP).normalized()
		c.transform = Transform3D(Basis(x, y * a.distance_to(b), x.cross(y)), (a + b) * 0.5)
		c.visible = boss.st != "die"
	if pulled < 4:
		var o: TaskTarget = posts[pulled]
		var on := window > 0.0
		if on != o.active:
			o.active = on
			o.set_lit(on)
			if on:
				say("PUXE A CORRENTE: GOLPEIE O POSTE", meter_color, 1.6)
			else:
				o.hp = o.max_hp
				say("A CORRENTE ESCAPA", Color(1.0, 0.6, 0.55), 1.2)
	k = float(4 - pulled) / 4.0
	note = "%d de 4 puxadas" % pulled

func _pull(o: TaskTarget) -> void:
	o.active = false
	o.set_lit(false)
	o.priority = false
	chains[pulled].queue_free()
	chains[pulled] = null
	pulled += 1
	window = 0.0
	Snd.play("break")
	Snd.play("roar", 0.8)
	game.shake = 1.0
	say(["DOR", "IRA", "MEDO", "SILÊNCIO"][pulled - 1], meter_color, 2.0)
	wound(boss.max_hp * 0.08)
	if pulled == 4:
		win()
		k = 0.0
		boss.hp = 0.0
		boss.atk = ""
		boss.set_state("die", "die", 0.1)
