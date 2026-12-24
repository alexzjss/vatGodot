class_name Fx
extends Node3D
# the loud part: blade arcs, lightning, contact bursts, shockwaves

const TRAIL := preload("res://shaders/trail.gdshader")
var rng := RandomNumberGenerator.new()

func _init() -> void:
	rng.seed = 11 + (Time.get_ticks_usec() % 1000)

static func glow(c: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(c.r * e, c.g * e, c.b * e, 1.0)
	return m

func _add(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

## edges: [[base, tip], ...] from the newest to the oldest position of a blade
func arc(edges: Array, color: Color, power := 3.0) -> void:
	if edges.size() < 2:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := edges.size()
	for i in n - 1:
		var u0 := float(i) / (n - 1)
		var u1 := float(i + 1) / (n - 1)
		var q := [[u0, 0.0, edges[i][0]], [u0, 1.0, edges[i][1]], [u1, 1.0, edges[i + 1][1]], [u1, 0.0, edges[i + 1][0]]]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_uv(Vector2(q[k][0], q[k][1]))
			st.add_vertex(q[k][2])
	var m := ShaderMaterial.new()
	m.shader = TRAIL
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("power", power)
	_add(st.commit(), m)

func _ribbon(st: SurfaceTool, pts: PackedVector3Array, width: float, view: Vector3) -> void:
	for i in pts.size() - 1:
		var d := (pts[i + 1] - pts[i]).normalized()
		var s := d.cross((view - pts[i]).normalized()).normalized() * width
		var w0 := 1.0 - float(i) / pts.size() * 0.7
		var w1 := 1.0 - float(i + 1) / pts.size() * 0.7
		for v in [pts[i] - s * w0, pts[i] + s * w0, pts[i + 1] + s * w1, pts[i] - s * w0, pts[i + 1] + s * w1, pts[i + 1] - s * w1]:
			st.add_vertex(v)

func bolt(a: Vector3, b: Vector3, color: Color, view: Vector3, width := 0.02, jag := 0.22, forks := 2) -> void:
	var pts := PackedVector3Array()
	var n := 14
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		if i > 0 and i < n:
			p += Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * jag
		pts.append(p)
	for layer in [[width * 3.2, color, 1.2], [width, Color(0.9, 0.96, 1.0), 6.0]]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_ribbon(st, pts, layer[0], view)
		_add(st.commit(), glow(layer[1], layer[2]))
	for f in forks:
		var from := pts[rng.randi_range(2, n - 3)]
		bolt(from, from + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.5, 0.8), rng.randf_range(-1, 1)) * 0.8, color, view, width * 0.45, jag * 0.5, 0)

## the moment of contact: white star, shards flying, a ring and a light
func impact(p: Vector3, color: Color, view: Vector3, size := 1.0) -> void:
	var fwd := (view - p).normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	var up := right.cross(fwd).normalized()
	var core := SurfaceTool.new()
	var rays := SurfaceTool.new()
	core.begin(Mesh.PRIMITIVE_TRIANGLES)
	rays.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 28:
		var a := TAU * i / 28.0 + rng.randf() * 0.2
		var d := right * cos(a) + up * sin(a)
		var s := d.cross(fwd).normalized()
		var long := rng.randf_range(0.35, 1.0) * size * (1.7 if i % 7 == 0 else 1.0)
		for v in [p + d * 0.08 * size - s * 0.022 * size, p + d * 0.08 * size + s * 0.022 * size, p + d * long]:
			rays.add_vertex(v)
		for v in [p, p + d * 0.11 * size * (1.0 + float(i % 2) * 1.3), p + (right * cos(a + 0.23) + up * sin(a + 0.23)) * 0.11 * size]:
			core.add_vertex(v + fwd * 0.02)
	var k := Settings.flash
	_add(rays.commit(), glow(color, 1.6 + 1.6 * k))
	_add(core.commit(), glow(Color(1.0, 0.93, 0.82), 1.2 + 1.2 * k))
	for i in Settings.pick(20, 40, 55):
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.6, 1), rng.randf_range(-1, 1)).normalized()
		var box := BoxMesh.new()
		box.size = Vector3(0.008, 0.008, rng.randf_range(0.05, 0.22))
		var mi := _add(box, glow(Color(1.0, 0.62, 0.22) if i % 3 else color, 5.0))
		mi.position = p + d * rng.randf_range(0.2, 1.4) * size
		mi.look_at_from_position(mi.position, mi.position + d, Vector3.RIGHT if absf(d.y) > 0.95 else Vector3.UP)
	var l := OmniLight3D.new()
	l.position = p + fwd * 0.4
	l.light_color = color.lerp(Color.WHITE, 0.35)
	l.light_energy = 0.4 + 1.2 * k
	l.omni_range = 5.0
	l.light_volumetric_fog_energy = 1.5
	add_child(l)

