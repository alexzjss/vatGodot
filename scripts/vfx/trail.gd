class_name VfxTrail
extends MeshInstance3D

const TRAIL_SHADER := preload("res://shaders/vfx_trail.gdshader")
const LIMIT := 30
const SUBDIVISIONS := 6

class Sample:
	var base: Vector3
	var tip: Vector3
	var age := 0.0
	var stroke: int

	func _init(a: Vector3, b: Vector3, segment: int) -> void:
		base = a
		tip = b
		stroke = segment

var _samples: Array[Sample] = []
var _surface := ImmediateMesh.new()
var _material := ShaderMaterial.new()
var _emitting := false
var _stroke := 0
var _life := 0.14
var _painted := false


func _init() -> void:
	mesh = _surface
	_material.shader = TRAIL_SHADER
	_material.render_priority = 12
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hide()


func _ready() -> void:
	set_as_top_level(true)
	global_transform = Transform3D.IDENTITY


func begin(painted := false, edge := Color("#89c5ff"), dark := Color("#244785"), hot := Color("#faefff")) -> void:
	if painted != _painted:
		clear()
	_painted = painted
	_life = 0.30 if painted else 0.14
	_stroke += 1
	_emitting = true
	_material.set_shader_parameter(&"painted", painted)
	_material.set_shader_parameter(&"edge_color", edge)
	_material.set_shader_parameter(&"dark_color", dark)
	_material.set_shader_parameter(&"hot_color", hot)


func sample(base: Vector3, tip: Vector3) -> void:
	if not _emitting or not base.is_finite() or not tip.is_finite() or base.distance_squared_to(tip) < 0.000001:
		return
	var a := to_local(base)
	var b := to_local(base.lerp(tip, 1.22))
	if not _samples.is_empty() and _samples.back().stroke == _stroke:
		var last: Sample = _samples.back()
		var movement := maxf(last.tip.distance_squared_to(b), last.base.distance_squared_to(a))
		if movement < 0.0004:
			return
		if movement > 9.0:
			_stroke += 1
	_samples.append(Sample.new(a, b, _stroke))
	if _samples.size() > LIMIT:
		_samples.pop_front()


func end() -> void:
	_emitting = false


func step(delta: float) -> void:
	for point in _samples:
		point.age += maxf(delta, 0.0)
	while not _samples.is_empty() and _samples.front().age >= _life:
		_samples.pop_front()
	_surface.clear_surfaces()
	var drawing := false
	for i in range(1, _samples.size()):
		var a := _samples[i - 1]
		var b := _samples[i]
		if a.stroke != b.stroke:
			continue
		if not drawing:
			_surface.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
			drawing = true
		var before := _samples[maxi(0, i - 2)]
		var after := _samples[mini(i + 1, _samples.size() - 1)]
		if before.stroke != a.stroke:
			before = a
		if after.stroke != b.stroke:
			after = b
		var previous := _interpolate(a, b, before, after, 0.0)
		for j in range(1, SUBDIVISIONS + 1):
			var next := _interpolate(a, b, before, after, float(j) / SUBDIVISIONS)
			_vertex(previous, false)
			_vertex(previous, true)
			_vertex(next, false)
			_vertex(previous, true)
			_vertex(next, true)
			_vertex(next, false)
			previous = next
	if drawing:
		_surface.surface_end()
	visible = drawing


func clear() -> void:
	end()
	_samples.clear()
	_surface.clear_surfaces()
	hide()


func _interpolate(a: Sample, b: Sample, before: Sample, after: Sample, t: float) -> Sample:
	var base := a.base.cubic_interpolate(b.base, before.base, after.base, t)
	var tip := base + (a.tip - a.base).slerp(b.tip - b.base, t)
	var point := Sample.new(base, tip, a.stroke)
	point.age = lerpf(a.age, b.age, t)
	return point


func _vertex(point: Sample, outer: bool) -> void:
	_surface.surface_set_uv(Vector2(1.0 - point.age / _life, 1.0 if outer else 0.0))
	_surface.surface_add_vertex(point.tip if outer else point.base)
