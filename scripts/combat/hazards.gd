class_name Hazards
extends RefCounted
# everything on the floor and in the air that can hurt the heroes, apart from the boss's own body

const COLORS := {
	"blood": Color(1.0, 0.07, 0.14), "fire": Color(1.0, 0.42, 0.05), "bolt": Color(0.45, 0.72, 1.0),
	"rock": Color(0.85, 0.6, 0.4), "gold": Color(1.0, 0.75, 0.2), "shade": Color(0.55, 0.3, 1.0),
	"frost": Color(0.7, 0.92, 1.0), "green": Color(0.45, 1.0, 0.35), "white": Color(1.0, 0.95, 0.9),
}
const WARN := Color(1.0, 0.05, 0.1)

var game: Game
var list: Array = []

func _init(g: Game) -> void:
	game = g

func clear() -> void:
	for z in list:
		# a phase turning in the middle of a grab would leave the hero held for good
		if z.k == "grab" and z.held:
			z.h.release()
		_free(z)
	list.clear()

func _free(z: Dictionary) -> void:
	if z.get("node") and is_instance_valid(z.node):
		z.node.queue_free()

func _fx(p: Vector3, yaw := 0.0) -> Fx:
	var f := Fx.new()
	game.add_child(f)
	f.position = p
	f.rotation.y = yaw
	return f

func _inside(p: Vector3) -> Vector3:
	var f := Vector2(p.x, p.z)
	var limit := game.arena.radius - 0.7
	if f.length() > limit:
		f = f.normalized() * limit
	return Vector3(f.x, 0, f.y)

static func _color(o: Dictionary) -> Color:
	return COLORS.get(o.get("col", "blood"), COLORS.blood)

## a circle that fills and then bursts
func zone(at: Vector3, o: Dictionary) -> void:
	var p := _inside(at)
	var r: float = o.get("r", 1.5)
	var wait: float = o.get("delay", 0.8)
	var f := _fx(p)
	f.disc(r, WARN, maxf(0.05, wait))
	list.append({"k": "zone", "node": f, "p": p, "r": r, "wait": wait, "dmg": o.get("dmg", 14.0), "color": _color(o), "o": o})

## a strip across the floor; yaw points the way it runs, centred on `at`
func line(at: Vector3, yaw: float, o: Dictionary) -> void:
	var w: float = o.get("w", 1.4)
	var length: float = o.get("len", 34.0)
	var wait: float = o.get("delay", 0.8)
	var f := _fx(Vector3(at.x, 0, at.z), yaw)
	f.strip(w, length, WARN, maxf(0.05, wait))
	list.append({"k": "line", "node": f, "p": Vector3(at.x, 0, at.z), "yaw": yaw, "w": w, "len": length, "wait": wait, "dmg": o.get("dmg", 14.0), "color": _color(o)})

## something flying; turn makes it follow, back makes it return
func shot(at: Vector3, dir: Vector3, o: Dictionary) -> void:
	Snd.play("wave", 0.45)
	var size: float = o.get("size", 1.0)
	var f := _fx(at)
	f.orb(size, _color(o))
	list.append({"k": "shot", "node": f, "v": float(o.get("v", 13.0)), "dir": dir.normalized(), "r": 0.4 + 0.2 * size, "wait": float(o.get("hold", 0.0)),
		"life": float(o.get("life", 2.6)), "turn": float(o.get("turn", 0.0)), "back": o.get("back", false), "dmg": o.get("dmg", 9.0), "color": _color(o), "trail": 0.0})

func ring(at: Vector3, o: Dictionary) -> void:
	var f := _fx(Vector3(at.x, 0, at.z))
	f.wave(_color(o))
	list.append({"k": "ring", "node": f, "r": 0.5, "v": float(o.get("v", 10.0)), "max": float(o.get("max", 16.0)), "wait": float(o.get("delay", 0.0)), "dmg": o.get("dmg", 10.0), "hit": {}})

