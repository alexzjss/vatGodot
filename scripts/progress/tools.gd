class_name Tools
extends RefCounted
# As ferramentas que se apontam: o rifle (mira por cima do ombro, na cabeça quase em dobro) e a picareta
# (fica onde caiu até alguém passar por cima).

const HEAD := 150.0
const BODY := 85.0

var kit: Kit
var aiming := false
var aim := Vector2.ZERO    # metros do peito do alvo: direita, para cima
var time := 0.0
var shot := false
var held_mesh: Array = []  # [mesh, material] que estava na mão
var axe := {}              # {node, at, t} enquanto a picareta está no chão

func _init(k: Kit) -> void:
	kit = k

# ---- o que está na mão ----
func _draw_in_hand(model: String) -> void:
	var mi := kit.weapon_mesh()
	if mi == null:
		return
	held_mesh = [mi.mesh, mi.get_surface_override_material(0), mi.visible]
	kit.put_model(mi, model)
	mi.visible = true

func _put_away() -> void:
	var mi := kit.weapon_mesh()
	if mi != null and not held_mesh.is_empty():
		mi.mesh = held_mesh[0]
		mi.set_surface_override_material(0, held_mesh[1])
		mi.visible = held_mesh[2]
	held_mesh = []

# ---- rifle ----
func start_rifle() -> void:
	aiming = true
	shot = false
	time = 0.0
	aim = Vector2(randf_range(-0.5, 0.5), randf_range(-0.35, 0.15))
	_draw_in_hand("rifle")
	Snd.play("ui", 0.7, 0.0)

## mouse, in pixels
func nudge(rel: Vector2) -> void:
	aim += Vector2(rel.x, -rel.y) * 0.004

func _chest() -> Vector3:
	var b: Boss = kit.hero.game.boss
	return b.position + Vector3(0, 1.15 + b.tall * 0.4, 0)

func _head() -> Vector3:
	return kit.hero.game.boss.fig.bone_position("head")

## where the sight is, in the world
func point() -> Vector3:
	var h := kit.hero
	var to := h.flat(_chest()).normalized()
	var right := to.cross(Vector3.UP)
	var sway := Vector2(sin(time * 2.3), cos(time * 3.1)) * 0.035
	return _chest() + right * (aim.x + sway.x) + Vector3(0, aim.y + sway.y, 0)

## "head", "body" or ""
func on_target() -> String:
	var boss: Boss = kit.hero.game.boss
	var p := point()
	var cam_dir := kit.hero.flat(_chest()).normalized()
	var off := p - _head()
	off -= cam_dir * off.dot(cam_dir)
	if off.length() < 0.24 + boss.tall * 0.12:
		return "head"
	var flat := p - boss.position
	flat.y = 0.0
	flat -= cam_dir * flat.dot(cam_dir)
	if flat.length() < boss.radius and p.y > boss.position.y + 0.1 and p.y < boss.position.y + 1.7 + boss.tall:
		return "body"
	return ""

func _fire() -> void:
	shot = true
	var h := kit.hero
	var g: Game = h.game
	var on := on_target()
	var from := h.position + Vector3(0, 1.45, 0) + h.forward() * 0.8
	var end := point() if on != "" else from + (point() - from).normalized() * 30.0
	var f := kit._fx(Vector3.ZERO)
	f.beam(from, end, 0.035, Color(1.0, 0.85, 0.5))
	f.die(0.16, 0.04)
	kit._fx(from).burst(Color(1.0, 0.7, 0.3), 0.7).die(0.2)
	Snd.play("boom", 0.8)
	g.shake = maxf(g.shake, 0.4)
	h.set_state("skill", "gunshot", 0.04)
	g.note("shot")
	if on == "":
		g.announce("ERROU", Color(0.75, 0.72, 0.8), 0.6)
		return
	if on == "head":
		g.announce("NA CABEÇA!", Color(1.0, 0.8, 0.3), 0.8)
		g.note("headshot")
		g.lines = 1.0
	kit._fx(end).burst(Color(1.0, 0.85, 0.5), 1.2 if on == "head" else 0.7).die(0.25)
	kit.hit(HEAD if on == "head" else BODY, 18.0 if on == "head" else 8.0, "heavy" if on == "head" else "")

