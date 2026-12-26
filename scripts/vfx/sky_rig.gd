class_name SkyRig
extends Node3D

var dome: MeshInstance3D
var elapsed := 0.0

var _material: ShaderMaterial
var _materials: ArtMaterials
var _camera: Camera3D


func build(arena: Dictionary, materials: ArtMaterials, camera: Camera3D = null) -> void:
	if dome != null:
		remove_child(dome)
		dome.queue_free()
		dome = null
	_material = null
	_materials = materials
	_camera = camera
	elapsed = 0.0
	var sky: Dictionary = arena.get("sky", {})
	set_process(not sky.get("is_interior", true))
	if sky.get("is_interior", true):
		return
	_materials.set_stage(arena)
	var horizon := ArtMaterials.rgb(sky.get("horizon"),
		ArtMaterials.rgb(arena.get("background"), Vector3(0.86, 0.66, 0.52)))
	var zenith := ArtMaterials.rgb(sky.get("zenith"), horizon * Vector3(0.35, 0.53, 0.89))
	var night := bool(sky.get("has_stars", false)) or zenith.dot(Vector3(0.30, 0.55, 0.15)) < 0.11
	var meadow: bool = arena.get("id") == "campo"
	_material = _materials.create_material(&"sky_dome", {
		&"horizon": horizon,
		&"zenith": zenith,
		&"has_stars": sky.get("has_stars", night),
		&"has_moon": sky.get("has_moon", false),
		&"has_sun": sky.get("has_sun", not night and not sky.get("has_moon", false)),
		&"meadow_night": meadow,
		&"moon_direction": ArtMaterials.rgb(sky.get("moon_direction"), Vector3(-0.42, 0.46, -0.78)),
		&"moon_radius": maxf(float(sky.get("moon_radius", 0.077)), 0.001),
		&"ridge_height": sky.get("ridge_height", 0.12),
		&"ridge_seed": float(str(arena.get("id", "")).hash() % 1009),
	})
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 48
	sphere.rings = 32
	dome = MeshInstance3D.new()
	dome.name = "SkyDome"
	dome.mesh = sphere
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dome.material_override = _material
	add_child(dome)
	dome.top_level = true
	if is_inside_tree():
		_process(0.0)


func _process(delta: float) -> void:
	if dome == null:
		return
	elapsed = fposmod(elapsed + delta, 10000.0)
	_material.set_shader_parameter(&"elapsed", elapsed)
	var camera := _camera if is_instance_valid(_camera) else get_viewport().get_camera_3d()
	if camera != null:
		dome.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * camera.far * 0.90),
			camera.global_position)