## a wall that crosses the whole arena from behind `yaw`
func sweep(yaw: float, o: Dictionary) -> void:
	var r := game.arena.radius
	var dir := Vector3(sin(yaw), 0, cos(yaw))
	var f := _fx(-dir * (r + 3.0), yaw)
	f.slab(Vector3(r * 2.2, 1.3, 0.5), _color(o), 1.4)
	list.append({"k": "sweep", "node": f, "dir": dir, "x": -r - 3.0, "v": float(o.get("v", 10.0)), "wait": float(o.get("delay", 1.2)), "dmg": o.get("dmg", 18.0), "hit": {}})

## a cut in an arc in front of a spot, after a moment (an echo of a blow)
func cone(at: Vector3, yaw: float, o: Dictionary) -> void:
	var r: float = o.get("r", 3.4)
	var a: float = o.get("a", 70.0)
	var wait: float = o.get("delay", 0.6)
	var f := _fx(Vector3(at.x, 0, at.z), yaw)
	for i in 5:
		var strip := Fx.new()
		strip.rotation.y = deg_to_rad(lerpf(-a, a, i / 4.0))
		f.add_child(strip)
		var inner := Fx.new()
		inner.position.z = r * 0.5
		strip.add_child(inner)
		inner.strip(0.08, r, WARN, wait)
	list.append({"k": "cone", "node": f, "p": Vector3(at.x, 0, at.z), "yaw": yaw, "r": r, "a": a, "wait": wait, "dmg": o.get("dmg", 12.0), "color": _color(o)})

## ground that stays dangerous and slows whoever stands in it
func pool(at: Vector3, o: Dictionary) -> void:
	var p := _inside(at)
	var r: float = o.get("r", 2.4)
	var f := _fx(p)
	f.disc(r, _color(o), 0.5)
	list.append({"k": "pool", "node": f, "p": p, "r": r, "wait": float(o.get("delay", 0.5)), "life": float(o.get("life", 6.0)), "dmg": float(o.get("dps", 5.0)), "tick": 0.0, "color": _color(o)})

## a hand, a root, a choke: if it takes a hero, they mash the light attack to get out
func grab(o: Dictionary, boss: Boss) -> void:
	var h: Hero = boss.target
	if h == null:
		return
	var wait: float = o.get("delay", 0.8)
	var f := _fx(_inside(h.position))
	f.disc(1.3, WARN, maxf(0.05, wait))
	list.append({"k": "grab", "node": f, "h": h, "boss": boss, "reach": float(o.get("reach", 14.0)), "wait": wait, "hold": float(o.get("hold", 2.6)),
		"drain": float(o.get("drain", 4.0)), "dmg": float(o.get("slam", 14.0)), "color": _color(o), "held": false, "t": 0.0})

## the boss drags everyone towards himself
func pull(boss: Boss, o: Dictionary) -> void:
	list.append({"k": "pull", "boss": boss, "life": float(o.get("time", 1.8)), "v": float(o.get("v", 4.6)), "color": _color(o), "tick": 0.0})

## where this hero should run from, or ZERO when the floor under them is fine
func danger_from(h: Hero) -> Vector3:
	for z in list:
		if z.k == "zone" and z.wait < 0.45:
			var d: Vector3 = h.position - z.p
			if Vector2(d.x, d.z).length() < z.r + 0.3:
				return Vector3(d.x, 0, d.z) if d.length() > 0.1 else Vector3.RIGHT
		elif z.k == "line" and z.wait < 0.45:
			var side := Vector3(cos(z.yaw), 0, -sin(z.yaw))
			var x := side.dot(h.position - z.p)
			if absf(x) < z.w * 0.5 + 0.3:
				return side * (1.0 if x >= 0.0 else -1.0)
	return Vector3.ZERO

func _hit(h: Hero, dmg: float, unparried := true) -> bool:
	if h.mercy > 0.0 or not h.alive():
		return false
	# (the blow of a boss is scaled up by the game; these keep the numbers of the web game)
	var used := game.boss_hits(h, {"kind": "r" if unparried else "p", "dmg": dmg / 1.5})
	if used:
		h.mercy = 0.5
	return used