# ---- o relógio ----
func step(dt: float) -> void:
	_axe(dt)
	if not aiming:
		return
	var h := kit.hero
	if h.st != "skill" or kit.key != "rifle":
		aiming = false
		_put_away()
		return
	time += dt
	var g: Game = h.game
	if not shot:
		h.face(h.flat(g.boss.position), dt, 20.0)
		# the body holds at the drawn aim
		h.t = 0.3
		h.fig.anim.speed_scale = 1.0
		if h.driven:
			var v := Input.get_vector("left", "right", "up", "down")
			aim += Vector2(v.x, -v.y) * 2.2 * dt
			aim = aim.clamp(Vector2(-2.2, -1.2), Vector2(2.2, 1.6 + g.boss.tall))
			if h.buffer == "dodge" or h.buffer == "parry":
				aiming = false
				_put_away()
				h.set_state("idle")
				return
			var let_go := time > 0.25 and not Input.is_action_pressed("tool")
			if h.buffer == "light" or time > 6.0 or let_go and time > 0.6:
				h.buffer = ""
				_fire()
		elif time > 0.55:
			aim = Vector2(0, _head().y - _chest().y) if randf() < 0.25 else Vector2.ZERO
			_fire()
	elif h.t > 0.5:
		aiming = false
		_put_away()
		h.set_state("idle")

func camera(cam: Camera3D) -> void:
	var h := kit.hero
	var d := h.flat(_chest()).normalized()
	var right := d.cross(Vector3.UP)
	var want := h.position - d * 1.7 + right * 0.75 + Vector3(0, 1.85, 0)
	cam.position = cam.position.lerp(want, 0.25)
	cam.look_at(cam.position + (_chest() - cam.position), Vector3.UP)
	cam.fov = 42

# ---- picareta ----
func throw_axe() -> void:
	var h := kit.hero
	var g: Game = h.game
	var holder := Node3D.new()
	var scene: Node = load("res://assets/weapons/picareta.glb").instantiate()
	var src: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var mi := MeshInstance3D.new()
	mi.mesh = src.mesh
	mi.material_override = kit.steel()
	mi.position.y = -0.15
	holder.add_child(mi)
	scene.free()
	g.add_child(holder)
	var from := h.position + Vector3(0, 1.3, 0)
	holder.position = from
	axe = {"node": holder, "t": 0.0, "down": false}
	var state := axe
	g.field.add(holder, func(dt: float, t: float) -> bool:
		if not state.down:
			var u := minf(1.0, t / 0.22)
			holder.position = from.lerp(g.boss.position + Vector3(0, 1.1, 0), u)
			holder.rotation.x = t * 30.0
			if u >= 1.0:
				state.down = true
				Snd.play("hit_heavy")
				kit.hit(95.0, 40.0, "heavy")
				var back := g.boss.flat(h.position).normalized()
				# it glances off him and lands to one side
				var side := back.cross(Vector3.UP) * (1.0 if randf() < 0.5 else -1.0)
				holder.position = (g.boss.position + side * (g.boss.radius + 1.6)) * Vector3(1, 0, 1) + Vector3(0, 0.3, 0)
				holder.rotation = Vector3(2.6, randf() * TAU, 0)
			return true
		return not state.has("gone"))

func _axe(dt: float) -> void:
	if axe.is_empty():
		return
	axe.t += dt
	if not is_instance_valid(axe.node):
		axe = {}
		return
	var at: Vector3 = axe.node.position
	var near := Vector2(at.x - kit.hero.position.x, at.z - kit.hero.position.z).length() < 1.3
	# walked over, or long enough on the floor that somebody kicks it back to him
	if axe.down and (near and kit.hero.alive() or axe.t > 10.0):
		axe.gone = true
		axe = {}
		if near:
			Snd.play("guard", 0.6)
