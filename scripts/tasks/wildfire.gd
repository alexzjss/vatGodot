extends Task
# Mamon with nothing left to lose: past the first mark the wood burns, and the ring of fire closes. Do not let
# him take you down with him. Azrael strikes from above

var ring_r := 99.0
var ring_node: MeshInstance3D
var burn_t := 0.0
var angel_t := 18.0

func begin() -> void:
	label = "O FOGO"
	goal = "Não deixe que ele leve você junto"
	meter_color = Color(1.0, 0.45, 0.1)
	ring_r = game.arena.radius - 0.8

func run(dt: float) -> void:
	if boss.phase == 0:
		return
	if ring_node == null:
		goal = "Fique fora das chamas"
		say("A MATA PEGA FOGO", meter_color, 2.0)
		ring_node = MeshInstance3D.new()
		ring_node.material_override = Fx.glow(meter_color, 3.0)
		add_child(ring_node)
	ring_r = maxf(7.0, ring_r - dt * 0.14)
	var m := TorusMesh.new()
	m.inner_radius = ring_r - 0.15
	m.outer_radius = ring_r + 0.15
	m.rings = 128
	ring_node.mesh = m
	k = clampf((game.arena.radius - ring_r) / (game.arena.radius - 7.0), 0.0, 1.0)
	note = "O cerco se fecha"
	burn_t -= dt
	if burn_t <= 0.0:
		burn_t = 0.7
		for h: Hero in game.heroes:
			if h.alive() and Vector2(h.position.x, h.position.z).length() > ring_r:
				burn(h, 7.0)
				var f := fx()
				f.position = h.position
				f.pillar(0.6, meter_color, 1.8)
				f.die(0.2, 0.1)
	angel_t -= dt
	if angel_t < 0.0 and boss.ready_for_hits():
		angel_t = 18.0
		var f := fx()
		f.bolt(boss.position + Vector3(0, 14, 0), boss.position + Vector3(0, 1.4, 0), Color(0.8, 0.85, 1.0), game.cam.position, 0.1, 0.3, 3)
		f.die(0.4, 0.15)
		Snd.play("thunder")
		say("AZRAEL", Color(0.85, 0.85, 1.0), 1.4)
		wound(boss.max_hp * 0.04)
		stun_boss(50.0)

func want(h: Hero) -> Variant:
	if Vector2(h.position.x, h.position.z).length() > ring_r - 0.8:
		return Vector3.ZERO
	return null
