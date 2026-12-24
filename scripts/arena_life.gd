class_name ArenaLife
extends Node3D
# what moves in the background: flocks, shafts of light, eyes in the dark, storms, floating rocks...

const FLYER := preload("res://shaders/stage_flyer.gdshader")
const BEAM := preload("res://shaders/stage_beam.gdshader")

var arena: Arena
var rng := RandomNumberGenerator.new()
var radius := 13.0
var accent := Color.WHITE
var time := 0.0
var startled := 0.0

var flocks: Array = []    # [MultiMesh, [[radius, height, phase, speed, size]]]
var eyes: Array = []      # [node, phase]
var rocks: Array = []     # [node, home, phase]
var sweeps: Array = []    # [node, base yaw, phase]
var blinks: Array = []    # [node, phase, rate]
var falls: Array = []     # [node, phase]
var storm_wait := -1.0
var storm_t := 9.0
var storm_light: DirectionalLight3D
var sparks_wait := -1.0

func setup(a: Arena, kinds: Array) -> void:
	arena = a
	radius = a.radius
	accent = a.theme.accent
	rng.seed = hash(a.place) + 31
	for k: String in kinds:
		match k:
			"birds": _flock(18, Color(0.05, 0.03, 0.07), 0.45, 6.0, 0.14)
			"crows": _flock(12, Color(0.008, 0.005, 0.012), 0.5, 5.0, 0.11)
			"gulls": _flock(12, Color(0.55, 0.60, 0.68), 0.55, 4.0, 0.10)
			"bats": _flock(20, Color(0.012, 0.004, 0.02), 0.34, 13.0, 0.28)
			"butterflies": _flock(14, accent.lerp(Color(1.0, 0.8, 0.4), 0.5), 0.11, 16.0, 0.10, true)
			"rays": _rays()
			"searchlights": _searchlights()
			"eyes": _eyes()
			"rocks": _rocks()
			"storm": _storm()
			"meteors": _meteors()
			"flashes": _flashes()
			"lanterns": _lanterns()
			"flames": _flames()
			"sparks": sparks_wait = 1.0

func _count(n: int) -> int:
	return maxi(1, int(n * Settings.pick(0.45, 0.75, 1.0)))

func _spot(from: float, to: float, low: float, high: float) -> Vector3:
	var a := rng.randf() * TAU
	var d := rng.randf_range(from, to)
	return Vector3(sin(a) * d, rng.randf_range(low, high), cos(a) * d)

func _wing() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]:
		for v in [Vector3(0, 0, -0.22), Vector3(side, 0, 0.05), Vector3(side * 0.45, 0, 0.12),
				Vector3(0, 0, -0.22), Vector3(side * 0.45, 0, 0.12), Vector3(0, 0, 0.28)]:
			st.add_vertex(v)
	return st.commit()

func _flock(n: int, color: Color, size: float, beat: float, speed: float, low := false) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _wing()
	mm.instance_count = _count(n)
	var birds := []
	var lead := rng.randf() * TAU
	for i in mm.instance_count:
		birds.append([
			rng.randf_range(radius - 1.0, radius + 4.0) if low else rng.randf_range(radius + 1.0, radius + 10.0),
			rng.randf_range(0.6, 2.4) if low else rng.randf_range(4.5, 9.0),
			lead + rng.randf_range(-0.7, 0.7) + (PI if i % 3 == 0 else 0.0),
			speed * rng.randf_range(0.85, 1.15), size * rng.randf_range(0.7, 1.2)])
	var m := ShaderMaterial.new()
	m.shader = FLYER
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("beat", beat)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-40, -5, -40), Vector3(80, 30, 80))
	add_child(mi)
	flocks.append([mm, birds])
	_fly()

func _fly() -> void:
	for f in flocks:
		var mm: MultiMesh = f[0]
		for i in f[1].size():
			var b: Array = f[1][i]
			var a: float = b[2] + time * b[3]
			var d: float = b[0] + sin(time * 0.37 + b[2] * 5.0) * 1.6
			var y: float = b[1] + sin(time * 0.9 + b[2] * 7.0) * 0.5 + startled * 2.0
			var basis_ := Basis(Vector3.UP, a - PI * 0.5) * Basis(Vector3.BACK, -0.25)
			mm.set_instance_transform(i, Transform3D(basis_.scaled(Vector3.ONE * float(b[4])), Vector3(sin(a) * d, y, cos(a) * d)))

