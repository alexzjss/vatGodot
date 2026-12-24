extends Task
# Alkor: the skull drinks through four lights and, full, blows up the hall. Strike the lights out

var lamps: Array = []
var off: Array = [0.0, 0.0, 0.0, 0.0]
var drink_t := 14.0
var drinking := -1.0
var blast := -1.0

const HUES := [Color(0.3, 0.9, 1.0), Color(1.0, 0.4, 0.15), Color(0.5, 1.0, 0.35), Color(0.75, 0.4, 1.0)]

func begin() -> void:
	label = "A CAVEIRA"
	goal = "Apague as quatro luzes antes que a caveira se encha"
	meter_color = Color(0.8, 0.6, 1.0)
	k = 0.05
	for i in 4:
		var o := target(around(PI / 4 + PI / 2 * i, 7.5), "lamp", 3.0, HUES[i])
		o.label = "Luz"
		o.broken.connect(_dark.bind(i))
		lamps.append(o)
	var skull := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 1.4
	s.height = 2.6
	skull.mesh = s
	var bone := StandardMaterial3D.new()
	bone.albedo_color = Color(0.55, 0.5, 0.45)
	bone.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	skull.material_override = bone
	skull.position = Vector3(0, 6.5, -game.arena.radius + 2.0)
	add_child(skull)
	for x in [-0.5, 0.5]:
		var eye := MeshInstance3D.new()
		var e := SphereMesh.new()
		e.radius = 0.3
		e.height = 0.6
		eye.mesh = e
		eye.material_override = Fx.glow(meter_color, 4.0)
		eye.position = Vector3(x, 0.15, 1.15)
		skull.add_child(eye)

func lit() -> int:
	return off.filter(func(x): return x <= 0.0).size()

func _dark(i: int) -> void:
	var o: TaskTarget = lamps[i]
	off[i] = 12.0
	o.active = false
	o.set_lit(false)
	o.shake = 0.0
	k = maxf(0.0, k - 0.15)
	Snd.play("break", 0.7)
	if lit() == 0:
		k = 0.0
		game.note("starved")
		say("A CAVEIRA PASSA FOME", GOLD, 2.0)
		off = [18.0, 18.0, 18.0, 18.0]
		wound(boss.max_hp * 0.05)
		stun_boss(100.0)

func run(dt: float) -> void:
	for i in 4:
		if off[i] > 0.0:
			off[i] -= dt
			if off[i] <= 0.0:
				var o: TaskTarget = lamps[i]
				o.active = true
				o.hp = o.max_hp
				o.set_lit(true)
	if blast >= 0.0:
		blast -= dt
		if blast < 0.0:
			_boom()
		return
	if drinking >= 0.0:
		drinking += dt
		if boss.st != "scene" or drinking > 4.5:
			drinking = -1.0
			if boss.st == "scene":
				boss.rest(0.3)
	else:
		drink_t -= dt
		if drink_t < 0.0 and boss.st == "idle" and lit() > 0:
			drink_t = rng.randf_range(16.0, 22.0)
			drinking = 0.0
			boss.st = "scene"
			if boss.fig.anim.has_animation("drink"):
				boss.fig.anim.play("drink", 0.2)
			say("ELA ESTÁ BEBENDO: APAGUE AS LUZES", meter_color, 2.0)
	if not boss.st in ["phase", "broken", "die"]:
		k += dt * lit() / 4.0 * (1.0 / 12.0 if drinking >= 0.0 else 1.0 / 75.0)
	note = "%d de 4 luzes acesas" % lit()
	if k >= 1.0:
		k = 1.0
		blast = 2.8
		var f := fx()
		f.disc(game.arena.radius - 3.0, RED, blast)
		f.die(0.3, blast)
		say("CHEIA: SAIA DO CENTRO!", RED, 2.4)
		Snd.play("tell_red")

func _boom() -> void:
	var f := fx()
	f.ring(Vector3.ZERO, game.arena.radius - 4.0, meter_color)
	f.pillar(2.5, meter_color, 7.0)
	f.die(0.6, 0.3)
	Snd.play("boom")
	game.shake = 1.0
	for h: Hero in game.heroes:
		if Vector2(h.position.x, h.position.z).length() < game.arena.radius - 3.0:
			hurt(h, 40.0, Vector3.ZERO)
	boss.hp = minf(boss.max_hp, boss.hp + boss.max_hp * 0.08)
	k = 0.1
	blast = -1.0

func want(h: Hero) -> Variant:
	if blast >= 0.0:
		var out := h.position.normalized() if h.position.length() > 0.5 else Vector3.BACK
		return out * (game.arena.radius - 1.5)
	return super.want(h) if drinking >= 0.0 or k > 0.45 else null
