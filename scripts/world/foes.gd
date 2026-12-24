class_name WorldFoes
extends Node3D
# the common enemies: each group of the web game waits at its place, wanders, and comes after whoever gets close.
# Bodies exist only near the party; a touch starts a fight against the strongest of the group.

## kind of the web game -> [opponent that stands in for it, its name, life in a fight, strength order, rim]
const KINDS := {
	"w_wraith": ["procession", "Sombra dos Campos", 900.0, 1, Color(0.55, 0.42, 1.0)],
	"w_hollow": ["cultist", "O Oco", 1300.0, 2, Color(0.25, 0.9, 0.62)],
	"w_rime": ["camp", "Andarilho da Geada", 1200.0, 2, Color(0.65, 0.88, 1.0)],
	"w_frozen": ["muster", "Alabardeiro Congelado", 1600.0, 3, Color(0.55, 0.82, 1.0)],
	"w_fiend": ["muster", "Demônio da Muralha", 1700.0, 3, Color(1.0, 0.35, 0.15)],
	"w_demon": ["claw", "Demônio dos Quartos", 2800.0, 4, Color(1.0, 0.16, 0.3)],
	"w_butcher": ["headsman", "Açougueiro", 3400.0, 5, Color(1.0, 0.3, 0.15)],
}
const SEE := 14.0
const LEASH := 34.0
const TOUCH := 1.9
const SPAWN := 85.0
const DROP := 110.0

var world: Node
var groups: Array = []      # {id, home: Vector3, kinds, mul, once, bodies: Array, alert}

func setup(w: Node, list: Array) -> void:
	world = w
	for g: Dictionary in list:
		# the great ones are bosses, placed by the world itself
		if g.get("great", false) or not KINDS.has(g.kinds[0]):
			continue
		var home := Vector3(g.at[0], 0, g.at[1])
		home.y = world.land.height(home.x, home.z)
		groups.append({"id": str(g.id), "home": home, "kinds": g.kinds, "mul": float(g.mul), "once": bool(g.once), "bodies": [], "alert": false})

## what a fight against this group is
func spec(g: Dictionary) -> Dictionary:
	var best: String = g.kinds[0]
	for k: String in g.kinds:
		if KINDS.get(k, KINDS.w_wraith)[3] > KINDS[best][3]:
			best = k
	var info: Array = KINDS[best]
	var count: int = g.kinds.size()
	var foe: String = best if world.opponents.has(best) else info[0]
	var title: String = info[1] + ("" if count == 1 else " (bando de %d)" % count)
	return {"id": g.id, "kind": "group", "foe": foe, "name": title, "hp": info[2] * float(g.mul) * (1.0 + 0.35 * (count - 1)), "once": g.once}

func free_bodies(g: Dictionary) -> void:
	for b: Dictionary in g.bodies:
		b.node.queue_free()
	g.bodies = []
	g.alert = false

func _spawn(g: Dictionary) -> void:
	for i in mini(3, g.kinds.size()):
		var kind: Array = KINDS.get(g.kinds[i], KINDS.w_wraith)
		var foe: String = g.kinds[i] if world.opponents.has(g.kinds[i]) else kind[0]
		if not ResourceLoader.exists("res://assets/fighters/%s.glb" % foe):
			continue
		var f := Fighter.make(foe, kind[4])
		add_child(f)
		var a := TAU * i / 3.0
		var at: Vector3 = world.land.push_out(g.home + Vector3(sin(a), 0, cos(a)) * 1.8, 0.4)
		at.y = world.land.height(at.x, at.z)
		f.position = at
		var ring := MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = 0.55
		t.outer_radius = 0.68
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = (kind[4] as Color) * 1.6
		t.material = m
		ring.mesh = t
		ring.scale.y = 0.1
		ring.position.y = 0.08
		f.add_child(ring)
		g.bodies.append({"node": f, "home": at, "goal": at, "rest": randf() * 3.0, "yaw": randf() * TAU})

func _anim(f: Fighter, speed: float) -> void:
	var want := "idle"
	if speed > 0.1:
		want = "run" if speed > 3.0 and f.anim.has_animation("run") else "walk"
	if f.anim.current_animation != want and f.anim.has_animation(want):
		f.anim.play(want, 0.2)
	f.anim.speed_scale = clampf(speed / (5.0 if want == "run" else 1.8), 0.7, 1.8) if speed > 0.1 else 1.0

## returns the group that reached the leader in this step, or an empty one
func step(dt: float, leader: Vector3, safe: bool) -> Dictionary:
	var caught := {}
	for g: Dictionary in groups:
		var d: float = Vector2(leader.x - g.home.x, leader.z - g.home.z).length()
		var gone: bool = g.id in world.state.cleared
		if g.bodies.is_empty():
			if not gone and d < SPAWN:
				_spawn(g)
			continue
		if gone or d > DROP:
			free_bodies(g)
			continue
		var near := 1e9
		for b: Dictionary in g.bodies:
			near = minf(near, Vector2(leader.x - b.node.position.x, leader.z - b.node.position.z).length())
		if safe or d > LEASH:
			g.alert = false
		elif near < SEE and absf(leader.y - g.home.y) < 9.0:
			g.alert = true
		for b: Dictionary in g.bodies:
			var f: Fighter = b.node
			var goal: Vector3 = b.goal
			var pace := 1.6
			if g.alert:
				goal = leader
				pace = 5.4
			else:
				b.rest -= dt
				if b.rest <= 0.0:
					b.rest = randf_range(3.0, 7.0)
					var a := randf() * TAU
					b.goal = b.home + Vector3(sin(a), 0, cos(a)) * randf_range(1.0, 5.0)
					goal = b.goal
			var to := goal - f.position
			to.y = 0.0
			var speed := 0.0
			if to.length() > 0.6:
				var before := f.position
				f.position = world.land.walk(f.position, to.normalized() * minf(pace * dt, to.length()))
				speed = Vector2(f.position.x - before.x, f.position.z - before.z).length() / maxf(dt, 0.001)
				b.yaw = lerp_angle(b.yaw, atan2(to.x, to.z), 1.0 - exp(-8.0 * dt))
			f.rotation.y = b.yaw
			_anim(f, speed)
			if not safe and caught.is_empty() and Vector2(leader.x - f.position.x, leader.z - f.position.z).length() < TOUCH and absf(leader.y - f.position.y) < 2.0:
				caught = g
	return caught
