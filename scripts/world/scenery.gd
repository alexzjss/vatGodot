class_name WorldScenery
extends Node3D
# everything that is seen and does not move: ground, what stands on it, trees and rocks, grass, water, sky and light

const DIR := "res://assets/world/"
const BUCKET := 128.0
const GRASS_R := 34.0

var land: WorldLand
var lay := {}                  # grid point -> [road distance, snow, colour] of the ground
var grass: MultiMeshInstance3D
var grass_at := Vector2(1e9, 0)

func build(data: Dictionary, the_land: WorldLand) -> void:
	land = the_land
	_sky()
	_ground()
	_standing()
	_repeated(data.copies)
	_water()
	_grass()

func _sky() -> void:
	var env := Environment.new()
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/sky.gdshader")
	sm.set_shader_parameter("top", Color(0.035, 0.035, 0.14))
	sm.set_shader_parameter("mid", Color(0.26, 0.09, 0.27))
	sm.set_shader_parameter("low", Color(0.95, 0.40, 0.22))
	sm.set_shader_parameter("moon_dir", Vector3(-0.35, 0.3, -0.88))
	var sky := Sky.new()
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.34, 0.62)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.95
	env.glow_enabled = Settings.values.quality > 0
	env.glow_intensity = 0.6
	env.glow_bloom = 0.03
	env.fog_enabled = true
	env.fog_light_color = Color(0.36, 0.19, 0.34)
	env.fog_density = 0.0022
	env.fog_sky_affect = 0.12
	env.fog_sun_scatter = 0.25
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.1
	env.adjustment_saturation = 1.18
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.63, 0.40)
	sun.light_energy = 1.55
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 110.0
	sun.rotation_degrees = Vector3(-26.0, 128.0, 0.0)
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.45, 0.55, 1.0)
	fill.light_energy = 0.4
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	fill.rotation_degrees = Vector3(-40.0, -40.0, 0.0)
	add_child(fill)

## [name, mesh, transform] of everything in one of the exported files
func _meshes(file: String) -> Array:
	var root: Node = load(DIR + file).instantiate()
	var out := []
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		out.append([str(mi.name), mi.mesh, mi.transform])
	root.free()
	return out

func _add(mesh: Mesh, mat: Material, at := Transform3D.IDENTITY) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = at
	add_child(mi)
	return mi

func _shaded(shader: Shader) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat

func _ground() -> void:
	var mat := _shaded(preload("res://scripts/world/ground.gdshader"))
	for m: Array in _meshes("terrain.glb"):
		_add(m[1], mat, m[2]).visibility_range_end = 1200.0
		var a: Array = (m[1] as Mesh).surface_get_arrays(0)
		var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var col: PackedColorArray = a[Mesh.ARRAY_COLOR]
		for i in pos.size():
			var k := Vector2i(roundi((pos[i].x + land.half) / land.step), roundi((pos[i].z + land.half) / land.step))
			# the roof over the passage comes later and must not hide the ground under it
			if not lay.has(k):
				lay[k] = [uv[i].x, uv[i].y, col[i]]

func _stone() -> ShaderMaterial:
	var mat := _shaded(preload("res://shaders/stage.gdshader"))
	mat.set_shader_parameter("ambient", Color(0.42, 0.34, 0.62))
	return mat

func _standing() -> void:
	var mat := _stone()
	for m: Array in _meshes("scenery.glb"):
		_add(m[1], mat, m[2]).visibility_range_end = 800.0

func _repeated(copies: Dictionary) -> void:
	var mat := _stone()
	var protos := {}
	for m: Array in _meshes("protos.glb"):
		protos[m[0]] = m[1]
	for name_: String in copies:
		var list: Array = copies[name_]
		if list.is_empty() or not protos.has(name_):
			continue
		var cells := {}
		for e: Array in list:
			var t := Transform3D(Basis(Vector3(e[0], e[1], e[2]), Vector3(e[3], e[4], e[5]), Vector3(e[6], e[7], e[8])), Vector3(e[9], e[10], e[11]))
			var k := Vector2i(floori(t.origin.x / BUCKET), floori(t.origin.z / BUCKET))
			if not cells.has(k):
				cells[k] = []
			cells[k].append(t)
		var tree := name_.begins_with("tree")
		var far := name_.replace("tree", "treefar")
		for k: Vector2i in cells:
			var x := (k.x + 0.5) * BUCKET
			var z := (k.y + 0.5) * BUCKET
			var at := Vector3(x, land.height(x, z), z)
			if tree and protos.has(far):
				_many(protos[name_], mat, cells[k], at, 0.0, 200.0, true)
				_many(protos[far], mat, cells[k], at, 200.0, 850.0, false)
			else:
				_many(protos[name_], mat, cells[k], at, 0.0, 300.0, false)

