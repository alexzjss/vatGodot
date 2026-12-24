extends Task
# the platform over the shaft: the rim is open. Whoever goes over catches the ladder and climbs back, for a price.
# From the second phase on the outer ring is gone

var edge := 10.0
var rim: MeshInstance3D

func begin() -> void:
	label = "A BEIRADA"
	goal = "Fique longe da beirada"
	edge = game.arena.radius - 1.9
	rim = MeshInstance3D.new()
	rim.material_override = Fx.glow(RED, 2.5)
	add_child(rim)
	_draw_rim()

func _draw_rim() -> void:
	var m := TorusMesh.new()
	m.inner_radius = edge - 0.06
	m.outer_radius = edge + 0.06
	m.rings = 128
	rim.mesh = m
	rim.scale.y = 0.3
	rim.position.y = 0.06

func run(dt: float) -> void:
	var want_ := game.arena.radius - (1.9 if boss.phase == 0 else 4.2)
	if want_ < edge:
		if once("warn", 0.0):
			say("A BEIRADA ESTÁ CEDENDO", Color(1.0, 0.6, 0.6), 2.0)
			Snd.play("break")
		edge = move_toward(edge, want_, dt * 0.9)
		_draw_rim()
	for h: Hero in game.heroes:
		if h.alive() and Vector2(h.position.x, h.position.z).length() > edge and h.position.y < 0.3:
			_fall(h)

func _fall(h: Hero) -> void:
	game.note("fell")
	say("PELA BEIRADA! SUBA DE VOLTA", RED, 1.4)
	Snd.play("vanish")
	h.release()
	h.position = h.position.normalized() * (edge - 3.0)
	h.position.y = 4.0
	h.vel = Vector3.ZERO
	burn(h, 18.0)
	h.mercy = 1.2

func want(h: Hero) -> Variant:
	if Vector2(h.position.x, h.position.z).length() > edge - 1.5:
		return Vector3.ZERO
	return null
