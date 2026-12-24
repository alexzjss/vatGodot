extends Task
# the headmaster's room: the salt ring holds him out and the blood off, five times. At the first mark he takes the
# gifts (no skills, no supreme): five candles give them back, and he pays for it

const SALT := 3.0
var salt := 5
var ring_node: Fx
var candles: Array = []
var sealed := false
var taken := false

func begin() -> void:
	label = "O SAL"
	goal = "Dentro do sal ele não entra. Cuidado: ele quer os seus dons"
	meter_color = Color(0.92, 0.94, 1.0)
	ring_node = fx()
	ring_node.disc(SALT, Color(0.75, 0.8, 1.0), 0.6)

func wards(h: Hero, x: Dictionary) -> bool:
	if x.kind != "r" or salt <= 0 or Vector2(h.position.x, h.position.z).length() > SALT:
		return false
	salt -= 1
	h.mercy = 0.8
	game.note("salt")
	Snd.play("parry", 0.4)
	say("O SAL SEGUROU", meter_color, 0.9)
	if salt == 0:
		ring_node.die(0.5)
		say("A LINHA DE SAL SE ROMPEU", Color(1.0, 0.6, 0.6), 1.6)
	return true

func seal(_what: String) -> String:
	return "ELE ESTÁ COM OS SEUS DONS: ACENDA AS VELAS" if sealed else ""

func floor_hp() -> float:
	return boss.max_hp * 0.2 if not taken or sealed else 0.0

func run(_dt: float) -> void:
	# he does not cross the line
	if salt > 0:
		var d := Vector2(boss.position.x, boss.position.z)
		if d.length() < SALT + 0.4:
			d = (d.normalized() if d.length() > 0.1 else Vector2(0, -1)) * (SALT + 0.4)
			boss.position.x = d.x
			boss.position.z = d.y
	if not taken and boss.hp < boss.max_hp * 0.66:
		taken = true
		sealed = true
		for i in 5:
			var o := target(around(TAU * i / 5.0 + 0.3, 7.0), "candle", 1.0, Color(1.0, 0.7, 0.3))
			o.set_lit(false)
			o.label = "Vela"
			o.bar = false
			o.broken.connect(_light.bind(o))
			candles.append(o)
		label = "AS CINCO VELAS"
		goal = "Golpeie as velas para acendê-las e retomar os dons"
		say("ELE LEVOU OS SEUS DONS", RED, 2.4)
		game.dark = 1.5
	if sealed:
		var lit_n := candles.filter(func(c): return c.lit).size()
		k = lit_n / 5.0
		note = "%d de 5 velas" % lit_n
	else:
		k = salt / 5.0
		note = "Sal: %d" % salt

func _light(o: TaskTarget) -> void:
	o.active = false
	o.priority = false
	o.set_lit(true)
	Snd.play("phase", 0.5)
	if candles.all(func(c): return c.lit):
		sealed = false
		label = "O SAL"
		goal = "Os dons voltaram: termine"
		say("OS DONS VOLTARAM", GOLD, 2.0)
		for h: Hero in game.heroes:
			h.energy = 100.0
		wound(boss.max_hp * 0.1)
		stun_boss(100.0)
