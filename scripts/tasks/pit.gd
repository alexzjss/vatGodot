extends Task
# the Icebound: a door on his arm stops what comes from the front. It goes down when the last blow of a string is
# parried, when he is struck from behind, or when his run ends in the rock

const LOW := 5.0
var low := 0.0
var door: MeshInstance3D
var warned := 0.0
var was_charging := false

func begin() -> void:
	label = "A PORTA DELE"
	goal = "Apare o último golpe, ou ataque pelas costas"
	meter_color = Color(0.6, 0.9, 1.0)
	door = MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = Vector3(1.3, 1.8, 0.16)
	door.mesh = m
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.18, 0.24, 0.32)
	iron.metallic = 0.7
	iron.roughness = 0.35
	iron.rim_enabled = true
	door.material_override = iron
	add_child(door)

func open(say_it := true) -> void:
	if low <= 0.0 and say_it:
		say("A PORTA CAIU: ATAQUE!", meter_color, 1.4)
		Snd.play("break", 0.8)
		game.note("door_down")
	low = LOW

func filter(dmg: float, _heavy: bool, clip: String) -> float:
	if low > 0.0 or clip == "ult" or boss.st in ["broken", "air"]:
		return dmg
	var h: Hero = attacker if attacker else game.heroes[game.active]
	if boss.forward().dot(boss.flat(h.position).normalized()) < -0.15:
		open()
		return dmg * 1.3
	if warned <= 0.0:
		warned = 5.0
		say("A PORTA DETÉM: PELAS COSTAS, OU APARE", meter_color, 1.4)
	return dmg * 0.15

func parried(_h: Hero, x: Dictionary) -> void:
	if x.has("fin"):
		open()

func run(dt: float) -> void:
	low -= dt
	warned -= dt
	var charging := boss.charges > 0
	if was_charging and not charging:
		open()
	was_charging = charging
	k = low / LOW if low > 0.0 else 1.0
	note = "Caída: ataque" if low > 0.0 else "Erguida"
	var down := low > 0.0 or boss.st in ["broken", "die"]
	var want_at := boss.position + boss.forward() * (boss.radius + 0.35) + Vector3(0, 0.1 if down else 1.15, 0)
	door.position = door.position.lerp(want_at, 1.0 - exp(-14.0 * dt))
	door.rotation = Vector3(-1.45 if down else 0.0, boss.yaw, 0.0)
	door.visible = boss.st != "die"