func step(dt: float) -> void:
	for z in list.duplicate():
		if _step(z, dt):
			_free(z)
			list.erase(z)

## true when it is over
func _step(z: Dictionary, dt: float) -> bool:
	match z.k:
		"zone":
			z.wait -= dt
			if z.wait > 0.0:
				return false
			var f := _fx(z.p)
			f.pillar(z.r, z.color)
			game.arena.strike_ground(z.p, clampf(z.r * 0.3, 0.3, 0.9))
			f.die(0.22, 0.12)
			Snd.play("thunder" if z.color == COLORS.bolt else "splash" if z.color == COLORS.blood else "boom", 0.5)
			game.shake = maxf(game.shake, 0.25)
			for h: Hero in game.heroes:
				if Vector2(h.position.x - z.p.x, h.position.z - z.p.z).length() < z.r and h.position.y < 1.6:
					_hit(h, z.dmg)
			return true
		"line":
			z.wait -= dt
			if z.wait > 0.0:
				return false
			var f := _fx(z.p, z.yaw)
			f.slab(Vector3(z.w * 0.35, 0.9, z.len), z.color, 3.0)
			f.die(0.18, 0.08)
			Snd.play("cut", 0.7)
			game.shake = maxf(game.shake, 0.3)
			var along := Vector3(sin(z.yaw), 0, cos(z.yaw))
			var side := Vector3(cos(z.yaw), 0, -sin(z.yaw))
			for h: Hero in game.heroes:
				var d: Vector3 = h.position - z.p
				if absf(side.dot(d)) < z.w * 0.5 + 0.25 and absf(along.dot(d)) < z.len * 0.5 and h.position.y < 1.8:
					_hit(h, z.dmg)
			return true
		"cone":
			z.wait -= dt
			if z.wait > 0.0:
				return false
			var fwd := Vector3(sin(z.yaw), 0, cos(z.yaw))
			var f := _fx(z.p + Vector3(0, 1.1, 0))
			var edges := []
			for i in 14:
				var dir := fwd.rotated(Vector3.UP, deg_to_rad(lerpf(-z.a, z.a, i / 13.0)))
				edges.append([z.p + Vector3(0, 1.1, 0) + dir * z.r * 0.45, z.p + Vector3(0, 1.1, 0) + dir * z.r])
			f.position = Vector3.ZERO
			f.arc(edges, z.color, 3.0)
			f.die(0.2, 0.08)
			for h: Hero in game.heroes:
				var d: Vector3 = h.position - z.p
				d.y = 0.0
				if d.length() < z.r and rad_to_deg(fwd.angle_to(d.normalized())) <= z.a:
					_hit(h, z.dmg)
			return true
		"shot":
			var node: Fx = z.node
			if z.wait > 0.0:
				z.wait -= dt
				return false
			z.life -= dt
			var best: Hero = game.boss.target
			if z.back and z.life < 1.3:
				z.dir = z.dir.slerp((game.boss.position + Vector3(0, 1.2, 0) - node.position).normalized(), 1.0 - exp(-6.0 * dt))
			elif z.turn > 0.0 and best and z.life > 1.0:
				var want: Vector3 = (best.position + Vector3(0, 1.1, 0) - node.position).normalized()
				var angle: float = z.dir.angle_to(want)
				if angle > 0.001:
					z.dir = z.dir.slerp(want, minf(1.0, z.turn * dt / angle))
			node.position += z.dir * z.v * dt
			z.trail += dt
			if z.trail > 0.04:
				z.trail = 0.0
				var tail := _fx(Vector3.ZERO)
				tail.streak(node.position, -z.dir * 0.7, z.color)
				tail.die(0.18)
			for h: Hero in game.heroes:
				if h.alive() and (h.position + Vector3(0, 1.1, 0) - node.position).length() < z.r:
					if _hit(h, z.dmg, false):
						return true
			return z.life <= 0.0
		"ring":
			if z.wait > 0.0:
				z.wait -= dt
				z.node.visible = false
				return false
			z.node.visible = true
			z.r += z.v * dt
			var mesh: TorusMesh = z.node.get_child(0).mesh
			mesh.inner_radius = maxf(0.05, z.r - 0.06)
			mesh.outer_radius = z.r + 0.06
			for h: Hero in game.heroes:
				if not z.hit.has(h) and absf(Vector2(h.position.x - z.node.position.x, h.position.z - z.node.position.z).length() - z.r) < 0.35 and h.position.y < 0.6:
					z.hit[h] = true
					_hit(h, z.dmg)
			return z.r > z.max
		"sweep":
			if z.wait > 0.0:
				z.wait -= dt
				return false
			z.x += z.v * dt
			z.node.position = z.dir * z.x
			for h: Hero in game.heroes:
				if not z.hit.has(h) and absf(z.dir.dot(h.position) - z.x) < 0.45 and h.position.y < 1.2:
					z.hit[h] = true
					_hit(h, z.dmg)
			return z.x > game.arena.radius + 3.0
		"pool":
			if z.wait > 0.0:
				z.wait -= dt
				return false
			z.life -= dt
			z.tick -= dt
			for h: Hero in game.heroes:
				if h.alive() and Vector2(h.position.x - z.p.x, h.position.z - z.p.z).length() < z.r and h.position.y < 0.5:
					h.position -= h.wish * 3.5 * dt
					if z.tick <= 0.0:
						h.hp = maxf(1.0, h.hp - z.dmg * 0.5)
			if z.tick <= 0.0:
				z.tick = 0.5
			return z.life <= 0.0
		"pull":
			z.life -= dt
			z.tick -= dt
			for h: Hero in game.heroes:
				if h.alive() and h.st not in ["dodge", "skill"]:
					var d: Vector3 = z.boss.flat(h.position)
					if d.length() > z.boss.radius + 0.6:
						h.position -= d.normalized() * z.v * dt
			if z.tick <= 0.0:
				z.tick = 0.05
				var f := _fx(Vector3.ZERO)
				var a := randf() * TAU
				var from: Vector3 = z.boss.position + Vector3(cos(a) * 6.0, randf_range(0.2, 2.4), sin(a) * 6.0)
				f.streak(from, (z.boss.position + Vector3(0, 1.0, 0) - from).normalized() * 1.8, z.color)
				f.die(0.2)
			return z.life <= 0.0 or z.boss.st != "attack"
		"grab":
			var h: Hero = z.h
			if not h.alive() or z.boss.st in ["die", "broken", "phase"]:
				if z.held:
					h.release()
				return true
			if not z.held:
				z.wait -= dt
				if z.wait > 0.0:
					z.node.position = Vector3(h.position.x, 0, h.position.z) if z.wait > 0.3 else z.node.position
					return false
				var far := Vector2(h.position.x - z.node.position.x, h.position.z - z.node.position.z).length()
				if far > 1.4 or z.boss.flat(h.position).length() > z.reach or h.st in ["dodge", "skill"]:
					return true
				z.held = true
				z.node.visible = false
				h.seize()
				game.announce("ESMURRE J / X PARA ESCAPAR", z.color, 1.4)
				return false
			z.t += dt
			h.position.y = lerpf(h.position.y, 1.0, 1.0 - exp(-6.0 * dt))
			h.hp = maxf(1.0, h.hp - z.drain * dt)
			if int(z.t * 8.0) % 2 == 0:
				var f := _fx(Vector3.ZERO)
				f.bolt(z.boss.position + Vector3(0, 1.4, 0), h.position + Vector3(0, 1.1, 0), z.color, game.cam.position, 0.03, 0.15, 1)
				f.die(0.08)
			if h.struggle >= 6:
				h.release()
				game.note("broke_free")
				game.announce("LIVRE!", h.color, 0.8)
				return true
			if z.t >= z.hold:
				h.release()
				h.mercy = 0.0
				_hit(h, z.dmg)
				return true
			return false
	return true