func ring(p: Vector3, radius: float, color: Color) -> Fx:
	for k in 3:
		var t := TorusMesh.new()
		var r := radius * (1.0 + k * 0.28)
		t.inner_radius = r - 0.035 / (k + 1)
		t.outer_radius = r + 0.035 / (k + 1)
		t.rings = 96
		var mi := _add(t, glow(color, 3.0 / (k + 1)))
		mi.position = p + Vector3(0, 0.03, 0)
		mi.scale.y = 0.2
	for i in 46:
		var a := rng.randf() * TAU
		var rock := BoxMesh.new()
		var s := rng.randf_range(0.03, 0.11)
		rock.size = Vector3(s, s * 0.7, s)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.16, 0.13, 0.2)
		var mi := _add(rock, m)
		mi.position = p + Vector3(sin(a), 0, cos(a)) * radius * rng.randf_range(0.6, 1.3) + Vector3(0, rng.randf_range(0.02, 0.6), 0)
		mi.rotation = Vector3(rng.randf(), rng.randf(), rng.randf()) * 3.0
	return self

## fades everything out and removes the node; additive light goes to black, rubble shrinks
func die(life: float, hold := 0.0) -> Fx:
	var t := create_tween().set_parallel(true)
	for c in get_children():
		if c is MeshInstance3D:
			var m: Material = c.material_override
			if m is StandardMaterial3D and m.blend_mode == BaseMaterial3D.BLEND_MODE_ADD:
				t.tween_property(m, "albedo_color", Color(0, 0, 0, 1), life).set_delay(hold)
			elif m is ShaderMaterial:
				t.tween_property(m, "shader_parameter/power", 0.0, life).set_delay(hold)
			else:
				t.tween_property(c, "scale", Vector3.ZERO, life).set_delay(hold)
		elif c is OmniLight3D:
			t.tween_property(c, "light_energy", 0.0, life).set_delay(hold)
	t.chain().tween_callback(queue_free)
	return self

func _tri(pts: PackedVector3Array, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in pts:
		st.add_vertex(p)
	return _add(st.commit(), mat)

## a sharp star facing the camera
func star(p: Vector3, color: Color, view: Vector3, size := 0.4) -> Fx:
	var fwd := (view - p).normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	var up := right.cross(fwd).normalized()
	var pts := PackedVector3Array()
	for i in 4:
		var a := TAU * i / 4.0 + 0.35
		var d := right * cos(a) + up * sin(a)
		var s := d.cross(fwd).normalized() * size * 0.07
		pts.append_array(PackedVector3Array([p - s, p + d * size, p + s]))
	_tri(pts, glow(color, 5.0))
	return self

## the burst of an ordinary blow: rays, a few shards, a short light
func impact_burst(p: Vector3, color: Color, view: Vector3, size: float) -> Fx:
	var fwd := (view - p).normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	var up := right.cross(fwd).normalized()
	var pts := PackedVector3Array()
	for i in 16:
		var a := TAU * i / 16.0 + rng.randf() * 0.4
		var d := right * cos(a) + up * sin(a)
		var s := d.cross(fwd).normalized() * 0.018 * size
		var long := rng.randf_range(0.3, 1.0) * size * (1.8 if i % 5 == 0 else 1.0)
		pts.append_array(PackedVector3Array([p + d * 0.1 * size - s, p + d * long, p + d * 0.1 * size + s]))
	_tri(pts, glow(color, 3.0))
	star(p + fwd * 0.05, Color(1.0, 0.92, 0.8), view, size * 0.45)
	for i in 14:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.5, 1), rng.randf_range(-1, 1)).normalized()
		streak(p + d * rng.randf_range(0.2, 1.1) * size, d * rng.randf_range(0.08, 0.3), color if i % 2 else Color(1.0, 0.6, 0.2))
	var l := OmniLight3D.new()
	l.position = p + fwd * 0.4
	l.light_color = color
	l.light_energy = 1.6 * size
	l.omni_range = 4.0
	add_child(l)
	return self

