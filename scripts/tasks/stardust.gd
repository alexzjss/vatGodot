extends Task
# Cronos at the city of the falling star writes words in the air. Struck while he writes, the word is lost

const WORDS := {"bind": "PRENDER", "carve": "RETER", "six": "SEIS"}
var seal_node: MeshInstance3D
var poke := 0.0
var writing := ""
var broken := 0

func begin() -> void:
	label = "OS SELOS"
	goal = "Faça-o recuar: golpeie enquanto ele escreve um selo"
	meter_color = Color(1.0, 0.4, 0.8)
	seal_node = MeshInstance3D.new()
	var m := TorusMesh.new()
	m.inner_radius = 0.8
	m.outer_radius = 0.9
	seal_node.mesh = m
	seal_node.material_override = Fx.glow(meter_color, 3.0)
	seal_node.visible = false
	add_child(seal_node)

func run(dt: float) -> void:
	var w := boss.atk if boss.st == "attack" and WORDS.has(boss.atk) and boss.t < 1.0 else ""
	if w != writing:
		writing = w
		poke = 0.0
		if w != "":
			say("SELO: %s" % WORDS[w], meter_color, 1.0)
	seal_node.visible = writing != ""
	seal_node.position = boss.position + Vector3(0, 2.6 + boss.tall, 0)
	seal_node.rotation.x = PI / 2
	seal_node.rotation.y += dt * 4.0
	k = clampf(boss.t, 0.0, 1.0) if writing != "" else -1.0
	note = "Selos quebrados: %d" % broken

func took(dmg: float, heavy: bool, _clip: String) -> void:
	if writing == "":
		return
	poke += dmg
	if heavy or poke > 40.0:
		writing = ""
		broken += 1
		boss.atk = ""
		boss.set_state("recoil", "recoil")
		boss.vel = -boss.forward() * 5.0
		boss.posture = minf(99.0, boss.posture + 14.0)
		game.note("seal_broken")
		say("SELO QUEBRADO", GOLD, 1.0)
		Snd.play("break", 0.8)
