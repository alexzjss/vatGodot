extends Task
# Trent in the ruins, behind a shell of dark light: blows and parries wear it down, and only then does he open

var shell := 1.0
var open := 0.0
var bubble: MeshInstance3D

func begin() -> void:
	label = "A DEFESA DELE"
	goal = "Quebre a defesa: apare e bata pesado"
	meter_color = Color(1.0, 0.25, 0.5)
	bubble = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 1.3
	s.height = 2.8
	bubble.mesh = s
	var m := Fx.glow(Color(0.6, 0.1, 0.4), 0.25)
	bubble.material_override = m
	add_child(bubble)

func wear(v: float) -> void:
	if open > 0.0:
		return
	shell -= v
	if shell <= 0.0:
		shell = 0.0
		open = 9.0
		game.note("shell_broken")
		say("A DEFESA CAIU: AGORA!", GOLD, 1.8)
		Snd.play("break")
		boss.posture = 100.0
		boss.stagger()

func filter(dmg: float, heavy: bool, clip: String) -> float:
	if open > 0.0:
		return dmg * 1.25
	wear(0.25 if clip == "ult" else 0.07 if heavy else 0.022)
	return dmg * 0.2

func parried(_h: Hero, _x: Dictionary) -> void:
	wear(0.16)

func run(dt: float) -> void:
	if open > 0.0:
		open -= dt
		if open <= 0.0:
			shell = 1.0
			say("A DEFESA SE FECHA", meter_color, 1.2)
	k = open / 9.0 if open > 0.0 else shell
	note = "Aberto" if open > 0.0 else "Defesa"
	bubble.visible = open <= 0.0 and boss.st != "die"
	bubble.position = boss.position + Vector3(0, 1.2, 0)
