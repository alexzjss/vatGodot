class_name TaskCivilian
extends Node3D
# somebody who is not fighting: cowers where they are, runs for the door when let go, and falls to one blow.
# The web game draws these with their own models; here they are built from simple shapes with the same ink line.

const COATS := [Color(0.36, 0.42, 0.38), Color(0.54, 0.35, 0.32), Color(0.48, 0.35, 0.24), Color(0.31, 0.4, 0.5), Color(0.27, 0.33, 0.43), Color(0.49, 0.48, 0.31)]

var game: Game
var st := "cower"    # cower, plead, run, stand, down
var t := 0.0
var exit := Vector3.ZERO
var away := false
var lost := false
var body: Node3D
var arms: Array = []
var ring: MeshInstance3D

func build(g: Game, look: int) -> void:
	game = g
	body = Node3D.new()
	add_child(body)
	var coat := _mat(COATS[look % COATS.size()])
	var dark := _mat(Color(0.14, 0.12, 0.17))
	var skin := _mat(Color(0.86, 0.64, 0.52))
	for s in [-0.13, 0.13]:
		_capsule(dark, 0.09, 0.8, Vector3(s, 0.4, 0))
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.19
	trunk.bottom_radius = 0.33 if look % 2 else 0.26
	trunk.height = 0.75
	_part(trunk, coat, Vector3(0, 1.1, 0))
	var head := SphereMesh.new()
	head.radius = 0.17
	head.height = 0.36
	_part(head, skin, Vector3(0, 1.68, 0))
	var hair := SphereMesh.new()
	hair.radius = 0.185
	hair.height = 0.26
	_part(hair, _mat([Color(0.2, 0.12, 0.09), Color(0.5, 0.47, 0.44), Color(0.32, 0.2, 0.1)][look % 3]), Vector3(0, 1.77, -0.02))
	for s in [-1.0, 1.0]:
		var a := Node3D.new()
		a.position = Vector3(s * 0.25, 1.42, 0)
		body.add_child(a)
		var m := CapsuleMesh.new()
		m.radius = 0.065
		m.height = 0.62
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = coat
		mi.position.y = -0.28
		a.add_child(mi)
		arms.append(a)
	var tm := TorusMesh.new()
	tm.inner_radius = 0.55
	tm.outer_radius = 0.62
	ring = MeshInstance3D.new()
	ring.mesh = tm
	ring.material_override = Fx.glow(Color(0.4, 1.0, 0.6), 1.6)
	ring.scale.y = 0.15
	ring.position.y = 0.05
	add_child(ring)

func held() -> bool:
	return not lost and not away and st in ["cower", "plead"]

func flee(door: Vector3) -> void:
	if lost or away or st == "run":
		return
	exit = door
	st = "run"
	t = 0.0

func fall() -> void:
	if lost:
		return
	lost = true
	st = "down"
	t = 0.0
	Snd.play("hurt", 0.8)
	var f := Fx.new()
	game.add_child(f)
	f.impact_burst(position + Vector3(0, 1.0, 0), Color(1.0, 0.15, 0.3), game.cam.position, 0.6)
	f.die(0.2, 0.05)

func step(dt: float) -> void:
	t += dt
	ring.visible = not lost
	match st:
		"cower", "plead":
			body.scale.y = 0.72 if st == "cower" else 0.85
			body.position.x = sin(t * 17.0) * 0.012
			for i in 2:
				arms[i].rotation = Vector3(-2.3, 0, (0.5 if i == 0 else -0.5))
		"stand":
			body.scale.y = 1.0
			for a: Node3D in arms:
				a.rotation = Vector3.ZERO
		"run":
			body.scale.y = 1.0
			var d := exit - position
			d.y = 0.0
			position += d.normalized() * minf(4.6 * dt, d.length())
			rotation.y = atan2(d.x, d.z)
			body.position.y = absf(sin(t * 11.0)) * 0.09
			for i in 2:
				arms[i].rotation = Vector3(sin(t * 11.0 + i * PI) * 1.1, 0, 0)
			if d.length() < 0.4:
				away = true
				visible = false
		"down":
			body.scale.y = 1.0
			body.rotation.x = lerpf(body.rotation.x, -1.55, 1.0 - exp(-9.0 * dt))
			body.position.y = lerpf(body.position.y, 0.12, 1.0 - exp(-9.0 * dt))

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.roughness = 0.9
	m.rim_enabled = true
	m.rim = 0.7
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = Color(0.012, 0.006, 0.022)
	ink.cull_mode = BaseMaterial3D.CULL_FRONT
	ink.grow = true
	ink.grow_amount = 0.014
	m.next_pass = ink
	return m

func _part(mesh: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	body.add_child(mi)
	return mi

func _capsule(mat: Material, r: float, h: float, at: Vector3) -> void:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = h
	_part(m, mat, at)
