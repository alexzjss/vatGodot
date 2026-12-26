extends Node3D

const LEFT := [Vector3(-1.05, .05, .62), Vector3(-1.95, -.35, .5), Vector3(-2.8, -.75, .42)]
const RIGHT := [Vector3(1.2, 0, -.62), Vector3(2.15, -.45, -.5), Vector3(3, -.9, -.4)]
const MIDDLE := [Vector3.ZERO, Vector3(-1.05, -.3, .3), Vector3(1.05, -.3, -.3),
	Vector3(-2, -.7, .4), Vector3(2, -.7, -.4)]
const NEAR_DISTANCE := 4.6
const TALL := 2.5
const FOV := 34.0
const TAN_HALF := 0.305730681
const ASSETS := "res://assets/generated/"

var catalog
var arena_factory: Callable
var actor_factory: Callable
var arena_id: StringName
var arena: Node3D
var camera: Camera3D
var environment: Environment
var sun: DirectionalLight3D
var figures: Dictionary
var on: Array[Dictionary]
var speaker: Dictionary
var clock := 0.0
var said := 0.0
var look := Vector3(0, 1.2, 0)
var distance := 4.5
var snap := true
var cast_key := ""


func _ready() -> void:
	environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#342b32")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#cbd1e3")
	environment.ambient_light_energy = 0.52
	environment.fog_enabled = true
	environment.fog_density = 0.015
	environment.fog_light_color = Color("#6e647a")
	var ambient := WorldEnvironment.new()
	ambient.environment = environment
	add_child(ambient)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -30, 0)
	sun.light_color = Color("#ffe7cb")
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	add_child(sun)
	camera = Camera3D.new()
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.fov = FOV
	camera.near = 0.1
	camera.far = 260
	camera.attributes = CameraAttributesPractical.new()
	camera.attributes.dof_blur_far_enabled = true
	camera.attributes.dof_blur_far_transition = 7.4
	camera.attributes.dof_blur_amount = 0.16
	add_child(camera)
	camera.make_current()


func _instantiate(path: String) -> Node3D:
	if not ResourceLoader.exists(path, "PackedScene"):
		return null
	return (load(path) as PackedScene).instantiate() as Node3D


func set_arena(id: StringName) -> bool:
	if arena_id == id:
		return arena != null
	if arena != null:
		remove_child(arena)
		arena.queue_free()
		arena = null
	arena_id = id
	if arena_factory.is_valid():
		arena = arena_factory.call(id)
	var spec: Dictionary = catalog.meta.get("arenas", {}).get(id, {})
	if arena == null and spec.has("mesh"):
		arena = _instantiate(ASSETS + "story/arenas/%s.glb" % spec.mesh)
	if arena == null:
		arena = _instantiate("res://scenes/arenas/%s.tscn" % id)
	if arena != null:
		add_child(arena)
		if id == &"kai":
			arena.position.z -= 9
	var mood: Dictionary = spec.get("mood", {})
	sun.light_energy = float(mood.get("expo", .91))
	snap = true
	return arena != null


func _actor(id: StringName) -> Dictionary:
	if figures.has(id):
		return figures[id]
	var spec: Dictionary = catalog.actor(id)
	var visual: Node3D
	if actor_factory.is_valid():
		visual = actor_factory.call(id)
	if visual == null and spec.has("mesh"):
		visual = _instantiate(ASSETS + "story/actors/%s.glb" % spec.mesh)
	if visual == null and spec.has("body") and not spec.procedural:
		visual = _instantiate(ASSETS + "fighters/%s/model.glb" % spec.body)
	var actor: Dictionary = {}
	if visual != null:
		var pivot := Node3D.new()
		pivot.name = id
		add_child(pivot)
		pivot.add_child(visual)
		pivot.hide()
		visual.scale *= float(spec.get("scale", 1.0))
		var skeleton: Skeleton3D
		var players := visual.find_children("*", "AnimationPlayer", true, false)
		for player: AnimationPlayer in players:
			if player.has_animation(&"cena"):
				player.get_animation(&"cena").loop_mode = Animation.LOOP_LINEAR
				player.play(&"cena")
				break
		var bones := visual.find_children("*", "Skeleton3D", true, false)
		if not bones.is_empty():
			skeleton = bones[0]
		actor = {"node": pivot, "head": float(spec.get("height", 1.75)),
			"big": float(spec.get("big", 1.0)), "skeleton": skeleton,
			"bone": skeleton.find_bone("head") if skeleton else -1,
			"at": Vector3.ZERO, "yaw": 0.0, "turn": 0.0, "tilt": Basis.IDENTITY}
	figures[id] = actor
	return actor


func _present(ids: Array) -> Array[Dictionary]:
	var present: Array[Dictionary] = []
	for id: Variant in ids:
		var actor := _actor(StringName(id))
		if not actor.is_empty() and not present.has(actor):
			present.append(actor)
	return present


