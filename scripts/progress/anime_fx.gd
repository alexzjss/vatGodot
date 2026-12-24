class_name AFx
extends Fx
# Os efeitos das habilidades: grandes, claros e rápidos.

static func at(g: Node, p := Vector3.ZERO) -> AFx:
	var f := AFx.new()
	g.add_child(f)
	f.position = p
	return f

## a flat crescent of light; tilt: roll of the blade, the arc opens towards +Z turned by yaw
func crescent(color: Color, radius: float, yaw: float, tilt: float, width := 0.45, span := 2.6) -> AFx:
	var basis_ := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, tilt)
	for layer in [[width, color, 1.4], [width * 0.3, Color(1, 0.97, 0.92), 2.6]]:
		var pts := PackedVector3Array()
		var n := 20
		for i in n:
			var a0 := -span * 0.5 + span * i / n
			var a1 := -span * 0.5 + span * (i + 1) / n
			var w0: float = layer[0] * sin(PI * (i + 0.02) / n)
			var w1: float = layer[0] * sin(PI * (i + 0.98) / n)
			var p := func(a: float, r: float) -> Vector3: return basis_ * Vector3(sin(a) * r, 0, cos(a) * r)
			pts.append_array(PackedVector3Array([p.call(a0, radius - w0), p.call(a0, radius), p.call(a1, radius), p.call(a0, radius - w0), p.call(a1, radius), p.call(a1, radius - w1)]))
		_tri(pts, Fx.glow(layer[1], layer[2]))
	return self

## a beam from a to b (local), with a white core and rings along it
func beam(a: Vector3, b: Vector3, width: float, color: Color) -> AFx:
	var d := b - a
	var basis_ := Basis(Quaternion(Vector3.UP, d.normalized()))
	for layer in [[width, color, 1.4], [width * 0.45, Color(0.95, 0.98, 1.0), 5.0]]:
		var c := CylinderMesh.new()
		c.top_radius = layer[0] * 0.8
		c.bottom_radius = layer[0]
		c.height = d.length()
		var mi := _add(c, Fx.glow(layer[1], layer[2]))
		mi.transform = Transform3D(basis_, a + d * 0.5)
		mi.scale = Vector3(0.2, 1, 0.2)
		create_tween().tween_property(mi, "scale", Vector3.ONE, 0.07)
	for i in int(d.length() / 1.6):
		var t := TorusMesh.new()
		t.inner_radius = width * 1.6
		t.outer_radius = width * 1.9
		var mi := _add(t, Fx.glow(color, 2.0))
		mi.transform = Transform3D(basis_, a + d.normalized() * (0.8 + i * 1.6))
		create_tween().tween_property(mi, "scale", Vector3(1.8, 1, 1.8), 0.3)
	light(a + d * 0.5, color, 3.0, 8.0)
	return self

func light(p: Vector3, color: Color, energy: float, reach: float) -> void:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	add_child(l)

## rings that grow along the floor
func shock(color: Color, from: float, to: float, time := 0.35, y := 0.08) -> AFx:
	for k in 2:
		var t := TorusMesh.new()
		t.inner_radius = 0.93 - k * 0.03
		t.outer_radius = 1.0
		t.rings = 72
		var mi := _add(t, Fx.glow(color if k == 0 else Color(1, 0.95, 0.9), 1.6 if k == 0 else 1.2))
		mi.position.y = y
		mi.scale = Vector3(from, 0.3, from)
		create_tween().tween_property(mi, "scale", Vector3(to, 0.3, to) * (1.0 - k * 0.2), time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUART)
	return self

## jagged cracks of light on the floor
func crack(radius: float, color: Color, arms := 7) -> AFx:
	var pts := PackedVector3Array()
	for i in arms:
		var a := TAU * i / arms + rng.randf()
		var p := Vector3(0, 0.035, 0)
		var n := 4
		for j in n:
			a += rng.randf_range(-0.6, 0.6)
			var q := p + Vector3(sin(a), 0, cos(a)) * radius / n
			var s := Vector3(cos(a), 0, -sin(a)) * 0.09 * (1.0 - float(j) / n)
			pts.append_array(PackedVector3Array([p - s, p + s, q]))
			p = q
	_tri(pts, Fx.glow(color, 4.0))
	return self

## stacked spinning rings of wind
func tornado(color: Color, radius: float, height: float) -> AFx:
	for i in 12:
		var u := i / 11.0
		var t := TorusMesh.new()
		var r := radius * (0.25 + u * 0.9)
		t.inner_radius = r - 0.07
		t.outer_radius = r
		var mi := _add(t, Fx.glow(color if i % 3 else Color.WHITE, 1.6))
		mi.position = Vector3(rng.randf_range(-0.12, 0.12), u * height, rng.randf_range(-0.12, 0.12))
		mi.rotation = Vector3(rng.randf_range(-0.18, 0.18), rng.randf() * TAU, rng.randf_range(-0.18, 0.18))
		mi.scale.y = 0.35
		create_tween().set_loops(4).tween_property(mi, "rotation:y", TAU, 0.3 + u * 0.2).as_relative()
	return self

## a flat stain of colour with a bright rim
func pool(radius: float, color: Color) -> AFx:
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = 0.01
	_add(c, Fx.glow(color, 0.35)).position.y = 0.025
	var t := TorusMesh.new()
	t.inner_radius = radius - 0.08
	t.outer_radius = radius
	t.rings = 64
	var mi := _add(t, Fx.glow(color, 2.6))
	mi.scale.y = 0.2
	mi.position.y = 0.04
	return self

## many thin lines rushing along dir
func rush(dir: Vector3, color: Color, n := 24, spread := 1.2) -> AFx:
	for i in n:
		var p := Vector3(rng.randf_range(-spread, spread), rng.randf_range(-spread * 0.8, spread), rng.randf_range(-spread, spread))
		streak(p, dir * rng.randf_range(0.8, 2.6), color if i % 3 else Color(1, 0.96, 0.9))
	return self

## sparks in every direction
func burst(color: Color, size: float, n := 40) -> AFx:
	for i in n:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.7, 1), rng.randf_range(-1, 1)).normalized()
		streak(d * rng.randf_range(0.15, 0.5) * size, d * rng.randf_range(0.2, 0.9) * size, color if i % 3 else Color(1, 0.95, 0.85))
	light(Vector3.ZERO, color, 2.4 * size, 4.0 + size * 2.0)
	return self
