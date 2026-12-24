extends Task
# Prince Agouro holds Alice by a thread, and cannot fall below half while it holds. Get to her and cut it.
# She lifts her hands: a ring shuts round you; mash the light attack to get loose

var alice: TaskCivilian
var thread: MeshInstance3D
var knot: TaskTarget
var grip_t := 15.0
var grip := {}
var mend := 0.0

func begin() -> void:
	label = "ALICE"
	goal = "Vá até Alice e corte o fio"
	meter_color = Color(0.7, 0.5, 1.0)
	var at := around(PI, game.arena.radius - 3.0)
	alice = civilian(at, 3)
	alice.st = "stand"
	alice.position.y = 0.4
	knot = target(at, "soul", 14.0, meter_color)
	knot.label = "O fio"
	knot.struck.connect(func(_h, _heavy): mend = 3.4)
	knot.broken.connect(_cut)
	thread = MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = 0.02
	m.bottom_radius = 0.02
	m.height = 1.0
	thread.mesh = m
	thread.material_override = Fx.glow(meter_color, 3.0)
	add_child(thread)

func floor_hp() -> float:
	return boss.max_hp * 0.5 if knot != null else 0.0

func _cut() -> void:
	knot.shatter()
	knot = null
	thread.visible = false
	alice.position.y = 0.0
	alice.st = "stand"
	k = -1.0
	note = ""
	goal = "Ela está livre. Termine"
	game.note("thread_cut")
	say("O FIO FOI CORTADO", GOLD, 2.2)
	wound(boss.max_hp * 0.05)
	stun_boss(100.0)

func run(dt: float) -> void:
	alice.ring.visible = false
	if knot:
		mend -= dt
		if mend <= 0.0:
			knot.hp = minf(knot.max_hp, knot.hp + dt * 1.5)
		k = knot.hp / knot.max_hp
		note = "O fio segura o príncipe" if boss.hp <= boss.max_hp * 0.5 + 1.0 else "O fio nas costas dela"
		var a := alice.position + Vector3(0, 1.4, 0)
		var b := boss.position + Vector3(0, 1.4, 0)
		var y := (b - a).normalized()
		var x := y.cross(Vector3.UP).normalized()
		thread.transform = Transform3D(Basis(x, y * a.distance_to(b), x.cross(y)), (a + b) * 0.5)
	_grip(dt)

func _grip(dt: float) -> void:
	if grip.is_empty():
		if knot == null or boss.st in ["die", "phase"]:
			return
		grip_t -= dt
		if grip_t < 0.0:
			var me: Hero = game.heroes[game.active]
			var f := fx()
			f.position = me.position
			f.disc(1.6, RED, 1.3)
			f.die(0.2, 1.3)
			grip = {"h": me, "at": me.position, "wait": 1.3, "t": 0.0, "held": false}
			Snd.play("tell_red")
			say("ALICE ERGUE AS MÃOS", Color(1.0, 0.55, 0.6), 1.2)
		return
	var h: Hero = grip.h
	if not grip.held:
		grip.wait -= dt
		if grip.wait > 0.0:
			return
		if not h.alive() or h.position.distance_to(grip.at) > 1.6 or h.st in ["dodge", "skill"]:
			grip = {}
			grip_t = rng.randf_range(14.0, 20.0)
			return
		grip.held = true
		h.seize()
		say("ESMURRE J / X PARA ESCAPAR", meter_color, 1.6)
		return
	grip.t += dt
	burn(h, 5.0 * dt)
	h.position.y = lerpf(h.position.y, 1.0, 1.0 - exp(-6.0 * dt))
	if h.st != "held" or h.struggle >= 6 or grip.t > 3.2:
		h.release()
		if grip.t > 3.2:
			h.mercy = 0.0
			hurt(h, 14.0, alice.position)
		grip = {}
		grip_t = rng.randf_range(16.0, 22.0)

func want(_h: Hero) -> Variant:
	return knot.position if knot and boss.hp < boss.max_hp * 0.75 else null
