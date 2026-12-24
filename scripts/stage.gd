class_name Stage
extends Arena
# any arena of the game: the captured geometry, a sky and lights picked for its place, air full of things

static func make(arena_name: String) -> Arena:
	if arena_name == "courtyard" or not FileAccess.file_exists("res://assets/arenas/%s.glb" % arena_name):
		return Arena.new()
	var s := Stage.new()
	s.place = arena_name
	return s

func _ready() -> void:
	rng.seed = hash(place)
	theme = ArenaThemes.of(place)
	sky_top = theme.sky[0]
	sky_mid = theme.sky[1]
	sky_low = theme.sky[2]
	ambient = theme.ambient
	ambient_energy = 0.5
	moon_energy = theme.energy
	var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/arenas.json"))
	radius = clampf(float(index.get(place, {}).get("radius", 13.0)), 8.0, 15.0)
	_sky()
	var model: Node3D = load("res://assets/arenas/%s.glb" % place).instantiate()
	add_child(model)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/stage.gdshader")
	mat.set_shader_parameter("ambient", ambient)
	mat.set_shader_parameter("accent", theme.accent)
	mat.set_shader_parameter("ground", theme.ground)
	mat.set_shader_parameter("wetness", theme.wet)
	mat.set_shader_parameter("moss", theme.moss)
	mat.set_shader_parameter("sway", theme.sway)
	mat.set_shader_parameter("radius", radius)
	mat.set_shader_parameter("tone", theme.tone)
	mat.set_shader_parameter("detail", Settings.values.quality)
	floor_mat_stage = mat
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	for mi: MeshInstance3D in meshes:
		mi.material_override = mat
	for i in 5:
		var a := TAU * (i + 0.3) / 5.0
		var color: Color = theme.accent.lerp(Color(1.0, 0.55, 0.25), 0.6 if i % 2 == 0 else 0.0)
		lamp(Vector3(sin(a), 0, cos(a)) * (radius - 1.0) + Vector3(0, 2.6, 0), color, 1.7, 9.0)
	if place == "within":
		_floor_disc(mat, Color(0.30, 0.07, 0.17))
	_glows(meshes)
	_dress()

## the lit windows, candles and lanterns of the model throw real light and a halo
func _glows(meshes: Array) -> void:
	var cells := {}   # cell -> [sum of positions, sum of colours, count]
	for mi: MeshInstance3D in meshes:
		for s in mi.mesh.get_surface_count():
			var arrays := mi.mesh.surface_get_arrays(s)
			var uv: Variant = arrays[Mesh.ARRAY_TEX_UV]
			var colors: Variant = arrays[Mesh.ARRAY_COLOR]
			if uv == null or colors == null:
				continue
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var at := mi.global_transform
			for i in verts.size():
				if absf(uv[i].x - 7.0) > 0.5:
					continue
				var p: Vector3 = at * verts[i]
				if p.y < 0.4 or p.y > 9.0 or Vector2(p.x, p.z).length() > radius + 9.0:
					continue
				var key := Vector3i((p / 2.5).floor())
				var c: Array = cells.get(key, [Vector3.ZERO, Color(0, 0, 0, 0), 0])
				c[0] += p
				c[1] += colors[i]
				c[2] += 1
				cells[key] = c
	var found := cells.values()
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2])
	var placed: Array[Vector3] = []
	var budget: int = Settings.pick(2, 5, 9)
	for c: Array in found:
		if placed.size() >= budget:
			break
		var p: Vector3 = c[0] / c[2]
		if placed.any(func(q: Vector3) -> bool: return q.distance_to(p) < 4.0):
			continue
		placed.append(p)
		var color: Color = c[1] / c[2]
		color = color / maxf(0.2, maxf(color.r, maxf(color.g, color.b)))
		color.a = 1.0
		# pulled a little towards the middle, or it would light only the inside of its own wall
		lamp(p - Vector3(p.x, 0, p.z).normalized() * 0.6, color, 1.6, 6.5)
		var halo := QuadMesh.new()
		halo.size = Vector2(1.6, 1.6)
		_put(halo, ArenaWeather.material(0, color, true, 0.35, 1.0), p)

## for a place whose floor was drawn by a shader of the web game and so was not captured
func _floor_disc(mat: Material, color: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 72:
		var a := TAU * i / 72.0
		var b := TAU * (i + 1) / 72.0
		for v in [Vector3.ZERO, Vector3(sin(b), 0, cos(b)), Vector3(sin(a), 0, cos(a))]:
			st.set_color(color)
			st.set_uv(Vector2(2, 0))
			st.set_normal(Vector3.UP)
			st.add_vertex(v * (radius + 2.0) + Vector3(0, -0.01, 0))
	_put(st.commit(), mat, Vector3.ZERO)
