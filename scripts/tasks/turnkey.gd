extends Task
# the Turnkey: its claws close round a blade. Without it you fight weakened; every blow loosens the grip

var grip := 0.0      # >0: the weapon is in the claws
var thief: Hero
var loot: MeshInstance3D
var forced := false
var cool := 0.0

func begin() -> void:
	label = "A SUA ARMA"
	goal = "Não deixe que ele tome a sua arma"
	meter_color = GOLD
	loot = MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = Vector3(0.07, 1.1, 0.12)
	loot.mesh = m
	loot.material_override = Fx.glow(GOLD, 2.5)
	loot.visible = false
	add_child(loot)

func filter(dmg: float, heavy: bool, _clip: String) -> float:
	if grip > 0.0:
		grip -= 0.22 if heavy else 0.1
		if grip <= 0.0:
			_regain()
			return dmg
		return dmg * 0.45
	return dmg

func take(h: Hero) -> void:
	if grip > 0.0 or cool > 0.0 or h == null:
		return
	thief = h
	grip = 1.0
	if h.pivot:
		h.pivot.visible = false
	loot.visible = true
	goal = "Golpeie-o para afrouxar as garras e recuperar a arma"
	game.note("disarmed")
	say("ELE TOMOU A SUA ARMA", RED, 2.0)

func _regain() -> void:
	grip = 0.0
	cool = 12.0
	if thief and thief.pivot:
		thief.pivot.visible = true
	loot.visible = false
	goal = "Não deixe que ele tome a sua arma"
	game.note("rearmed")
	say("A ARMA VOLTOU", GOLD, 1.4)
	stun_boss(100.0)

func run(dt: float) -> void:
	cool -= dt
	for h: Hero in game.heroes:
		if h.st == "held":
			take(h)
	if boss.phase >= 1 and not forced and boss.st != "phase":
		forced = true
		take(game.heroes[game.active])
	if grip > 0.0:
		grip = minf(1.0, grip + dt * 0.015)
		loot.position = boss.position + boss.forward() * 0.7 + Vector3(0, 2.0, 0)
		loot.rotation.y += dt * 3.0
		k = grip
		note = "Aperto das garras"
	else:
		k = -1.0
		note = ""
