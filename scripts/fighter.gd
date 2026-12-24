class_name Fighter
extends Node3D

const TOON := preload("res://shaders/toon.gdshader")
const OUTLINE := preload("res://shaders/outline.gdshader")

var anim: AnimationPlayer
var meshes: Array[MeshInstance3D] = []
var mats: Array[ShaderMaterial] = []

static func make(id: String, rim: Color) -> Fighter:
	var f := Fighter.new()
	f.name = id
	var model: Node3D = load("res://assets/fighters/%s.glb" % id).instantiate()
	f.add_child(model)
	f._dress(model, rim)
	f.anim = model.find_children("*", "AnimationPlayer", true, false)[0]
	for n in f.anim.get_animation_list():
		if n in ["idle", "run", "walk"]:
			f.anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	f.play("idle", 0.0)
	return f

func _dress(model: Node, rim: Color) -> void:
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		meshes.append(mi)
		mi.extra_cull_margin = 4.0
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s) as BaseMaterial3D
			var mat := ShaderMaterial.new()
			mat.shader = TOON
			mat.set_shader_parameter("rim_color", rim)
			var mapped := src != null and src.albedo_texture != null
			if mapped:
				mat.set_shader_parameter("albedo_map", src.albedo_texture)
				mat.set_shader_parameter("use_map", true)
			var line := ShaderMaterial.new()
			line.shader = OUTLINE
			line.set_shader_parameter("smooth_from_uv", not mapped)
			if mapped or str(mi.name).begins_with("weapon"):
				line.set_shader_parameter("width", 0.0035)
			mat.next_pass = line
			mi.set_surface_override_material(s, mat)
			mats.append(mat)

func play(n: String, blend := 0.08) -> void:
	if anim.has_animation(n):
		anim.play(n, blend)

## freezes the body at one moment of an animation
func pose(n: String, t: float) -> void:
	anim.play(n, 0.0)
	anim.seek(t, true)
	anim.pause()

## where the blade was during the moment that ends at time t of animation n: newest first
func blade_path(n: String, t: float, back: float, reach := Vector2(0.18, 0.95), steps := 18) -> Array:
	var pivot: Node3D = find_child("weapon_pivot", true, false)
	var out := []
	for i in steps + 1:
		pose(n, maxf(0.0, t - back * i / steps))
		var x := pivot.global_transform
		var y := x.basis.y.normalized()
		out.append([x.origin + y * reach.x, x.origin + y * reach.y])
	pose(n, t)
	return out

func bone_position(bone: String) -> Vector3:
	var sk: Skeleton3D = find_children("*", "Skeleton3D", true, false)[0]
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(bone)).origin
