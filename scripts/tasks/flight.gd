extends Task
# the White Thunder has a dragon. It circles the tower and strikes from above; when it comes down, wound it, and
# the man on the ground reels

var dragon: Node3D
var parts: Array = []
var hit_box: TaskTarget
var state := "wing"
var clock := 8.0
var ang := 0.0
var strike_t := 6.0
var falls := 0
var land := Vector3.ZERO

func begin() -> void:
	label = "CHARLIE"
	goal = "Quando o dragão pousar, golpeie-o"
	meter_color = GOLD
	dragon = Node3D.new()
	add_child(dragon)
	var hide_ := StandardMaterial3D.new()
	hide_.albedo_color = Color(0.82, 0.84, 0.95)
	hide_.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	hide_.rim_enabled = true
	hide_.emission_enabled = true
	hide_.emission = Color(0.12, 0.16, 0.3)
	for i in 12:
		var s := SphereMesh.new()
		s.radius = 0.75 - i * 0.052
		s.height = s.radius * 2.0
		var mi := MeshInstance3D.new()
		mi.mesh = s
		mi.material_override = hide_
		dragon.add_child(mi)
		parts.append(mi)
	for x in [-1.0, 1.0]:
		var w := MeshInstance3D.new()
		var p := PrismMesh.new()
		p.size = Vector3(3.2, 1.8, 0.06)
		w.mesh = p
		w.material_override = hide_
		w.position = Vector3(x * 1.9, 0.2, 0)
		w.rotation = Vector3(PI / 2, 0, -x * PI / 2)
		parts[2].add_child(w)
		var eye := MeshInstance3D.new()
		var e := SphereMesh.new()
		e.radius = 0.12
		e.height = 0.24
		eye.mesh = e
		eye.material_override = Fx.glow(Color(0.4, 0.8, 1.0), 5.0)
		eye.position = Vector3(x * 0.35, 0.2, 0.6)
		parts[0].add_child(eye)
	hit_box = target(Vector3.ZERO, "soul", 16.0, GOLD)
	hit_box.active = false
	hit_box.body.visible = false
	hit_box.label = "Charlie"
	hit_box.radius = 1.3
	hit_box.broken.connect(_down)
	k = 1.0

func run(dt: float) -> void:
	clock -= dt
	ang += dt * 0.55
	var r := game.arena.radius + 1.0
	var head := Vector3(sin(ang) * r, 6.0 + sin(ang * 2.3) * 1.2, cos(ang) * r)
	match state:
		"wing":
			strike_t -= dt
			note = "No ar"
			if strike_t < 0.0 and boss.st != "die":
				strike_t = 7.0
				var me: Hero = game.heroes[game.active]
				var yaw := atan2(me.position.x - head.x, me.position.z - head.z)
				game.hazards.line(me.position, yaw, {"w": 2.2, "len": 30.0, "delay": 1.1, "dmg": 16.0, "col": "bolt"})
			if clock < 0.0:
				state = "land"
				clock = 8.0
				land = around(rng.randf() * TAU, 6.0)
				say("O DRAGÃO DESCE: GOLPEIE!", GOLD, 1.8)
				Snd.play("roar", 0.7)
		"land":
			head = land + Vector3(0, 0.8 + sin(t * 3.0) * 0.1, 0)
			note = "No chão"
			var near: bool = parts[0].position.distance_to(head) < 2.0
			hit_box.active = near
			if near:
				hit_box.position = land
			if clock < 0.0:
				_up(9.0)
	hit_box.ring.visible = hit_box.active
	hit_box.light.visible = hit_box.active
	k = hit_box.hp / hit_box.max_hp
	# the body follows the head, link by link
	parts[0].position = parts[0].position.lerp(head, 1.0 - exp(-3.0 * dt))
	for i in range(1, parts.size()):
		var lead: Vector3 = parts[i - 1].position
		var d: Vector3 = parts[i].position - lead
		parts[i].position = lead + (d.normalized() if d.length() > 0.01 else Vector3.BACK) * minf(0.7, d.length() + 0.001)
		parts[i].look_at_from_position(parts[i].position, lead + Vector3(0.001, 0, 0), Vector3.UP)

func _up(wait: float) -> void:
	state = "wing"
	clock = wait
	hit_box.active = false

func _down() -> void:
	falls += 1
	game.note("dragon_down")
	say("CHARLIE CAI: O TROVÃO VACILA", GOLD, 2.0)
	Snd.play("boom")
	game.shake = 1.0
	wound(boss.max_hp * 0.09)
	stun_boss(100.0)
	hit_box.hp = hit_box.max_hp
	_up(16.0)

func want(_h: Hero) -> Variant:
	return hit_box.position if hit_box.active else null