func cast(left: Array, right: Array) -> bool:
	var key := " ".join(PackedStringArray(left)) + "|" + " ".join(PackedStringArray(right))
	if key == cast_key:
		return false
	cast_key = key
	for actor: Dictionary in on:
		actor.node.hide()
	on = []
	var l := _present(left)
	var r := _present(right)
	var one := l.is_empty() or r.is_empty()
	_place(l, MIDDLE if one else LEFT)
	_place(r, MIDDLE if one else RIGHT)
	snap = true
	return true


func _place(actors: Array[Dictionary], slots: Array) -> void:
	for i in actors.size():
		var a := actors[i]
		var slot: Vector3 = slots[i % slots.size()]
		var at := Vector3(slot.x, 0, slot.y)
		if a.head >= TALL + .2:
			var back := clampf(NEAR_DISTANCE * ((a.head - 1) / (TALL - 1) - 1), 0, 16)
			at.x *= (1 + back / NEAR_DISTANCE) * (1 + (a.big - 1) * .12)
			at.z -= back
		a.at = at
		a.yaw = slot.z
		a.turn = slot.z
		a.node.position = at
		a.node.rotation.y = slot.z
		a.node.show()
		on.append(a)


func speak(id: StringName) -> void:
	var a: Dictionary = figures.get(id, {})
	speaker = a if not a.is_empty() and on.has(a) else {}
	said = clock


func _process(dt: float) -> void:
	clock += dt
	for a: Dictionary in on:
		_pose(a, dt)
	_aim(dt)
	snap = false


func _pose(a: Dictionary, dt: float) -> void:
	var yaw: float = a.yaw
	var head_angle := 0.0
	var nod := 0.0
	if not speaker.is_empty():
		var talking := a == speaker
		if not talking or on.size() > 1:
			var other: Dictionary = speaker if not talking else (on[1] if on[0] == a else on[0])
			var direction: Vector3 = other.at - a.at
			var turn := atan2(direction.x, direction.z + .9) - yaw
			head_angle = clampf(turn, deg_to_rad(-22 if talking else -38), deg_to_rad(22 if talking else 38))
			if not talking:
				yaw += turn * .18
		if talking:
			nod = deg_to_rad(sin(clock * 7.3) * 2.6 * maxf(0, 1 - (clock - said) / 3.2))
	a.turn = yaw if snap else lerp_angle(a.turn, yaw, 1 - exp(-4 * dt))
	a.node.rotation.y = a.turn
	var skeleton: Skeleton3D = a.skeleton
	if skeleton != null and a.bone >= 0:
		var tilt := Basis.from_euler(Vector3(nod, head_angle * .82, 0))
		a.tilt = tilt if snap else a.tilt.slerp(tilt, 1 - exp(-5 * dt))
		skeleton.set_bone_global_pose_override(a.bone, skeleton.get_bone_global_pose_no_override(a.bone)
			* Transform3D(a.tilt, Vector3.ZERO), 1.0, true)


func _aim(dt: float) -> void:
	var low := -1.6 if on.is_empty() else INF
	var high := 1.6 if on.is_empty() else -INF
	var top := 1.95
	var depth := 0.0
	var speaker_x := 0.0
	for a: Dictionary in on:
		var size_on_plane := NEAR_DISTANCE / (NEAR_DISTANCE - minf(0, a.at.z))
		var width: float = .48 * a.big * size_on_plane
		var x: float = a.at.x * size_on_plane
		low = minf(low, x - width)
		high = maxf(high, x + width)
		top = maxf(top, 1 + (a.head - 1) * size_on_plane + .14)
		if a.head < TALL + .2:
			depth = minf(depth, a.at.z)
		if a == speaker:
			speaker_x = x
	top = minf(top, TALL + .1)
	var mid := (low + high) / 2
	if not speaker.is_empty():
		mid = lerpf(mid, speaker_x, .18)
	var rect := get_viewport().get_visible_rect()
	var aspect := maxf(.1, rect.size.x / maxf(1, rect.size.y))
	var dist := maxf(3.1, maxf((top - .55) / (2 * TAN_HALF),
		(2 * maxf(high - mid, mid - low) + .25) / (2 * TAN_HALF * aspect)))
	var weight := 1.0 if snap else 1 - exp(-2.6 * dt)
	look = look.lerp(Vector3(mid, top + .1 - TAN_HALF * dist, 0), weight)
	distance = lerpf(distance, dist, weight)
	var drift := sin(clock * .09) * .5 if on.is_empty() else 0.0
	camera.position = Vector3(look.x + sin(clock * .17) * .07 + drift, maxf(.6, look.y + .06), distance)
	camera.look_at(look)
	camera.attributes.dof_blur_far_distance = distance - depth + 1.6
