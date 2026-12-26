extends RefCounted

const Rig := preload("res://scripts/characters/rig.gd")
const Sway := preload("res://scripts/characters/sway.gd")
const Animator := preload("res://scripts/anim/pose_animator.gd")
const Pose := preload("res://scripts/anim/pose.gd")
const HAIR_SHAPES := [&"HairSwayX", &"HairSwayY", &"HairSwayZ"]
const HAIR_MORPH_METRES := 0.1


static func dress(model: Node3D, materials: ArtMaterials, hero: bool) -> void:
	var fighter := materials.create_material(&"cel_fighter", {&"hero_photos": hero})
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null:
			continue
		for surface in mesh.mesh.get_surface_count():
			var source := mesh.get_active_material(surface) as BaseMaterial3D
			if source != null and source.albedo_texture != null:
				var face := materials.create_material(&"cel_fighter", {
					&"face_texture": source.albedo_texture, &"has_face_texture": true, &"body_folds": false,
				})
				face.next_pass = null
				mesh.set_surface_override_material(surface, face)
			else:
				mesh.set_surface_override_material(surface, fighter)
	var footprint := PlaneMesh.new()
	footprint.size = Vector2(1.35, 1.05)
	var shadow := MeshInstance3D.new()
	shadow.name = "ContactShadow"
	shadow.mesh = footprint
	shadow.position.y = 0.018
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.material_override = materials.create_material(&"contact_shadow")
	model.add_child(shadow)


static func setup(model: Dictionary, id: StringName, motion: Dictionary, data: Dictionary, tune: Dictionary) -> bool:
	var node: Node3D = model.node
	var skeleton := node.find_child("Skeleton3D", true, false) as Skeleton3D
	var rest := Rig.skeleton_rest(skeleton) if skeleton != null else {}
	var clips: Dictionary = motion.get("clips", {})
	if not rest.has_all(Rig.BONES):
		return false
	var animator := Animator.new(motion.get("stance", Pose.NEUTRAL), motion.get("style", {}))
	animator.weight = true
	animator.size = float(data.get("scale", 1.0))
	animator.snap = tune.anim.snap
	var weapon := node.find_child("weapon", true, false) as Node3D
	var hair := skeleton.get_node_or_null("body") as MeshInstance3D
	var indices := PackedInt32Array()
	if hair != null:
		for shape in HAIR_SHAPES:
			indices.append(hair.find_blend_shape_by_name(shape))
	var anim: AnimationPlayer = model.anim
	if anim != null:
		anim.stop()
		anim.active = false
	model.merge({"skeleton": skeleton, "rig": Rig.new(rest, animator.size, data.get("lift", 0.0)),
		"animator": animator, "sway": Sway.new(id, tune.hair), "clips": clips, "plant": {},
		"weapon": weapon, "weapon_scale": weapon.scale if weapon != null else Vector3.ONE,
		"hair": hair, "hair_indices": indices, "pose_cursor": 0.0})
	return true


static func animate(model: Dictionary, state: Dictionary, tune: Dictionary, dt: float) -> void:
	var node: Node3D = model.node
	node.global_position = state.position
	node.rotation.y = state.yaw
	var animator: Animator = model.animator
	var action: StringName = state.action
	var clip: Dictionary = {} if state.locomotion else model.clips.get(action, {})
	var cursor: float = state.age * state.rate
	if action != model.action or clip.is_empty() != animator.animation.is_empty() or (not clip.is_empty() and cursor < model.pose_cursor - 0.0001):
		if clip.is_empty():
			animator.stop()
		else:
			animator.play(clip, {"blend": 0.02} if model.action == &"" else {})
	model.action = action
	model.pose_cursor = cursor
	if not clip.is_empty():
		animator.rate = state.rate
		animator.time = cursor - dt * animator.rate
	var speed: float = state.get("speed", tune.player.run)
	var local_velocity := Basis(Vector3.UP, -float(state.yaw)) * Vector3(state.velocity)
	var pose := animator.update(dt, local_velocity.x, local_velocity.z, speed)
	if state.has("tilt"):
		pose.tilt[0] = state.tilt
	var rig: Rig = model.rig
	var grounded: bool = state.get("grounded", false) and state.velocity.length() < tune.plant.fast
	var can_plant: bool = state.stance in [&"move", &"attack", &"l1", &"l2", &"l3", &"l4", &"heavy",
		&"parry", &"parryHit", &"riposte", &"hurt", &"exec"]
	pose = Pose.plant(model.plant, pose, state.position, state.yaw, rig.model_scale, dt, grounded and can_plant, tune.plant.most)
	if not rig.apply_pose(model.skeleton, pose, state.position, state.yaw, dt):
		return
	if model.weapon != null:
		model.weapon.global_transform = rig.weapon.scaled_local(model.weapon_scale)
	_pose_hair(model, rig.world("head"), dt)


static func _pose_hair(model: Dictionary, head: Transform3D, dt: float) -> void:
	var sway: Sway = model.sway
	var offset := head.basis.inverse() * sway.update(dt, head) / HAIR_MORPH_METRES
	for axis in model.hair_indices.size():
		var index: int = model.hair_indices[axis]
		if index >= 0:
			model.hair.set_blend_shape_value(index, offset[axis])