func _beam(top: float, bottom: float, length: float, color: Color, power: float) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = length
	c.radial_segments = 24
	c.cap_top = false
	c.cap_bottom = false
	var m := ShaderMaterial.new()
	m.shader = BEAM
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("power", power)
	var mi := MeshInstance3D.new()
	mi.mesh = c
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _rays() -> void:
	var color := accent.lerp(Color(0.8, 0.85, 1.0), 0.5)
	for i in _count(6):
		var a := -PI + TAU * (i + 0.3) / 6.0 + rng.randf() * 0.4
		var beam := _beam(0.25, rng.randf_range(1.0, 2.2), 15.0, color, rng.randf_range(0.07, 0.14))
		beam.position = Vector3(sin(a), 0, cos(a)) * rng.randf_range(radius * 0.8, radius + 2.0) + Vector3(0, 6.8, 0)
		beam.rotation = Vector3(0.22, 0, 0.32)
		add_child(beam)

func _searchlights() -> void:
	for i in _count(4):
		var a := TAU * (i + 0.5) / 4.0
		var pivot := Node3D.new()
		pivot.position = Vector3(sin(a), 0, cos(a)) * (radius + 12.0)
		var beam := _beam(2.4, 0.25, 34.0, accent.lerp(Color.WHITE, 0.5), 0.14)
		beam.position.y = 17.0
		pivot.add_child(beam)
		add_child(pivot)
		sweeps.append([pivot, a, rng.randf() * TAU])

