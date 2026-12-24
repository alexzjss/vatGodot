class_name Field
extends RefCounted
# O que as habilidades deixam na luta: projéteis e zonas, venenos, lentidão e gelo no inimigo, o
# nome do golpe na tela e a recompensa no fim.

var game: Game
var things: Array = []   # {step: Callable(dt, t) -> bool, node: Node, t: float}
var dots: Array = []     # {dps, left, tick, color}
var frozen := 0.0
var domain := 0.0        # Mundo do Tsukuyomi
var salt := {}           # {pos, r, left}
var garden := {}         # campo de dente-de-leão
var best := 0
var banner := {}         # {text, sub, color, t}
var reward := {}
var late := 0.0          # o inimigo perde a vez

func _init(g: Game) -> void:
	game = g

func inside(z: Dictionary) -> bool:
	return not z.is_empty() and z.left > 0.0 and Vector2(game.boss.position.x - z.pos.x, game.boss.position.z - z.pos.z).length() < z.r

## speed of the foe's clock
func rate() -> float:
	if game.boss.st == "die":
		return 1.0
	if frozen > 0.0:
		return 0.0
	if _cine() != null:
		return 0.0
	var r := 1.0
	if not game.heroes.is_empty() and game.heroes[game.active].kit.tools.aiming:
		r *= 0.5
	if domain > 0.0:
		r *= 0.75
	if inside(salt):
		r *= 0.8
	return r

## what the heroes' blows are worth on him
func vuln() -> float:
	return (1.3 if domain > 0.0 else 1.0) * (1.2 if inside(salt) else 1.0) * (1.15 if frozen > 0.0 else 1.0)

## what his blows are worth
func weak() -> float:
	return (0.7 if inside(salt) else 1.0) * (0.75 if inside(garden) else 1.0)

func post() -> float:
	return (1.4 if domain > 0.0 else 1.0) * (1.5 if inside(salt) else 1.0)

func add_dot(dps: float, time: float, color: Color) -> void:
	dots.append({"dps": dps, "left": time, "tick": 0.0, "color": color})

func add(node: Node, step_: Callable) -> void:
	things.append({"node": node, "step": step_, "t": 0.0})

func say(text: String, color: Color, sub := "") -> void:
	banner = {"text": text, "sub": sub, "color": color, "t": 0.0}

func step(dt: float) -> void:
	best = maxi(best, game.combo)
	if late > 0.0 and game.boss.st == "idle":
		game.boss.wait += late
		late = 0.0
	frozen -= dt
	domain -= dt
	if not banner.is_empty():
		banner.t += dt
		if banner.t > 1.1:
			banner = {}
	for z: Dictionary in [salt, garden]:
		if not z.is_empty():
			z.left -= dt
	var boss := game.boss
	for d: Dictionary in dots.duplicate():
		d.left -= dt
		d.tick -= dt
		if d.tick <= 0.0 and boss.st != "die" and boss.ready_for_hits():
			d.tick = 0.5
			# poison never lands the last blow, nor lifts or staggers
			boss.hp = maxf(1.0, boss.hp - d.dps * 0.5)
			AFx.at(game, boss.position + Vector3(0, 1.0, 0)).burst(d.color, 0.35, 8).die(0.25)
		if d.left <= 0.0:
			dots.erase(d)
	for o: Dictionary in things.duplicate():
		o.t += dt
		if not o.step.call(dt, o.t):
			things.erase(o)
			if is_instance_valid(o.node):
				o.node.queue_free()

## the foe's body runs on this clock too
func after_boss() -> void:
	var r := rate()
	if r < 1.0:
		game.boss.fig.anim.speed_scale *= r

func clear() -> void:
	for o: Dictionary in things:
		if is_instance_valid(o.node):
			o.node.queue_free()
	things.clear()
	dots.clear()
	frozen = 0.0
	domain = 0.0
	salt = {}
	garden = {}

func end(result: String) -> void:
	clear()
	if game.bot:
		return
	var b := game.boss
	reward = Progress.reward(str(b.get_meta("id")), b.max_hp, result == "win", best, 1.0 - b.hp / b.max_hp)

func ult_landed(h: Hero, k: String) -> void:
	var b := game.boss
	var p := b.position * Vector3(1, 0, 1)
	var f := AFx.at(game, p)
	f.shock(h.color, 0.5, 8.0, 0.6).crack(5.0, h.color, 11)
	match k:
		"wakazeG":
			frozen = 7.0
			f.pool(2.4, Color(0.55, 0.9, 1.0)).pillar(1.8, Color(0.55, 0.9, 1.0), 3.4)
			game.announce("CONGELADO", Color(0.6, 0.9, 1.0), 1.6)
		"doentio":
			add_dot(40.0, 8.0, Color(1.0, 0.25, 0.2))
			f.tornado(Color(1.0, 0.25, 0.3), 1.6, 3.5)
		"wakaze":
			f.tornado(h.color, 2.6, 5.0)
		"trio":
			for o: Hero in game.heroes:
				f.beam(Vector3(0, 9, 0) + (o.position - b.position) * 1.6, Vector3(0, 1.2, 0), 0.22, o.color)
		_:
			for i in 6:
				f.bolt(Vector3(randf_range(-4, 4), 10, randf_range(-4, 4)), Vector3(0, 0.6, 0), h.color, game.cam.position - p, 0.03, 0.5, 3)
	f.die(1.2, 0.3)
	Snd.play("boom")
	Snd.play("glass", 0.8)

## the hero in the middle of changing form, or null
func _cine() -> Hero:
	for h: Hero in game.heroes:
		if h.kit.forms.changing:
			return h
	return null

## true when the camera belongs to a transformation or to the sight of the rifle
func camera(cam: Camera3D) -> bool:
	var h := _cine()
	if h:
		h.kit.forms.camera(cam)
		return true
	var me := game.heroes[game.active]
	if me.kit.tools.aiming and me.driven:
		me.kit.tools.camera(cam)
		return true
	cam.fov = 55
	if me.kit.holding:
		# the lift is watched from the side: behind him the body would come down on the lens
		var side := me.forward().cross(Vector3.UP)
		if side.dot(cam.position - me.position) < 0.0:
			side = -side
		var want := me.position + side * (5.0 + game.boss.tall * 2.0) + Vector3(0, 2.0, 0)
		cam.position = cam.position.lerp(want, 0.2)
		cam.look_at(me.position + Vector3(0, 1.1, 0), Vector3.UP)
		return true
	return false