func _many(mesh: Mesh, mat: Material, list: Array, at: Vector3, from: float, to: float, shadows: bool) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		var t: Transform3D = list[i]
		t.origin -= at
		mm.set_instance_transform(i, t)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.position = at
	mi.visibility_range_begin = from
	mi.visibility_range_end = to
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _plane(size: Vector2, at: Vector3, shader: Shader) -> void:
	var q := PlaneMesh.new()
	q.size = size
	_add(q, _shaded(shader), Transform3D(Basis.IDENTITY, at)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _water() -> void:
	_plane(Vector2(800, 620), Vector3(20, land.water, 1140), preload("res://scripts/world/water.gdshader"))
	_plane(Vector2(3200, 3600), Vector3(0, -22, 260), preload("res://scripts/world/mist.gdshader"))

## a few blades in one clump; UV.y is 0 at the root and 1 at the tip
func _tuft() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5:
		var a := TAU * i / 5.0 + 0.3
		var r := 0.10 + (i % 3) * 0.07
		var root := Vector3(sin(a) * r, 0, cos(a) * r)
		var side := Vector3(cos(a), 0, -sin(a)) * 0.055
		var tip := root + Vector3(sin(a) * 0.16, 0.22 + (i * 7 % 5) * 0.055, cos(a) * 0.16)
		for p: Array in [[root - side, 0.0], [root + side, 0.0], [tip, 1.0]]:
			st.set_uv(Vector2(0, p[1]))
			st.set_normal(Vector3.UP)
			st.add_vertex(p[0])
	return st.commit()

func _grass() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _tuft()
	mm.instance_count = Settings.pick(1800, 3600, 5200)
	mm.visible_instance_count = 0
	grass = MultiMeshInstance3D.new()
	grass.multimesh = mm
	grass.material_override = _shaded(preload("res://scripts/world/grass.gdshader"))
	grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grass.custom_aabb = AABB(Vector3(-600, -100, -900), Vector3(1200, 400, 2400))
	add_child(grass)

## grass only grows round whoever walks: the same clumps every time one comes back
func update_grass(at: Vector3) -> void:
	if Vector2(at.x, at.z).distance_to(grass_at) < 6.0:
		return
	grass_at = Vector2(at.x, at.z)
	var mm := grass.multimesh
	var spacing := sqrt(PI * GRASS_R * GRASS_R / mm.instance_count)
	var count := 0
	var rng := RandomNumberGenerator.new()
	for i in range(floori((at.x - GRASS_R) / spacing), ceili((at.x + GRASS_R) / spacing)):
		for j in range(floori((at.z - GRASS_R) / spacing), ceili((at.z + GRASS_R) / spacing)):
			if count >= mm.instance_count:
				break
			rng.seed = hash(Vector2i(i, j))
			var x := (i + rng.randf()) * spacing
			var z := (j + rng.randf()) * spacing
			var d := Vector2(x - at.x, z - at.z).length()
			if d > GRASS_R:
				continue
			var k: Array = lay.get(Vector2i(roundi((x + land.half) / land.step), roundi((z + land.half) / land.step)), [])
			if k.is_empty() or k[0] < 1.2 or k[1] > 0.42:
				continue
			var y := land.height(x, z)
			if (z > land.WET_Z and y < land.water + 0.2) or absf(land.height(x + 0.8, z) - y) > 0.55 or absf(land.height(x, z + 0.8) - y) > 0.55 or land.inside(x, z, y, 0.1) or (absf(y - land.floor_y) < 0.3 and absf(x) < 40.0 and z > 360.0 and z < 480.0):
				continue
			var s := rng.randf_range(0.55, 1.15) * clampf((GRASS_R - d) / 9.0, 0.0, 1.0)
			mm.set_instance_transform(count, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), Vector3(x, y - 0.03, z)))
			mm.set_instance_color(count, (k[2] as Color) * rng.randf_range(0.85, 1.2))
			count += 1
	mm.visible_instance_count = count
