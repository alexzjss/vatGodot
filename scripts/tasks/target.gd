class_name TaskTarget
extends Node3D
# something of the battle that stands on the floor and can be struck: a light, a chain post, a root, a lock

signal struck(h: Hero, heavy: bool)
signal broken

var game: Game
var kind := ""
var hp := 1.0
var max_hp := 1.0
var radius := 0.6
var color := Color.WHITE
var priority := true     # the computer's heroes go for it
var active := true       # can be struck now
var lit := true          # shown as burning / charged
var gone := false
var label := ""
var bar := true
var shake := 0.0
var glows: Array = []    # [mesh, colour, energy]
var light: OmniLight3D
var body: Node3D
var ring: MeshInstance3D

func build(g: Game, what: String, life: float, c: Color) -> void:
	game = g
	kind = what
	hp = life
	max_hp = life
	color = c
	body = Node3D.new()
	add_child(body)
	var stone := _mat(Color(0.17, 0.14, 0.22))
	var iron := _mat(Color(0.07, 0.06, 0.09))
	match what:
		"lamp", "candle":
			var h := 1.4 if what == "lamp" else 0.7
			_part(_cyl(0.09, 0.26, h), stone, Vector3(0, h * 0.5, 0))
			_part(_cyl(0.3, 0.16, 0.2), iron, Vector3(0, h + 0.1, 0))
			_glow(_ball(0.19 if what == "lamp" else 0.1), c, 4.0, Vector3(0, h + 0.34, 0))
		"mark":   # a place of the scenery: only the circle on the ground
			radius = 0.9
		"fire":
			for s in [[0.0, 0.0, 0.3, 0.9], [0.22, 0.1, 0.18, 0.6], [-0.2, -0.12, 0.2, 0.7]]:
				_glow(_cyl(0.0, s[2], s[3]), c, 3.0, Vector3(s[0], 0.2 + s[3] * 0.5, s[1]))
			radius = 0.8
		"post":
			_part(_cyl(0.28, 0.42, 2.0), stone, Vector3(0, 1.0, 0))
			_part(_cyl(0.46, 0.46, 0.16), iron, Vector3(0, 1.6, 0))
			_glow(_torus(0.34, 0.46), c, 3.0, Vector3(0, 2.05, 0))
			radius = 0.8
		"root":
			for i in 6:
				var a := TAU * i / 6.0
				var s := _part(_cyl(0.02, 0.2, 1.5), _mat(Color(0.22, 0.05, 0.05)), Vector3(sin(a) * 0.3, 0.6, cos(a) * 0.3))
				s.rotation = Vector3(cos(a) * 0.45, 0, -sin(a) * 0.45)
			_glow(_ball(0.3), c, 3.0, Vector3(0, 1.0, 0))
			radius = 0.8
		"rod":
			_part(_cyl(0.05, 0.14, 3.0), iron, Vector3(0, 1.5, 0))
			_part(_cyl(0.4, 0.5, 0.2), stone, Vector3(0, 0.1, 0))
			_glow(_ball(0.17), c, 4.0, Vector3(0, 3.1, 0))
		"cage":
			for i in 10:
				var a := TAU * i / 10.0
				_part(_cyl(0.035, 0.035, 2.2), iron, Vector3(sin(a) * 0.65, 1.1, cos(a) * 0.65))
			_part(_cyl(0.72, 0.72, 0.12), iron, Vector3(0, 2.25, 0))
			_glow(_ball(0.2), c, 3.0, Vector3(0, 1.2, 0.7))
			radius = 1.0
		"bell":
			_part(_cyl(0.2, 0.5, 0.65), _mat(Color(0.55, 0.38, 0.12)), Vector3(0, 1.5, 0))
			_part(_cyl(0.02, 0.02, 5.0), iron, Vector3(0, 4.3, 0))
			_glow(_torus(0.46, 0.53), c, 2.5, Vector3(0, 1.18, 0))
		"lance":
			var shaft := _part(_cyl(0.07, 0.09, 4.2), iron, Vector3(0, 2.0, 0))
			shaft.rotation.z = 0.12
			_glow(_cyl(0.0, 0.2, 0.8), c, 4.0, Vector3(-0.3, 4.3, 0))
			radius = 0.8
		"thread", "soul":
			_glow(_ball(0.34), c, 2.5, Vector3(0, 1.4, 0))
			_glow(_torus(0.5, 0.58), c, 2.0, Vector3(0, 1.4, 0))
		_:  # pylon
			_part(_box(Vector3(0.7, 1.6, 0.7)), stone, Vector3(0, 0.8, 0))
			_glow(_box(Vector3(0.4, 0.4, 0.4)), c, 3.0, Vector3(0, 1.95, 0))
			radius = 0.8
	ring = _glow(_torus(radius + 0.12, radius + 0.2), c, 2.0, Vector3(0, 0.05, 0))
	ring.scale.y = 0.15
	light = OmniLight3D.new()
	light.light_color = c
	light.light_energy = 2.0
	light.omni_range = 5.0
	light.position.y = 1.8
	add_child(light)

func open() -> bool:
	return active and not gone

## a blow of a hero; heavy ones count double
func hit(h: Hero, dmg: float, heavy: bool, _clip: String) -> bool:
	if not open():
		return false
	shake = 0.3
	hp -= 3.0 if dmg >= 400.0 else 2.0 if heavy else 1.0
	struck.emit(h, heavy)
	if hp <= 0.0 and active:
		hp = 0.0
		broken.emit()
	return true

func set_lit(on: bool) -> void:
	lit = on
	for g in glows:
		var m: StandardMaterial3D = g[0].material_override
		var e: float = g[2] if on else 0.12
		m.albedo_color = Color(g[1].r * e, g[1].g * e, g[1].b * e)
	light.visible = on

func recolor(c: Color) -> void:
	color = c
	light.light_color = c
	for g in glows:
		g[1] = c
	set_lit(lit)

## broken for good: pieces fly and it is gone
func shatter() -> void:
	if gone:
		return
	gone = true
	var f := Fx.new()
	game.add_child(f)
	var p := position + Vector3(0, 1.1, 0)
	f.impact(p, color, game.cam.position, 1.2)
	f.ring(position * Vector3(1, 0, 1), 1.0, color)
	f.die(0.4, 0.1)
	Snd.play("break", 0.8)

func step(dt: float) -> void:
	shake = maxf(0.0, shake - dt)
	body.position = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * shake * 0.12
	ring.visible = active and lit
	ring.rotate_y(dt)

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.roughness = 0.8
	m.rim_enabled = true
	m.rim = 0.6
	return m

func _part(mesh: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	body.add_child(mi)
	return mi

func _glow(mesh: Mesh, c: Color, e: float, at: Vector3) -> MeshInstance3D:
	var mi := _part(mesh, Fx.glow(c, e), at)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glows.append([mi, c, e])
	return mi

func _cyl(top: float, bottom: float, h: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.radial_segments = 14
	return m

func _ball(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	return m

func _box(s: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = s
	return m

func _torus(a: float, b: float) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = a
	m.outer_radius = b
	return m
