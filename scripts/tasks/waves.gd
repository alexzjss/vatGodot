class_name TaskWaves
extends Task
# battles of common enemies: they come in waves from the edges, a few at a time, and there is no boss

var waves: Array = []      # each: {"list": [boss ids], "at": how many at once, "say": text}
var wave := 0
var queue: Array = []
var gap := 1.0
var rest := 0.0
var killed := 0
var total := 0
var minion_hp := 170.0
var shields := false
var cleared := false
var carry_on := false      # keep sending (the battle ends by something else)

func begin() -> void:
	solo = true
	setup_waves()
	total = 0
	for w in waves:
		total += w.list.size()
	queue = waves[0].list.duplicate()
	for i in mini(queue.size(), 3):
		var x := (i - 1) * 3.6
		var m := spawn(queue.pop_front(), Vector3(x, 0, -6.0), Vector3(x, 0, -4.5))
		m.wait = 1.0 + i * 0.6

func setup_waves() -> void:
	pass

func spawn(foe: String, from: Vector3, to: Variant = null) -> TaskMinion:
	var m := minion(foe, inside(from), minion_hp, inside(to if to != null else from * 0.65))
	m.guard = shields
	return m

## from the edge farthest from the hero
func send() -> TaskMinion:
	var me: Hero = game.heroes[game.active]
	var a := atan2(-me.position.x, -me.position.z) + rng.randf_range(-1.1, 1.1)
	var from := around(a, game.arena.radius - 1.6)
	var m := spawn(queue.pop_front(), from)
	var f := fx()
	f.ring(from, 0.7, Color(1.0, 0.2, 0.35))
	f.die(0.6)
	return m

func live() -> int:
	return minions.filter(func(m): return m.alive()).size()

func down(_m: TaskMinion) -> void:
	killed += 1
	gap = maxf(gap, 0.8)

func run(dt: float) -> void:
	gap -= dt
	if not queue.is_empty() and live() < int(waves[wave].get("at", 3)) and gap < 0.0:
		gap = 1.3
		send()
	if queue.is_empty() and live() == 0:
		rest += dt
		if wave < waves.size() - 1:
			if rest > 1.6:
				next_wave()
		elif rest > 0.6:
			cleared = true
	else:
		rest = 0.0
	wave_run(dt)

func wave_run(_dt: float) -> void:
	pass

func next_wave() -> void:
	wave += 1
	rest = 0.0
	gap = 1.0
	queue = waves[wave].list.duplicate()
	say(str(waves[wave].get("say", "PRÓXIMA ONDA")), GOLD, 2.0)
	Snd.play("phase", 0.7)
	for h: Hero in game.heroes:
		if h.alive():
			h.hp = minf(h.max_hp, h.hp + h.max_hp * 0.2)

func left() -> int:
	var n := live() + queue.size()
	for i in range(wave + 1, waves.size()):
		n += waves[i].list.size()
	return n

static func many(foe: String, n: int) -> Array:
	var out := []
	for i in n:
		out.append(foe)
	return out
