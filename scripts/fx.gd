class_name Fx
extends Node3D
# the loud part: blade arcs, lightning, contact bursts, shockwaves

const TRAIL := preload("res://shaders/trail.gdshader")
var rng := RandomNumberGenerator.new()

func _init() -> void:
	rng.seed = 11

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
	_add(rays.commit(), glow(color, 4.0))
	_add(core.commit(), glow(Color(1.0, 0.93, 0.82), 3.0))
	for i in 55:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.6, 1), rng.randf_range(-1, 1)).normalized()
		var box := BoxMesh.new()
		box.size = Vector3(0.008, 0.008, rng.randf_range(0.05, 0.22))
		var mi := _add(box, glow(Color(1.0, 0.62, 0.22) if i % 3 else color, 5.0))
		mi.position = p + d * rng.randf_range(0.2, 1.4) * size
		mi.look_at_from_position(mi.position, mi.position + d, Vector3.RIGHT if absf(d.y) > 0.95 else Vector3.UP)
	var l := OmniLight3D.new()
	l.position = p + fwd * 0.4
	l.light_color = color.lerp(Color.WHITE, 0.35)
	l.light_energy = 2.2
	l.omni_range = 5.0
	l.light_volumetric_fog_energy = 1.5
	add_child(l)

func ring(p: Vector3, radius: float, color: Color) -> void:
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