func _quad(size: float, color: Color, power: float, shape := 0) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	# a lone mesh, not a particle: the mote shader reads its size from the node's scale
	mi.material_override = ArenaWeather.material(shape, color, true, power, 1.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _eyes() -> void:
	for i in _count(9):
		var pair := Node3D.new()
		pair.position = _spot(radius + 1.5, radius + 6.0, 0.6, 2.6)
		for s in [-0.14, 0.14]:
			var e := _quad(0.11, accent, 3.5)
			e.position = Basis(Vector3.UP, atan2(-pair.position.x, -pair.position.z)) * Vector3(s, 0, 0)
			pair.add_child(e)
		add_child(pair)
		eyes.append([pair, rng.randf() * 20.0])

func _rocks() -> void:
	var st := arena._mat(Color(0.12, 0.10, 0.17), Color(0.26, 0.20, 0.27), 1.8, {"moss_amount": 0.15})
	for i in _count(26):
		var rock := SphereMesh.new()
		var s := rng.randf_range(0.25, 1.3)
		rock.radius = s
		rock.height = s * 1.5
		rock.radial_segments = 6
		rock.rings = 3
		var p := _spot(radius + 5.0, radius + 16.0, 0.0, 9.0)
		var mi := arena._put(rock, st, p, Vector3(rng.randf() * 3, rng.randf() * 3, rng.randf() * 3), self)
		rocks.append([mi, p, rng.randf() * TAU])
		# a few shine from a crack below
		if i % 4 == 0:
			var g := _quad(s * 0.9, accent, 1.2)
			g.position = p + Vector3(0, -s * 0.9, 0)
			add_child(g)

func _storm() -> void:
	storm_wait = 1.5
	storm_light = DirectionalLight3D.new()
	storm_light.light_color = Color(0.75, 0.82, 1.0)
	storm_light.light_energy = 0.0
	storm_light.rotation_degrees = Vector3(-55, 30, 0)
	add_child(storm_light)

func _strike_sky() -> void:
	storm_t = 0.0
	var a := PI + rng.randf_range(-1.6, 1.6)
	var base := Vector3(sin(a), 0, cos(a)) * (radius + rng.randf_range(12.0, 22.0))
	var f := Fx.new()
	add_child(f)
	f.bolt(base + Vector3(rng.randf_range(-4, 4), 24.0, 0), base + Vector3(0, 1.0, 0), Color(0.6, 0.72, 1.0), Vector3.ZERO, 0.07, 1.2, 4)
	f.die(0.25, 0.08)

func _meteors() -> void:
	for i in _count(5):
		var m := Node3D.new()
		var head := _quad(0.55, accent.lerp(Color.WHITE, 0.4), 3.0)
		m.add_child(head)
		for k in 6:
			var tail := _quad(0.45 - k * 0.055, accent, 1.8 - k * 0.22)
			tail.position = Vector3(0.28, 0.6, 0) * float(k + 1) * 0.6
			m.add_child(tail)
		add_child(m)
		falls.append([m, rng.randf(), rng.randf() * TAU])

func _flashes() -> void:
	for i in _count(24):
		var q := _quad(0.4, Color(1.0, 0.95, 0.85), 3.0, 1)
		q.position = _spot(radius + 2.5, radius + 9.0, 1.8, 5.5)
		q.visible = false
		add_child(q)
		blinks.append([q, rng.randf() * 30.0, rng.randf_range(0.25, 0.7)])

func _lanterns() -> void:
	for i in _count(16):
		var p := _spot(radius + 1.0, radius + 9.0, 3.0, 9.0)
		var q := _quad(rng.randf_range(0.35, 0.6), Color(1.0, 0.55, 0.18), 2.4)
		q.position = p
		add_child(q)
		rocks.append([q, p, rng.randf() * TAU])

func _flames() -> void:
	for i in 10:
		var a := TAU * (i + 0.5) / 10.0 + rng.randf() * 0.2
		var p := Vector3(sin(a), 0, cos(a)) * (radius + rng.randf_range(0.8, 2.5))
		arena.flame(self, p, rng.randf_range(0.5, 1.3))
		if i % 3 == 0:
			arena.lamp(p + Vector3(0, 1.2, 0), Color(1.0, 0.46, 0.14), 2.2, 8.0, self)

## the background notices a heavy blow
func startle(power: float) -> void:
	startled = maxf(startled, minf(power, 1.2))

func _process(dt: float) -> void:
	time += dt
	startled = maxf(0.0, startled - dt * 0.5)
	if not flocks.is_empty():
		for f in flocks:
			for b in f[1]:
				b[2] += dt * b[3] * startled * 2.0
		_fly()
	for e in eyes:
		var t: float = fmod(time + e[1], 11.0)
		e[0].visible = t > 2.0 and t < 8.5 and absf(t - 5.0) > 0.08 and startled < 0.3
	for r in rocks:
		r[0].position = r[1] + Vector3(0, sin(time * 0.5 + r[2]) * 0.45, 0)
		if r[0] is MeshInstance3D and r[0].mesh is SphereMesh:
			r[0].rotate_y(dt * 0.1)
	for s in sweeps:
		s[0].rotation = Vector3(sin(time * 0.31 + s[2]) * 0.45, 0, sin(time * 0.23 + s[2] * 2.0) * 0.45)
	for b in blinks:
		b[0].visible = fmod(time * b[2] + b[1], 4.0) < 0.05
	for m in falls:
		var t: float = fmod(time * 0.16 + m[1], 1.0)
		var a: float = m[2]
		m[0].position = Vector3(sin(a) * (radius + 22.0), 26.0 * (1.0 - t), cos(a) * (radius + 22.0)) - Vector3(0.45, 0, 0) * t * 26.0
	if storm_wait >= 0.0:
		storm_wait -= dt
		if storm_wait <= 0.0:
			storm_wait = rng.randf_range(4.0, 11.0)
			_strike_sky()
		storm_t += dt
		# two quick blinks, gentle when the player asked for weak flashes
		var k := 0.0
		if storm_t < 0.5:
			k = (1.0 if storm_t < 0.07 or (storm_t > 0.14 and storm_t < 0.2) else maxf(0.0, 0.5 - storm_t)) * (0.25 + 0.75 * Settings.flash)
		storm_light.light_energy = k * 2.2
		arena.sky_flash(k)
	if sparks_wait >= 0.0:
		sparks_wait -= dt
		if sparks_wait <= 0.0:
			sparks_wait = rng.randf_range(0.7, 2.5)
			var p := _spot(radius - 0.5, radius + 1.5, 2.5, 4.5)
			var f := Fx.new()
			add_child(f)
			for i in 14:
				var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1.4, 0.4), rng.randf_range(-1, 1)).normalized()
				f.streak(p + d * rng.randf_range(0.1, 0.6), d * rng.randf_range(0.1, 0.35), Color(1.0, 0.75, 0.3))
			f.die(0.25, 0.1)
