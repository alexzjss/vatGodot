class_name Awaken
extends RefCounted
# O despertar: com a aura cheia, ou uma vez com pouca vida, o herói vira a sua outra forma (Dourada para
# Shinkai, Prateada para Mikhail; Thomas não tem outra). Portado de techniques.js e skillset.js do jogo web.

const LOOK := 0.75     # só os olhos
const BURST := 1.55    # estoura
const END := 2.75

var kit: Kit
var form := {}         # Catalog.FORMS do herói, {} para quem não tem
var key := ""
var left := 0.0        # quanto ainda dura
var changing := false  # no meio da transformação
var woke_low := false  # a chance por pouca vida é uma por luta
var burst_done := false
var fire := 0.0
var tick := 0.0

func _init(k: Kit) -> void:
	kit = k
	for n: String in Catalog.FORMS:
		if Catalog.FORMS[n].who == k.id:
			key = n
			form = Catalog.FORMS[n]

func on() -> bool:
	return left > 0.0

func is_(n: String) -> bool:
	return left > 0.0 and key == n

## the skill the form lends to slot i, or ""
func lent(i: int) -> String:
	return form.slots[i] if on() and i < form.slots.size() else ""

func low() -> bool:
	return kit.hero.hp <= float(Catalog.AWAKE.low) * kit.hero.max_hp and not woke_low

func ready() -> bool:
	return not form.is_empty() and not on() and not changing and (kit.hero.energy >= 100.0 or low())

func start() -> bool:
	var h := kit.hero
	if form.is_empty():
		return kit._refuse("ELE NÃO TEM OUTRA FORMA")
	if on():
		return false
	if h.energy < 100.0 and not low():
		return kit._refuse("AURA CHEIA OU POUCA VIDA")
	if low():
		woke_low = true
	else:
		h.energy = 0.0
	changing = true
	burst_done = false
	h.buffer = ""
	kit._cast("despertar", {"clip": "forma", "inv": [0.0, END + 1.0], "end": END, "support": true})
	h.mercy = END + 0.5
	Snd.play("ultimate")
	return true

func step(dt: float) -> void:
	var h := kit.hero
	if changing:
		if h.st != "skill" or kit.key != "despertar":
			changing = false
		else:
			h.mercy = 0.5
			if not burst_done and h.t > LOOK and randf() < dt * 22.0:
				_gather()
			if not burst_done and h.t >= BURST:
				_burst()
			if h.t >= END - 0.05:
				changing = false
	if left <= 0.0:
		return
	left -= dt
	fire -= dt
	if fire <= 0.0:
		fire = 0.12
		var f := kit._fx(h.position + Vector3(randf_range(-0.35, 0.35), randf_range(0.0, 0.5), randf_range(-0.35, 0.35)))
		f.rush(Vector3.UP, form.color, 5, 0.25).die(0.35)
	if key == "dourada":
		tick -= dt
		var boss: Boss = h.game.boss
		if tick <= 0.0:
			tick = 0.5
			# a corrente que queima quem chega perto
			if h.alive() and boss.ready_for_hits() and h.flat(boss.position).length() < 3.0 + boss.radius - 0.5:
				var f := kit._fx(Vector3.ZERO)
				f.bolt(h.position + Vector3(0, 1.1, 0), boss.position + Vector3(0, 1.1, 0), form.color, h.game.cam.position, 0.012, 0.16, 2)
				f.die(0.18)
				boss.take(5.0 * kit.power(), false, "bolt")
	if left <= 0.0:
		left = 0.0
		_look(false)
		h.game.announce("A LUZ SE APAGA", Color(0.8, 0.76, 0.7), 1.0)

func _gather() -> void:
	var h := kit.hero
	var chest := h.position + Vector3(0, 1.1, 0)
	var a := randf() * TAU
	var p := h.position + Vector3(sin(a), 0, cos(a)) * randf_range(1.6, 3.2) + Vector3(0, randf_range(0.1, 2.2), 0)
	var f := kit._fx(Vector3.ZERO)
	f.bolt(p, chest, form.color, h.game.cam.position, 0.007, 0.13, 2)
	f.die(0.14)
	h.game.shake = maxf(h.game.shake, 0.2)
	if randf() < 0.3:
		Snd.play("aura", 0.4)

func _burst() -> void:
	burst_done = true
	var h := kit.hero
	var g: Game = h.game
	left = float(Catalog.AWAKE.time)
	_look(true)
	var floor_ := h.position * Vector3(1, 0, 1)
	var f := kit._fx(floor_)
	f.shock(form.color, 0.4, 9.0, 0.6).shock(Color.WHITE, 0.3, 6.0, 0.4).crack(4.2, form.color, 11).burst(form.color, 2.4)
	f.pillar(1.0, form.color, 5.0)
	if key == "prateada":
		f.tornado(form.color, 2.6, 6.0)
	else:
		for i in 7:
			f.bolt(Vector3(randf_range(-2, 2), 12, randf_range(-2, 2)), Vector3(sin(i * 0.9), 0.05, cos(i * 0.9)) * i * 0.35, form.color, g.cam.position - floor_, 0.04, 0.45, 3)
	f.die(0.7, 0.3)
	g.lines = 1.0
	g.shake = 1.0
	g.hold = maxi(g.hold, 8)
	g.field.say(str(form.name).to_upper(), form.color, kit.id.to_upper())
	Snd.play("boom")
	Snd.play("phase", 0.8)
	g.note("awaken")
	var boss: Boss = g.boss
	if h.flat(boss.position).length() < 5.5 + boss.radius and boss.ready_for_hits():
		g.strike(h, 40.0, true, "skill")

## the glow on the body while the form lasts
func _look(lit: bool) -> void:
	var h := kit.hero
	for m: ShaderMaterial in h.fig.mats:
		m.set_shader_parameter("rim_color", form.color if lit else h.color)
		m.set_shader_parameter("rim_power", 1.8 if lit else 1.0)
		m.set_shader_parameter("flash_color", form.color)
		m.set_shader_parameter("flash", 0.025 if lit else 0.0)

## the lens stays on him: eyes, a slow turn round the gathering, then low and wide for the burst
func camera(cam: Camera3D) -> void:
	var h := kit.hero
	var t := h.t
	var d := h.forward()
	var s := Vector3(d.z, 0, -d.x)
	var p := h.position
	var at: Vector3
	var look: Vector3
	if t < LOOK:
		var k := t / LOOK
		var head := h.fig.bone_position("head")
		at = head + d * (1.15 - k * 0.25) + s * (0.34 - k * 0.22) + Vector3(0, 0.02, 0)
		look = head + Vector3(0, 0.03, 0)
		cam.fov = 32
	elif t < BURST:
		var k := (t - LOOK) / (BURST - LOOK)
		var a := -1.0 + k * 1.5
		var r := 3.0 - k * 0.8
		at = p + d * cos(a) * r + s * sin(a) * r + Vector3(0, 0.55 + k * 0.45, 0)
		look = p + Vector3(0, 1.05 + k * 0.2, 0)
		cam.fov = 45
	else:
		var k := clampf((t - BURST) / (END - BURST), 0.0, 1.0)
		at = p + d * (2.4 + k * 0.6) + s * (2.8 + k * 0.6) + Vector3(0, 0.5 + k * 0.45, 0)
		look = p + Vector3(0, 1.35, 0)
		cam.fov = 54 - k * 6.0
	cam.position = at
	cam.look_at(look, Vector3.UP)