func streak(from: Vector3, along: Vector3, color: Color) -> void:
	var s := along.cross(Vector3.UP if absf(along.normalized().y) < 0.95 else Vector3.RIGHT).normalized() * 0.006
	_tri(PackedVector3Array([from - s, from + along, from + s]), glow(color, 4.0))

## a red circle on the floor that fills until the blow lands
func disc(r: float, color: Color, time: float) -> void:
	var edge := TorusMesh.new()
	edge.inner_radius = r - 0.05
	edge.outer_radius = r + 0.05
	edge.rings = 72
	var rim := _add(edge, glow(color, 2.0))
	rim.scale.y = 0.15
	rim.position.y = 0.04
	var fill := CylinderMesh.new()
	fill.top_radius = r
	fill.bottom_radius = r
	fill.height = 0.01
	var inner := _add(fill, glow(color, 0.2))
	inner.position.y = 0.03
	inner.scale = Vector3(0.02, 1, 0.02)
	create_tween().tween_property(inner, "scale", Vector3.ONE, time)

## a ring of radius 1, grown by whoever owns it
func wave(color: Color) -> void:
	var t := TorusMesh.new()
	t.inner_radius = 0.44
	t.outer_radius = 0.56
	t.rings = 128
	var mi := _add(t, glow(color, 2.2))
	mi.position.y = 0.15
	mi.scale.y = 4.0

func orb(size: float, color: Color) -> void:
	for layer in [[0.14, Color(1.0, 0.85, 0.9), 4.0], [0.25, color, 1.6]]:
		var s := SphereMesh.new()
		s.radius = layer[0] * size
		s.height = layer[0] * size * 2.0
		_add(s, glow(layer[1], layer[2]))
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = 1.2
	l.omni_range = 3.0
	add_child(l)

## a warning strip on the floor along -Z from the origin, filling until it cuts
func strip(w: float, length: float, color: Color, time: float) -> void:
	for side in [-0.5, 0.5]:
		var edge := BoxMesh.new()
		edge.size = Vector3(0.05, 0.01, length)
		var e := _add(edge, glow(color, 2.0))
		e.position = Vector3(side * w, 0.04, 0)
	var fill := BoxMesh.new()
	fill.size = Vector3(w, 0.008, length)
	var f := _add(fill, glow(color, 0.18))
	f.position.y = 0.03
	f.scale.x = 0.03
	create_tween().tween_property(f, "scale:x", 1.0, time)

## something bursting up out of a circle
func pillar(r: float, color: Color, h := 3.2) -> void:
	for i in 7:
		var a := TAU * i / 7.0 + randf()
		var k := 0.0 if i == 0 else r * 0.62
		var spike := CylinderMesh.new()
		spike.top_radius = 0.0
		spike.bottom_radius = 0.34 if i == 0 else 0.2
		spike.height = h * (1.0 if i == 0 else randf_range(0.45, 0.75))
		spike.radial_segments = 6
		var mi := _add(spike, glow(color, 2.6))
		mi.position = Vector3(cos(a) * k, spike.height * 0.5, sin(a) * k)
		mi.rotation = Vector3(sin(a) * k * 0.2, 0, -cos(a) * k * 0.2)
		mi.scale.y = 0.05
		create_tween().tween_property(mi, "scale:y", 1.0, 0.07)
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = 2.5
	l.omni_range = r + 3.0
	l.position.y = 1.0
	add_child(l)

func slab(size: Vector3, color: Color, energy := 2.0) -> void:
	var b := BoxMesh.new()
	b.size = size
	var mi := _add(b, glow(color, energy))
	mi.position.y = size.y * 0.5
